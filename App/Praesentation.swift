import DevDeckCore
import AppKit
import Observation
import SwiftUI

/// Presentation mode: slide full screen for the audience, presenter view for the speaker.
/// Two screens: slide external, presenter view on the Mac. One screen: P switches the view.
@MainActor
@Observable
final class Presentation {
    private(set) static var active: Presentation?

    private(set) var talk: Talk
    var black = false
    /// Key V: start or pause the video of the current slide in the audience view (ADR 0014).
    var videoCommand = VideoCommand()
    /// Only with one screen: does the window show the presenter view instead of the slide?
    var showsPresenter = false
    let start = Date()
    /// Typed digits for "number + Enter".
    var jumpInput = ""
    /// iPhone as remote control (ADR 0020); only if switched on in the settings and a PIN is set.
    private(set) var remoteControl: RemoteControlIntegration?

    @ObservationIgnored private let deckRead: () -> Deck
    @ObservationIgnored private var window: [PresentationWindow] = []
    @ObservationIgnored private var keysObserver: Any?
    @ObservationIgnored private var swapped = false

    var twoScreens: Bool { NSScreen.screens.count > 1 }

    private init(deck: @escaping () -> Deck, fromSlide: Int) {
        deckRead = deck
        talk = Talk(deck: deck())
        talk.jump(toSlide: fromSlide)
    }

    static func start(deck: @escaping () -> Deck, fromSlide: Int) {
        active?.end()
        let p = Presentation(deck: deck, fromSlide: fromSlide)
        active = p
        // Audience explicitly requested on the main screen: swap roles from the start (S keeps swapping).
        if let requested = desiredScreen, requested == (NSScreen.main ?? NSScreen.screens[0]) {
            p.swapped = true
        }
        p.openWindow()
        p.keysObserver = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak p] event in
            guard let p, p.process(event) else { return event }
            return nil
        }
        NSApp.presentationOptions = [.hideDock, .hideMenuBar]
        p.startRemoteControl()
        p.announce()
    }

    func end() {
        remoteControl?.end()
        remoteControl = nil
        if let keysObserver { NSEvent.removeMonitor(keysObserver) }
        keysObserver = nil
        window.forEach { $0.orderOut(nil); $0.close() }
        window = []
        NSApp.presentationOptions = []
        if Self.active === self { Self.active = nil }
        AccessibilityNotification.Announcement(String(localized: "Vortrag beendet")).post()
    }

    // MARK: Window

    /// Screen from the setting "Folie fürs Publikum auf", if connected.
    private static var desiredScreen: NSScreen? {
        let name = UserDefaults.standard.string(forKey: Setting.audienceScreen) ?? ""
        return name.isEmpty ? nil : NSScreen.screens.first { $0.localizedName == name }
    }

    private func openWindow() {
        window.forEach { $0.close() }
        window = []
        let main = NSScreen.main ?? NSScreen.screens[0]
        if twoScreens {
            // Setting "Folie fürs Publikum auf" (an external screen); otherwise the first external one.
            let external = Self.desiredScreen.flatMap { $0 == main ? nil : $0 }
                ?? NSScreen.screens.first { $0 != main } ?? main
            let (audienceScreen, presenterScreen) = swapped ? (main, external) : (external, main)
            window.append(PresentationWindow(screen: audienceScreen, content: AudienceView(presentation: self)))
            window.append(PresentationWindow(screen: presenterScreen, content: PresenterView(presentation: self)))
        } else {
            window.append(PresentationWindow(screen: main, content: SingleView(presentation: self)))
        }
        window.forEach { $0.orderFrontRegardless() }
        window.last?.makeKey()
        NSApp.activate()
    }

    // MARK: Control

    /// Picks up possible changes to the deck (e.g. by the agent) before every navigation.
    private func navigate(_ action: (inout Talk) -> Void) {
        talk.update(deckRead())
        action(&talk)
        black = false
        videoCommand = VideoCommand()
        announce()
        reportRemoteControl()
    }

    private func toggleBlack() {
        black.toggle()
        AccessibilityNotification.Announcement(black ? String(localized: "Bildschirm schwarz") : String(localized: "Folie wieder sichtbar")).post()
    }

    // MARK: Remote control (ADR 0020)

    private func startRemoteControl() {
        guard UserDefaults.standard.bool(forKey: Setting.remoteControlAllowed) else { return }
        let integration = RemoteControlIntegration { [weak self] command in
            guard let self, Self.active === self else { return }
            switch command {
            case .next: self.navigate { $0.next() }
            case .back: self.navigate { $0.back() }
            case .end: self.end()
            }
        }
        remoteControl = integration
        integration.start(pin: RemoteControlPIN.current)
        reportRemoteControl()
    }

    private func reportRemoteControl() {
        remoteControl?.report(RemoteControl.State(talk: talk, start: start,
                                                   targetTimeMinutes: UserDefaults.standard.integer(forKey: Setting.targetTimeMinutes)))
    }

    private func announce() {
        AccessibilityNotification.Announcement(talk.announcement).post()
    }

    /// Handles a key; `true` if it belongs to the talk.
    private func process(_ event: NSEvent) -> Bool {
        let character = event.charactersIgnoringModifiers?.lowercased() ?? ""
        switch event.keyCode {
        case 124, 121, 49: navigate { $0.next() }               // →, Page Down, Space
        case 123, 116: navigate { $0.back() }                  // ←, Page Up
        case 115: navigate { $0.first() }                          // Home
        case 119: navigate { $0.last() }                         // End
        case 53: end()                                           // Esc
        case 36, 76:                                                // Enter
            if let number = Int(jumpInput) { navigate { $0.jump(toSlide: number) } }
            jumpInput = ""
        default:
            if let digit = character.first, digit.isNumber {
                jumpInput.append(digit)
            } else if character == "b" {
                toggleBlack()
            } else if character == "v" {
                videoCommand = VideoCommand(number: videoCommand.number + 1, play: !videoCommand.play)
                AccessibilityNotification.Announcement(videoCommand.play ? String(localized: "Video läuft") : String(localized: "Video angehalten")).post()
            } else if character == "p", !twoScreens {
                showsPresenter.toggle()
            } else if character == "s", twoScreens {
                swapped.toggle()
                openWindow()
            } else {
                return false
            }
        }
        return true
    }

    // MARK: Presentation

    /// The step of the code highlighting of a slide; `nil` without a step.
    func highlighting(`for` index: Int, step: Int?) -> CodeSteps.Step? {
        let deck = talk.deck
        guard let step, step >= 1, deck.slides.indices.contains(index) else { return nil }
        let all = CodeSteps.steps(in: deck.slides[index])
        return step <= all.count ? all[step - 1] : nil
    }

    func document(`for` index: Int, step: Int?) -> String? {
        let deck = talk.deck
        guard deck.slides.indices.contains(index) else { return nil }
        return SlidesScaffold.document(for: deck.slides[index], in: deck, step: step)
    }
}

