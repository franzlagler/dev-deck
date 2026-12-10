import Testing
@testable import DevDeckCore

/// Where does the agent setup stand? The status header in the settings says so in one sentence (ADR 0059).
@Suite("Status of the agent setup")
struct AgentEinrichtungTests {
    private func status(_ helfer: AgentEinrichtung.Helfer = .bereit, laeuft: Bool = true, verbunden: Bool = false) -> AgentEinrichtung.Status {
        AgentEinrichtung.status(helfer: helfer, anbindungLaeuft: laeuft, verbunden: verbunden)
    }

    @Test func ohneHilfsprogrammIstSchrittEinsOffen() {
        #expect(status(.fehlt) == .hilfsprogrammFehlt)
        #expect(status(.veraltet) == .hilfsprogrammFehlt)
    }

    @Test func gesperrtVorAllemAnderen() {
        #expect(status(.gesperrt, verbunden: true) == .gesperrt)
    }

    @Test func anbindungDieNichtLaeuftZaehlt() {
        #expect(status(.bereit, laeuft: false) == .anbindungLaeuftNicht)
    }

    @Test func bereitAberNochNichtMitClaudeVerbunden() {
        #expect(status() == .bereitZumVerbinden)
    }

    @Test func verbunden() {
        #expect(status(verbunden: true) == .verbunden)
    }

    @Test func schrittNummernBeiGesperrtenUndFreienZustand() {
        #expect(AgentEinrichtung.Status.gesperrt.schritte == 3)
        #expect(AgentEinrichtung.Status.bereitZumVerbinden.schritte == 2)
    }

    @Test func jedeStufeHatEineKurzeAussage() {
        for s in [AgentEinrichtung.Status.hilfsprogrammFehlt, .gesperrt, .anbindungLaeuftNicht, .bereitZumVerbinden, .verbunden] {
            #expect(!s.titel.isEmpty && !s.erklaerung.isEmpty)
        }
    }

    @Test func rechteHabenEineErklaerung() {
        for r in AgentRechte.allCases { #expect(!r.erklaerung.isEmpty) }
    }
}
