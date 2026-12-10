import Darwin
import Foundation

// Line-based connection between `devdeck-mcp` and the app (ADR 0005).
//
// The app listens only on 127.0.0.1 on a random port. The port and a random secret
// are stored in ~/.devdeck/verbindung.json (readable only by the user). The first line of every
// connection must be the secret, otherwise it is disconnected. After that: one request per line,
// each followed by exactly one response line.

public enum SocketError: Error, Equatable {
    case create(Int32)
    case bind(Int32)
    case listen(Int32)
    case noConnection
    case rejected
    case separate
}

/// Where the client finds the running app.
public struct ConnectionData: Codable, Equatable, Sendable {
    public let port: UInt16
    public let secret: String

    public init(port: UInt16, secret: String) {
        self.port = port
        self.secret = secret
    }

    public static func read(from path: String) -> ConnectionData? {
        FileManager.default.contents(atPath: path).flatMap { try? JSONDecoder().decode(Self.self, from: $0) }
    }

    /// Writes the file atomically and readable only by the user.
    public func write(by path: String) throws {
        let temp = path + ".tmp"
        let data = try JSONEncoder().encode(self)
        guard FileManager.default.createFile(atPath: temp, contents: data, attributes: [.posixPermissions: 0o600]) else {
            throw SocketError.create(errno)
        }
        guard rename(temp, path) == 0 else { throw SocketError.create(errno) }
    }

    public static func newSecret() -> String {
        var bytes = [UInt8](repeating: 0, count: 32)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return bytes.map { String(format: "%02x", $0) }.joined()
    }
}

/// Listens on 127.0.0.1 and answers every line of authenticated connections via `bearbeite`.
public final class SocketServer: @unchecked Sendable {
    public typealias Editor = @Sendable (String) async -> String

    public let port: UInt16
    private let fd: Int32
    private let secret: String
    private let edit: Editor
    private let lock = NSLock()
    private var finished = false

    public init(secret: String, edit: @escaping Editor) throws {
        self.secret = secret
        self.edit = edit

        let sock = socket(AF_INET, SOCK_STREAM, 0)
        guard sock >= 0 else { throw SocketError.create(errno) }
        var an: Int32 = 1
        setsockopt(sock, SOL_SOCKET, SO_REUSEADDR, &an, socklen_t(MemoryLayout<Int32>.size))

        var address = Self.loopback(port: 0)
        let result = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                bind(sock, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        guard result == 0 else {
            let error = errno
            close(sock)
            throw SocketError.bind(error)
        }
        guard listen(sock, 8) == 0 else {
            let error = errno
            close(sock)
            throw SocketError.listen(error)
        }

        var bound = sockaddr_in()
        var length = socklen_t(MemoryLayout<sockaddr_in>.size)
        _ = withUnsafeMutablePointer(to: &bound) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { getsockname(sock, $0, &length) }
        }
        fd = sock
        port = UInt16(bigEndian: bound.sin_port)

        let thread = Thread { [weak self] in self?.takeAn() }
        thread.name = "devdeck.verbindung"
        thread.start()
    }

    deinit { end() }

    public func end() {
        lock.lock()
        defer { lock.unlock() }
        guard !finished else { return }
        finished = true
        shutdown(fd, SHUT_RDWR)
        close(fd)
    }

    private var isFinished: Bool {
        lock.lock()
        defer { lock.unlock() }
        return finished
    }

    private func takeAn() {
        while !isFinished {
            let connection = accept(fd, nil, nil)
            guard connection >= 0 else {
                if errno == EINTR { continue }
                return
            }
            let thread = Thread { [edit, secret] in Self.operate(connection, secret, edit) }
            thread.start()
        }
    }

    private static func operate(_ connection: Int32, _ secret: String, _ edit: @escaping Editor) {
        defer { close(connection) }
        var reader = LinesReader(fd: connection)
        // Login: the first line must be the secret.
        guard let registration = reader.nextLine(), equal(registration, secret),
              write("ok", an: connection) else { return }

        while let line = reader.nextLine() {
            let semaphore = DispatchSemaphore(value: 0)
            let response = Box<String>()
            Task {
                response.value = await edit(line)
                semaphore.signal()
            }
            semaphore.wait()
            guard write(response.value ?? "", an: connection) else { return }
        }
    }