/// Borderless window over a whole screen that can accept keys.
final class PresentationWindow: NSWindow {
    init<Content: View>(screen: NSScreen, content: Content) {
        super.init(contentRect: screen.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        setFrame(screen.frame, display: true)
        backgroundColor = .black
        isReleasedWhenClosed = false
        collectionBehavior = [.fullScreenAuxiliary, .canJoinAllSpaces]
        contentView = NSHostingView(rootView: content)
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

// MARK: - Views

/// The slide for the audience: black-bordered, mouse cursor hidden.
struct AudienceView: View {
    let presentation: Presentation

    var body: some View {
        ZStack {
            Color.black
            if let html = presentation.document(for: presentation.talk.slide, step: nil) {
                SlidePreview(html: html, media: presentation.talk.deck.mediaForDisplay, videoCommand: presentation.videoCommand,
                              highlighting: presentation.highlighting(for: presentation.talk.slide, step: stepOrNil))
                    .aspectRatio(CGFloat(SlidesScaffold.width) / CGFloat(SlidesScaffold.height), contentMode: .fit)
            }
            if presentation.black { Color.black }
        }
        .ignoresSafeArea()
        .onAppear { NSCursor.setHiddenUntilMouseMoves(true) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(presentation.black ? String(localized: "Bildschirm schwarz") : presentation.talk.announcement)
    }

    private var stepOrNil: Int? { presentation.talk.step == 0 ? nil : presentation.talk.step }
}

/// One screen: slide or presenter view, switchable with P.
struct SingleView: View {
    let presentation: Presentation

    var body: some View {
        if presentation.showsPresenter {
            PresenterView(presentation: presentation)
        } else {
            AudienceView(presentation: presentation)
        }
    }
}

/// For the speaker: current and next slide, notes, time and position.
struct PresenterView: View {
    let presentation: Presentation
    @AppStorage(Setting.targetTimeMinutes) private var targetTime = 0
    @AppStorage(Setting.presentClock) private var clock = true
    @AppStorage(Setting.notesFontSize) private var notesSize = 28.0

    private var talk: Talk { presentation.talk }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Aktuell").font(.headline).foregroundStyle(.secondary)
                    slide(talk.slide, step: talk.step == 0 ? nil : talk.step)
                }
                .frame(maxWidth: .infinity)

                VStack(alignment: .leading, spacing: 12) {
                    Text("Als Nächstes").font(.headline).foregroundStyle(.secondary)
                    if let next = talk.nextSlide {
                        slide(next, step: nil, lowercase: true)
                    } else {
                        Text("Ende des Vortrags").font(.title2).foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, minHeight: 120)
                    }
                    info
                }
                .frame(width: 380)
            }
            .frame(maxHeight: 460)

            Divider()
            HStack(alignment: .top, spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Notizen").font(.headline).foregroundStyle(.secondary)
                    ScrollView {
                        Text(notes)
                            .font(.system(size: notesSize))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                    }
                    .accessibilityLabel("Speaker Notes")
                }
                if let remoteControl = presentation.remoteControl {
                    RemoteControlHint(integration: remoteControl)
                }
            }

