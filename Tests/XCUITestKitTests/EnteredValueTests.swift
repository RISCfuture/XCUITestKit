import Testing

@testable import XCUITestKit

struct `Matching an entered value` {
  @Test(arguments: [
    ("Alpha", "Alpha"),
    ("4550", "4,550 lb"),
    ("1.0", "1"),
    ("Alpha", " Alpha ")
  ])
  func `accepts a read-back that reflects the typed text`(typed: String, readBack: String) {
    #expect(EnteredValue.matches(typed: typed, readBack: readBack))
  }

  @Test(arguments: [
    ("BackNav", "New TargetBackNav"),
    ("BackNav", "BackNavNew Target"),
    ("4000", "40.0"),
    ("5", "5,554")
  ])
  func `rejects a read-back that does not reflect the typed text`(typed: String, readBack: String) {
    #expect(!EnteredValue.matches(typed: typed, readBack: readBack))
  }
}