    /// Constant-time comparison.
    private static func equal(_ a: String, _ b: String) -> Bool {
        let x = Array(a.utf8), y = Array(b.utf8)
        guard x.count == y.count else { return false }
        return zip(x, y).reduce(UInt8(0)) { $0 | ($1.0 ^ $1.1) } == 0
    }

    static func loopback(port: UInt16) -> sockaddr_in {
        var address = sockaddr_in()
        address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        address.sin_family = sa_family_t(AF_INET)
        address.sin_port = port.bigEndian
        address.sin_addr = in_addr(s_addr: inet_addr("127.0.0.1"))
        return address
    }
}

/// Connects to the app and sends requests one after another.
public final class SocketClient: @unchecked Sendable {
    private let connectionData: () -> ConnectionData?
    private var fd: Int32 = -1
    private var reader: LinesReader?

    /// - Parameter verbindungsdaten: read on every (re)connect, e.g. from the connection file.
    public init(connectionData: @escaping () -> ConnectionData?) {
        self.connectionData = connectionData
    }

    deinit { if fd >= 0 { close(fd) } }

    /// Sends a line and waits for the response line. Connects (again) if needed.
    public func send(_ line: String) throws -> String {
        if fd < 0 { try openConnection() }
        if write(line, an: fd), let response = reader?.nextLine() {
            return response
        }
        // Connection was stale (e.g. app restarted): reconnect once.
        separate()
        try openConnection()
        guard write(line, an: fd), let response = reader?.nextLine() else {
            separate()
            throw SocketError.separate
        }
        return response
    }

    private func openConnection() throws {
        guard let data = connectionData() else { throw SocketError.noConnection }
        let new = socket(AF_INET, SOCK_STREAM, 0)
        guard new >= 0 else { throw SocketError.create(errno) }
        var an: Int32 = 1
        setsockopt(new, SOL_SOCKET, SO_NOSIGPIPE, &an, socklen_t(MemoryLayout<Int32>.size))
        var address = SocketServer.loopback(port: data.port)
        let result = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                connect(new, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        guard result == 0 else {
            close(new)
            throw SocketError.noConnection
        }
        var newReader = LinesReader(fd: new)
        guard write(data.secret, an: new), newReader.nextLine() == "ok" else {
            close(new)
            throw SocketError.rejected
        }
        fd = new
        reader = newReader
    }

    private func separate() {
        if fd >= 0 { close(fd) }
        fd = -1
        reader = nil
    }
}

// MARK: - Helpers

/// Writes a line completely; `false` if the other side is gone.
private func write(_ line: String, an fd: Int32) -> Bool {
    var an: Int32 = 1
    setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &an, socklen_t(MemoryLayout<Int32>.size))
    let data = Array((line.replacingOccurrences(of: "\n", with: " ") + "\n").utf8)
    var sent = 0
    while sent < data.count {
        let n = data[sent...].withUnsafeBytes { write(fd, $0.baseAddress, $0.count) }
        if n < 0 && errno == EINTR { continue }
        guard n > 0 else { return false }
        sent += n
    }
    return true
}

/// Reads line by line from a file descriptor.
struct LinesReader {
    let fd: Int32
    private var buffer: [UInt8] = []

    init(fd: Int32) { self.fd = fd }

    mutating func nextLine() -> String? {
        var block = [UInt8](repeating: 0, count: 64 * 1024)
        while true {
            if let end = buffer.firstIndex(of: UInt8(ascii: "\n")) {
                let line = String(decoding: buffer[..<end], as: UTF8.self)
                buffer.removeSubrange(...end)
                return line
            }
            let n = block.withUnsafeMutableBytes { read(fd, $0.baseAddress, $0.count) }
            if n < 0 && errno == EINTR { continue }
            guard n > 0 else { return nil }
            buffer.append(contentsOf: block[..<n])
        }
    }
}

private final class Box<T>: @unchecked Sendable {
    var value: T?
}