            Text(presentation.twoScreens
                 ? "→ Leertaste weiter · ← zurück · Zahl + Enter springen · B schwarz · V Video · S Bildschirme tauschen · Esc beenden"
                 : "→ Leertaste weiter · ← zurück · Zahl + Enter springen · B schwarz · V Video · P Folie zeigen · Esc beenden")
                .font(.callout).foregroundStyle(.secondary)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(white: 0.08))
        .environment(\.colorScheme, .dark)
    }

    private func slide(_ index: Int, step: Int?, lowercase: Bool = false) -> some View {
        Group {
            if let html = presentation.document(for: index, step: lowercase ? step : nil) {
                Group {
                    if lowercase {
                        SlidesImage(html: html, media: talk.deck.mediaForDisplay)
                    } else {
                        SlidePreview(html: html, media: talk.deck.mediaForDisplay,
                                      highlighting: presentation.highlighting(for: index, step: step))
                            .aspectRatio(CGFloat(SlidesScaffold.width) / CGFloat(SlidesScaffold.height), contentMode: .fit)
                    }
                }
                // Like the preview in the editor: rounded corners, even edge, soft shadow. On the dark background
                // of the presenter view the shadow needs more opacity to take effect.
                .clipShape(.rect(cornerRadius: 6))
                .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(Color(nsColor: .separatorColor), lineWidth: 1).allowsHitTesting(false) }
                .shadow(color: .black.opacity(0.5), radius: 10, y: 3)
            }
        }
        .accessibilityLabel("Folie \(index + 1)")
    }

    private var info: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Folie \(talk.slide + 1) von \(talk.deck.slides.count)").font(.title2.monospacedDigit())
            if talk.countSteps(talk.slide) > 0 {
                Text("Schritt \(talk.step) von \(talk.countSteps(talk.slide))")
                    .font(.title3.monospacedDigit())
            }
            TimelineView(.periodic(from: .now, by: 1)) { context in
                let seconds = Int(context.date.timeIntervalSince(presentation.start))
                VStack(alignment: .leading, spacing: 4) {
                    Text(String(format: "Vergangen %d:%02d", seconds / 60, seconds % 60)).font(.title3.monospacedDigit())
                    if targetTime > 0 {
                        let rest = targetTime * 60 - seconds
                        if rest >= 0 {
                            Text(String(format: "Noch %d:%02d", rest / 60, rest % 60)).font(.title3.monospacedDigit())
                        } else {
                            Label(String(localized: "Überzogen um \(-rest / 60):\(String(format: "%02d", -rest % 60))"), systemImage: "exclamationmark.triangle.fill")
                                .font(.title3.monospacedDigit())
                                .foregroundStyle(.orange)
                        }
                    }
                    if clock {
                        Text("Uhrzeit \(context.date.formatted(date: .omitted, time: .shortened))").font(.title3.monospacedDigit())
                    }
                }
            }
            if presentation.black {
                Label("Bildschirm schwarz", systemImage: "rectangle.fill").foregroundStyle(.orange)
            }
            if !presentation.jumpInput.isEmpty {
                Text("Springe zu Folie \(presentation.jumpInput) …").foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var notes: AttributedString {
        let text = talk.currentSlide?.notes ?? ""
        guard !text.isEmpty else { return AttributedString("Keine Notizen zu dieser Folie.") }
        var result = (try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(text)
        // Stage directions like [Pause] as a marker: tinted background, semibold – at a glance while presenting.
        let plainText = String(result.characters)
        for direction in NotesMarkdown.stageDirections(in: plainText) {
            guard let range = Range(direction.range, in: plainText) else { continue }
            let of = result.characters.index(result.startIndex, offsetBy: plainText.distance(from: plainText.startIndex, to: range.lowerBound))
            let to = result.characters.index(of, offsetBy: plainText.distance(from: range.lowerBound, to: range.upperBound))
            result[of..<to].backgroundColor = Color.accentColor.opacity(0.3)
            result[of..<to].font = .system(size: 28, weight: .semibold)
        }
        return result
    }
}
