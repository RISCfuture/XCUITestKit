import Foundation

/**
 Waits for a condition while letting the test suspend.

 Each wait suspends before it looks, and again at least every ``slice`` seconds while it blocks in
 one of XCUIAutomation's own waits, so other tasks on the main actor run while a test waits. A wait
 that XCUIAutomation cuts short returns before its deadline without its condition holding; the
 kit's waits then look again until their own deadline. XCUIAutomation cuts its waits short when the
 previous test left its app running: see ``AppTermination``.
 */
enum Polling {
  /// How long to pause between evaluations, in seconds.
  static let interval: TimeInterval = 0.1

  /// The longest a wait blocks in one of XCUIAutomation's own waits before suspending, in seconds.
  static let slice: TimeInterval = 5

  /// Suspend the calling test, letting other tasks on its actor run.
  static func suspend() async {
    await Task.yield()
  }

  /**
   Evaluate `condition` until it returns `true` or `timeout` elapses, pausing `interval` between
   evaluations.

   The condition is evaluated once more after the deadline, so a zero timeout still answers
   whether it holds now.

   - Returns: Whether `condition` held before the deadline.
   */
  static func until(
    timeout: TimeInterval,
    interval: TimeInterval = Self.interval,
    _ condition: () -> Bool
  ) async -> Bool {
    await suspend()
    let deadline = Date().addingTimeInterval(timeout)
    while Date() < deadline {
      if condition() { return true }
      try? await Task.sleep(for: .seconds(interval))
    }
    return condition()
  }

  /**
   Run a blocking wait for up to `timeout` seconds, handing it at most ``slice`` seconds at a time
   and suspending before each.

   - Parameter wait: A wait that blocks for up to the seconds it is given and returns whether its
     condition held.
   - Returns: Whether the wait's condition held before the deadline.
   */
  static func inSlices(
    timeout: TimeInterval,
    _ wait: (TimeInterval) -> Bool
  ) async -> Bool {
    let deadline = Date().addingTimeInterval(timeout)
    repeat {
      await suspend()
      if wait(min(slice, max(0, deadline.timeIntervalSinceNow))) { return true }
    } while Date() < deadline
    return false
  }
}
