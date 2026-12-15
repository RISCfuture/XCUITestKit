import Testing

@testable import XCUITestKit

struct `Scaling timeouts` {
  private static func environment(_ value: String) -> [String: String] {
    [ScaledTimeouts.multiplierEnvironmentVariableName: value]
  }

  @Test
  func `resolves a positive multiplier`() {
    #expect(ScaledTimeouts.resolveMultiplier(from: Self.environment("3")) == .valid(3))
  }

  @Test
  func `reports an unset multiplier when the variable is missing`() {
    #expect(ScaledTimeouts.resolveMultiplier(from: [:]) == .unset)
  }

  @Test(arguments: ["0", "-2", "abc"])
  func `reports a non-positive or non-numeric multiplier as malformed`(value: String) {
    #expect(ScaledTimeouts.resolveMultiplier(from: Self.environment(value)) == .malformed(value))
  }

  @Test
  func `scales by one when the variable is unset`() {
    #expect(ScaledTimeouts.activeMultiplier(from: [:]) == 1)
  }

  @Test
  func `scales by a positive multiplier`() {
    #expect(ScaledTimeouts.activeMultiplier(from: Self.environment("4")) == 4)
  }
}
