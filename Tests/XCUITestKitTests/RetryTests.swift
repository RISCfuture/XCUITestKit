import Testing

@testable import XCUITestKit

@MainActor
struct `Retrying an action until verified` {
  /// Runs ``Retry`` with a condition that answers `condition(n)` after the `n`th action.
  private func retry(
    maxAttempts: UInt,
    until condition: @escaping (Int) -> Bool
  ) async -> (verified: Bool, actions: Int) {
    var actions = 0
    let verified = await Retry.untilVerified(
      maxAttempts: maxAttempts,
      interval: 0,
      action: { actions += 1 },
      until: { condition(actions) }
    )
    return (verified, actions)
  }

  @Test
  func `runs the action once when the condition holds at once`() async {
    let outcome = await retry(maxAttempts: 3) { _ in true }
    #expect(outcome.verified)
    #expect(outcome.actions == 1)
  }

  @Test
  func `retries until the condition holds`() async {
    let outcome = await retry(maxAttempts: 5) { $0 >= 3 }
    #expect(outcome.verified)
    #expect(outcome.actions == 3)
  }

  @Test
  func `reports failure after exhausting its attempts`() async {
    let outcome = await retry(maxAttempts: 4) { _ in false }
    #expect(!outcome.verified)
    #expect(outcome.actions == 4)
  }

  @Test
  func `makes at least one attempt`() async {
    let outcome = await retry(maxAttempts: 0) { _ in false }
    #expect(!outcome.verified)
    #expect(outcome.actions == 1)
  }
}
