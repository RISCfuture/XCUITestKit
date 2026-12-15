import Foundation
import Testing

@testable import XCUITestKit

struct `Polling a condition` {
  @Test
  func `evaluates once when the condition holds at once`() async {
    var evaluations = 0
    let held = await Polling.until(timeout: 1, interval: 0) {
      evaluations += 1
      return true
    }
    #expect(held)
    #expect(evaluations == 1)
  }

  @Test
  func `evaluates until the condition holds`() async {
    var evaluations = 0
    let held = await Polling.until(timeout: 10, interval: 0) {
      evaluations += 1
      return evaluations == 3
    }
    #expect(held)
    #expect(evaluations == 3)
  }

  @Test
  func `answers for the present with a zero timeout`() async {
    var evaluations = 0
    let held = await Polling.until(timeout: 0) {
      evaluations += 1
      return false
    }
    #expect(!held)
    #expect(evaluations == 1)
  }

  @Test
  func `hands a blocking wait no more than a slice`() async {
    var offered: [TimeInterval] = []
    let held = await Polling.inSlices(timeout: Polling.slice * 3) {
      offered.append($0)
      return true
    }
    #expect(held)
    #expect(offered == [Polling.slice])
  }

  @Test
  func `hands a blocking wait nothing with a zero timeout`() async {
    var offered: [TimeInterval] = []
    let held = await Polling.inSlices(timeout: 0) {
      offered.append($0)
      return false
    }
    #expect(!held)
    #expect(offered == [0])
  }
}
