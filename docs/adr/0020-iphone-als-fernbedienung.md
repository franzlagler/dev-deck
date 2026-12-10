---
status: accepted
---

# iPhone as a remote control (Fernbedienung) via a page on the local network

Refines the network rule in CLAUDE.md ("No outbound network access").

**What:** While presenting, an iPhone (or any device with a browser) can control the talk. For this the app serves a page on the local network itself; there is no iPhone app of its own for now. The page is deliberately compact: position ("Folie 3 von 12"), elapsed time and – with a target time – remaining time, plus Back and Next (code highlighting steps included), which fill the rest of the screen. No slide images and no speaker notes: the presenter view (Presenter-Ansicht) exists for that, and of the content only the slide title (Folientitel) goes over the network (for the announcement with VoiceOver). The page is in the app's language, operable with VoiceOver, follows the device's text size, fits without scrolling on every iPhone and iPad, portrait and landscape, and announces every change.

**Network:** The app only listens, it never connects outward. The server runs only while presenting and while the setting "iPhone als Fernbedienung" is on (off by default); when the talk ends, it closes. macOS asks for local network access the first time. Updates arrive as Server-Sent Events, commands as POST – plain HTTP/1.1 over Network.framework, without dependencies.

**Pairing with a PIN:** The remote control needs a four-digit PIN. The app generates it itself and shows it in the settings, where it can be regenerated at any time. It sits with the other settings, not in the keychain: it protects only the control of a talk, and the lockout after ten failed attempts limits guessing. The presenter view shows a QR code and the address as text; both only open the page. There the PIN is entered first – four boxes as at Apple, below them a single real input field for VoiceOver and pasting; after the fourth digit the page connects by itself –, then the device gets a random token (128 bits) that is valid for this one talk. After ten wrong PINs, the talk accepts no more – so whoever guesses succeeds with at most 0.1 % probability. Without a valid token, the server answers nothing except the page itself and the PIN entry.

The presenter view shows the PIN under the QR code so that you do not have to look it up in the settings. With only one screen, the presenter view can end up on the projector; therefore QR code and PIN disappear as soon as a device is connected, and only "iPhone verbunden" (iPhone connected) remains.

**Encryption:** The connection is not encrypted. A self-signed certificate would be answered by Safari with a warning that people should not learn to click away. Whoever reads along on the same open Wi-Fi sees only position, slide title, time and the commands – no notes and no slides. Way out on foreign Wi-Fi, and when devices cannot see each other there: connect the Mac to the iPhone's personal hotspot.

Rejected: an iPhone app of its own with a direct connection (like Keynote Remote) – it would not need a shared network, but a second product including distribution. The page and the protocol can be reused later for an app.

## Consequences

The app needs `NSLocalNetworkUsageDescription` and listens in the sandbox with `com.apple.security.network.server` (already present). The presenter view gains an area "iPhone verbinden" (connect iPhone).
