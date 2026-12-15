import Testing

@testable import XCUITestKit

@MainActor
struct `Recovering the accessibility server` {
  /// Runs ``AXRecovery`` with a health probe that answers `health(n)` on its `n`th check.
  private func recover(maxAttempts: UInt, health: @escaping (Int) -> Bool) async -> Outcome {
    var outcome = Outcome(isHealthy: false)
    var healthChecks = 0
    outcome.isHealthy = await AXRecovery.run(
      maxAttempts: maxAttempts,
      isHealthy: {
        healthChecks += 1
        return health(healthChecks)
      },
      relaunch: { outcome.relaunches += 1 },
      action: { outcome.actions += 1 }
    )
    return outcome
  }

  @Test
  func `runs the action once when the app is healthy at once`() async {
    let outcome = await recover(maxAttempts: 2) { _ in true }
    #expect(outcome.isHealthy)
    #expect(outcome.actions == 1)
    #expect(outcome.relaunches == 0)
  }

  @Test
  func `relaunches once and succeeds when the second check is healthy`() async {
    let outcome = await recover(maxAttempts: 2) { $0 >= 2 }
    #expect(outcome.isHealthy)
    #expect(outcome.actions == 2)
    #expect(outcome.relaunches == 1)
  }

  @Test
  func `relaunches between attempts and reports failure when never healthy`() async {
    let outcome = await recover(maxAttempts: 3) { _ in false }
    #expect(!outcome.isHealthy)
    #expect(outcome.actions == 3)
    #expect(outcome.relaunches == 2)
  }

  @Test
  func `makes at least one attempt`() async {
    let outcome = await recover(maxAttempts: 0) { _ in false }
    #expect(!outcome.isHealthy)
    #expect(outcome.actions == 1)
    #expect(outcome.relaunches == 0)
  }

  private struct Outcome {
    var isHealthy: Bool
    var actions = 0
    var relaunches = 0
  }
}
