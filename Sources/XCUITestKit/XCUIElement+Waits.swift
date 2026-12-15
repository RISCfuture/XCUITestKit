public import Foundation
public import Testing
public import XCUIAutomation

// Waits that return as soon as their condition holds.
//
// XCUIAutomation's own waits, `waitForExistence(timeout:)` and `waitForNonExistence(timeout:)`,
// take about a second to report a condition that already holds, against a few milliseconds for
// reading `exists`. An automation action waits for the app to go idle before it returns, so most
// waits that follow one are already satisfied. Each wait here checks the condition once before
// handing over to XCUIAutomation, and pays for its wait only when there is something to wait for.
//
// Returning at once means a wait can be answered by the screen being left. A control that the
// outgoing and incoming screens share, or a row a deletion is still animating away, satisfies
// the wait before the transition has happened. After an action that replaces what is on screen,
// first wait for something the old state shows to go (`waitUntilGone(timeout:)`) or for a
// value that only the new state has, such as a progress label reading the next card.
//
// Every wait suspends the test before it looks and at least every few seconds while it waits, and
// looks again until its deadline when XCUIAutomation cuts one of its own waits short. The waits are
// therefore async, and a page object that calls them is too.
@MainActor
extension XCUIElement {
  /**
   Wait for the element to exist within the project-wide default timeout.
   Returns whether it appeared (does not assert).

   Returns at once when the element already exists.
   */
  @discardableResult
  public func wait(timeout: TimeInterval = ScaledTimeouts.element) async -> Bool {
    await Polling.inSlices(timeout: timeout) { exists || waitForExistence(timeout: $0) }
  }

  /**
   Short-window existence probe. Pass the *base* seconds; the CI multiplier
   is applied automatically.

   Returns at once when the element already exists.
   */
  @discardableResult
  public func wait(scaledSeconds seconds: TimeInterval) async -> Bool {
    await wait(timeout: ScaledTimeouts.scaled(seconds))
  }

  /**
   Wait for the element to stop existing. Returns whether it was gone within
   the timeout (does not assert).

   Returns at once when the element is already gone. To check that an
   element is absent from a screen that has settled, read `!exists` instead;
   this is for one that may still be on its way out, such as a dismissing
   sheet or keyboard.
   */
  @discardableResult
  public func waitUntilGone(timeout: TimeInterval = ScaledTimeouts.element) async -> Bool {
    await Polling.inSlices(timeout: timeout) { !exists || waitForNonExistence(timeout: $0) }
  }

  /**
   Wait for a predicate to evaluate true on this element. Returns whether the
   predicate was satisfied within the timeout (does not assert).

   Returns at once when the predicate already holds. Otherwise it is
   evaluated against the element itself every tenth of a second, whether or
   not the element exists, so a predicate
   such as `exists == false OR isHittable == false` can hold once it is gone.
   */
  public func waitFor(
    _ predicate: NSPredicate,
    timeout: TimeInterval = ScaledTimeouts.element
  ) async -> Bool {
    await Polling.until(timeout: timeout) { predicate.evaluate(with: self) }
  }

  /**
   Wait for the element to become hittable. Returns whether it did.

   Returns at once when the element is already hittable.
   */
  @discardableResult
  public func waitUntilHittable(timeout: TimeInterval = ScaledTimeouts.short) async -> Bool {
    await waitFor(NSPredicate(format: "isHittable == true"), timeout: timeout)
  }

  /**
   Wait for the element to appear and fail the test if it does not.

   An optional `message` is appended to the kit's auto-generated failure text
   (which already names the element and timeout), so callers get both.
   */
  @discardableResult
  public func assertExists(
    _ message: @autoclosure () -> String = "",
    timeout: TimeInterval = ScaledTimeouts.element,
    sourceLocation: SourceLocation = #_sourceLocation
  ) async -> Self {
    if await !wait(timeout: timeout) {
      Issue.record(
        "Element did not appear within \(timeout)s: \(self)\(detailSuffix(message()))",
        sourceLocation: sourceLocation
      )
    }
    return self
  }

  /**
   Wait for the element to no longer exist. Fails the test if it remains.

   Returns at once when the element is already gone.
   */
  @discardableResult
  public func assertHidden(
    _ message: @autoclosure () -> String = "",
    timeout: TimeInterval = ScaledTimeouts.element,
    sourceLocation: SourceLocation = #_sourceLocation
  ) async -> Self {
    if await !waitUntilGone(timeout: timeout) {
      Issue.record(
        "Element did not disappear within \(timeout)s: \(self)\(detailSuffix(message()))",
        sourceLocation: sourceLocation
      )
    }
    return self
  }

  /**
   Assert that the element never appears within the given window.

   Guards against state that surfaces a beat after the trigger that produced
   it: `waitForExistence` returning false covers the whole window rather than
   a single instant like `#expect(!element.exists)`. An element that is
   already present fails at once rather than after XCUIAutomation's own wait.
   */
  @discardableResult
  public func assertNeverAppears(
    _ message: @autoclosure () -> String = "",
    within window: TimeInterval = ScaledTimeouts.short,
    sourceLocation: SourceLocation = #_sourceLocation
  ) async -> Self {
    if await wait(timeout: window) {
      Issue.record(
        "Element unexpectedly appeared within \(window)s: \(self)\(detailSuffix(message()))",
        sourceLocation: sourceLocation
      )
    }
    return self
  }

  private func detailSuffix(_ message: String) -> String {
    message.isEmpty ? "" : " — \(message)"
  }
}
