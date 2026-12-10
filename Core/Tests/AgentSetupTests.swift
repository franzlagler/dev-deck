import Testing
@testable import DevDeckCore

/// Where does the agent setup stand? The status header in the settings says so in one sentence (ADR 0059).
@Suite("Status of the agent setup")
struct AgentSetupTests {
    private func status(_ helper: AgentSetup.Helper = .ready, runs: Bool = true, connected: Bool = false) -> AgentSetup.Status {
        AgentSetup.status(helper: helper, integrationRuns: runs, connected: connected)
    }

    @Test func withoutHelperToolIsStepOneOpen() {
        #expect(status(.missing) == .helperToolMissing)
        #expect(status(.outdated) == .helperToolMissing)
    }

    @Test func lockedBeforeEverythingOthers() {
        #expect(status(.locked, connected: true) == .locked)
    }

    @Test func integrationTheNotRunsCounts() {
        #expect(status(.ready, runs: false) == .integrationRunsNot)
    }

    @Test func readyButYetNotWithClaudeConnected() {
        #expect(status() == .readyToTheConnect)
    }

    @Test func connected() {
        #expect(status(connected: true) == .connected)
    }

    @Test func stepNumbersAtLockedAndFreeState() {
        #expect(AgentSetup.Status.locked.steps == 3)
        #expect(AgentSetup.Status.readyToTheConnect.steps == 2)
    }

    @Test func eachStepHasAShortStatement() {
        for s in [AgentSetup.Status.helperToolMissing, .locked, .integrationRunsNot, .readyToTheConnect, .connected] {
            #expect(!s.title.isEmpty && !s.explanation.isEmpty)
        }
    }

    @Test func permissionsHaveAExplanation() {
        for r in AgentPermissions.allCases { #expect(!r.explanation.isEmpty) }
    }
}
