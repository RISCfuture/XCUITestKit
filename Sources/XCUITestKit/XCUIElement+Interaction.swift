public import Foundation
public import Testing
public import XCUIAutomation

@MainActor
extension XCUIElement {
  private static let centerOffset = CGVector(dx: 0.5, dy: 0.5)
  private static let requiredStableFrameReads: UInt = 2

  /// How often the frame-stability waits re-read an element's frame, in seconds.
  public static let framePollInterval: TimeInterval = 0.1

  /**
   How long a synthesized tap holds the touch down, in seconds.

   An iOS 26 SwiftUI control — a `Toggle` especially — drops a touch that goes down and up in
   the same instant: the gesture reports success and the control keeps its old value, so a test
   carries on against a screen that no longer says what it thinks it does. Holding briefly lands
   the touch while staying well under the half second that would make it a long press.

   Pass `0` to any tap taking a `holdFor` argument for an instantaneous tap instead.
   */
  public static let tapHoldDuration: TimeInterval = 0.1

  /**
   Whether the element exists, has a non-empty frame, and lies within the
   app's first window.
   */
  public var isVisible: Bool {
    guard exists, !frame.isEmpty else { return false }
    let app = XCUIApplication()
    guard let firstWindow = app.windows.allElementsBoundByIndex.first else { return false }
    return firstWindow.frame.contains(frame)
  }

  /**
   Whether a toggle-like control (a `Switch`, checkbox, or SwiftUI `Toggle`) reads as on.

   XCUIAutomation bridges the control's boolean state into `value` inconsistently across platforms
   and control kinds — sometimes an `Int` `1`/`0`, sometimes the string `"1"`/`"0"`, sometimes
   a `Bool` — so a raw `value as? Bool` check is unreliable. This normalizes all three.
   */
  public var isOn: Bool {
    value as? Bool == true || value as? Int == 1 || value as? String == "1"
  }

  /**
   Activate the element's center point, by whichever synthesized event the platform's controls act on.

   AppKit wants a click. A held press synthesized at a coordinate reaches a macOS 27 SwiftUI
   button as an event it never turns into an action, so the press reports success and the button
   never fires. The touch platforms keep the held press, which is what an iOS 26 control needs to
   register at all — see ``tapHoldDuration``.

   Both spellings address the center coordinate rather than the element, so neither consults the
   activation-point hit-testing that Liquid Glass overlays and SwiftUI cells fail.

   - Parameter holdDuration: How long to hold the touch down, where the platform holds one.
   */
  private func activateCenter(holdFor holdDuration: TimeInterval) {
    let center = coordinate(withNormalizedOffset: Self.centerOffset)
    #if os(macOS)
      center.click()
    #else
      center.press(holdingFor: holdDuration)
    #endif
  }

  /**
   Tap if hittable, otherwise tap the element's center coordinate — which
   skips activation-point hit-testing that iOS 26 "Liquid Glass" overlays and
   iPad SwiftUI cells often fail.

   - Parameter holdDuration: How long to hold the touch down. See ``tapHoldDuration``.
   */
  public func forceTap(holdFor holdDuration: TimeInterval = XCUIElement.tapHoldDuration) {
    dismissHandledSystemAlert()
    if isHittable {
      #if os(macOS)
        click()
      #else
        press(holdingFor: holdDuration)
      #endif
    } else {
      activateCenter(holdFor: holdDuration)
    }
  }

  /// Touches down and up again, holding for `duration` unless it is zero.
  func press(holdingFor duration: TimeInterval) {
    if duration > 0 {
      press(forDuration: duration)
    } else {
      tap()
    }
  }

  /**
   Tap via center coordinate after waiting for the element's frame to settle.

   Under simulator load, SwiftUI Form/List views can be mid-relayout when
   XCUIAutomation computes an activation point — the system then refuses the tap
   with "Activation point invalid and no suggested hit points." Polling for
   consecutive identical frame reads guarantees a settled target, and tapping
   via the center coordinate skips activation-point resolution entirely.

   - Parameters:
     - timeout: How long to wait for the frame to settle. Defaults to `ScaledTimeouts.element`.
     - holdDuration: How long to hold the touch down. See ``tapHoldDuration``.
     - sourceLocation: Where to attribute a failure. Defaults to the caller's location.
   */
  @discardableResult
  public func tapStable(
    timeout: TimeInterval = ScaledTimeouts.element,
    holdFor holdDuration: TimeInterval = XCUIElement.tapHoldDuration,
    sourceLocation: SourceLocation = #_sourceLocation
  ) async -> Self {
    dismissHandledSystemAlert()
    await waitForFrameStability(
      requireHittable: true,
      timeout: timeout,
      sourceLocation: sourceLocation
    )
    activateCenter(holdFor: holdDuration)
    return self
  }

  /**
   Like ``tapStable(timeout:holdFor:sourceLocation:)`` but does not require `isHittable`.

   Use for SwiftUI controls (e.g. `.pickerStyle(.navigationLink)` rows) whose
   backing element can report `isHittable == false` for the entire wait
   window while still being visibly tappable.

   - Parameters:
     - timeout: How long to wait for the frame to settle. Defaults to `ScaledTimeouts.element`.
     - holdDuration: How long to hold the touch down. See ``tapHoldDuration``.
     - sourceLocation: Where to attribute a failure. Defaults to the caller's location.
   */
  @discardableResult
  public func coordinateTapWhenFrameStable(
    timeout: TimeInterval = ScaledTimeouts.element,
    holdFor holdDuration: TimeInterval = XCUIElement.tapHoldDuration,
    sourceLocation: SourceLocation = #_sourceLocation
  ) async -> Self {
    dismissHandledSystemAlert()
    await waitForFrameStability(
      requireHittable: false,
      timeout: timeout,
      sourceLocation: sourceLocation
    )
    activateCenter(holdFor: holdDuration)
    return self
  }

  /**
   Poll until this element's frame stops moving, returning whether it settled before `timeout`.

   The non-asserting counterpart to the wait inside ``tapStable(timeout:holdFor:sourceLocation:)``.
   Scrolling a row into place leaves the list decelerating, and a tap issued into a moving list
   lands on whichever row slides under it — the tap reports success and the wrong element receives
   it. Use this where a test wants a settled target but can carry on without one.
   */
  @discardableResult
  public func waitUntilFrameStable(
    timeout: TimeInterval = ScaledTimeouts.short,
    pollInterval: TimeInterval = XCUIElement.framePollInterval
  ) async -> Bool {
    await pollUntilFrameStable(timeout: timeout, pollInterval: pollInterval) { true }
  }

  /**
   Poll until the element exists, is hittable, and its frame has stopped moving, returning whether
   it got there before `timeout`.

   Where ``waitUntilFrameStable(timeout:pollInterval:)`` reads the frame of an element that already
   exists, this may be called before the element appears, and it also waits for the element to be
   hittable. Use it before the first click on something that has just opened.

   On macOS, call it on a window that has just opened or been resized. A window's controls can be
   queryable while the window is still animating into place or sits behind another window, and a
   click sent then lands on the wrong control or finds no hit point. A window is hittable only while
   it is on screen and frontmost at its hit point.
   */
  @discardableResult
  public func waitUntilSettled(timeout: TimeInterval = ScaledTimeouts.element) async -> Bool {
    await pollUntilFrameStable(timeout: timeout, pollInterval: Self.framePollInterval) {
      exists && !frame.isEmpty && isHittable
    }
  }

  private func pollUntilFrameStable(
    timeout: TimeInterval,
    pollInterval: TimeInterval,
    whileReady isReady: () -> Bool
  ) async -> Bool {
    let deadline = Date().addingTimeInterval(timeout)
    var lastFrame: CGRect = .null
    var stableHits: UInt = 0

    while Date() < deadline {
      if isReady() {
        let current = frame
        if current == lastFrame {
          stableHits += 1
          if stableHits >= Self.requiredStableFrameReads { return true }
        } else {
          stableHits = 0
          lastFrame = current
        }
      } else {
        stableHits = 0
        lastFrame = .null
      }
      try? await Task.sleep(for: .seconds(pollInterval))
    }

    return false
  }

  private func waitForFrameStability(
    requireHittable: Bool,
    timeout: TimeInterval,
    sourceLocation: SourceLocation
  ) async {
    let deadline = Date().addingTimeInterval(timeout)
    var lastFrame: CGRect = .null
    var stableHits: UInt = 0
    while Date() < deadline {
      let frameOK = !frame.isEmpty
      let hittableOK = !requireHittable || isHittable
      if !exists || !frameOK || !hittableOK {
        try? await Task.sleep(for: .seconds(Self.framePollInterval))
        continue
      }
      if frame == lastFrame {
        stableHits += 1
        if stableHits >= Self.requiredStableFrameReads { return }
      } else {
        stableHits = 0
        lastFrame = frame
      }
      try? await Task.sleep(for: .seconds(Self.framePollInterval))
    }
    let hittableOK = !requireHittable || isHittable
    #expect(
      exists && !frame.isEmpty && hittableOK,
      "Element not stable for tap within \(timeout)s (frame=\(frame), hittable=\(isHittable))",
      sourceLocation: sourceLocation
    )
  }
}

#if !os(macOS)
  @MainActor
  extension XCUICoordinate {
    /// Touches down and up again at this coordinate, holding for `duration` unless it is zero.
    func press(holdingFor duration: TimeInterval) {
      if duration > 0 {
        press(forDuration: duration)
      } else {
        tap()
      }
    }
  }
#endif

@MainActor
extension XCUIElement {
  private static let scrollDragStart = CGVector(dx: 0.5, dy: 0.8)
  private static let scrollDragEnd = CGVector(dx: 0.5, dy: 0.2)
  private static let scrollGestureDuration: TimeInterval = 0.01

  /// The frame of an element that moves with this container's content, or `.null` if it has none.
  private var scrollPositionMarkerFrame: CGRect {
    let firstCell = cells.firstMatch
    let marker = firstCell.exists ? firstCell : descendants(matching: .any).firstMatch
    return marker.exists ? marker.frame : .null
  }

  private var isScrollContainer: Bool {
    elementType == .scrollView || elementType == .collectionView || elementType == .table
  }

  /**
   Scroll/swipe this scrollable container until `element` becomes visible.
   Returns the element if it was made visible, otherwise `nil`.
   */
  @discardableResult
  public func makeVisible(element: XCUIElement, maxAttempts: UInt = 10) async -> XCUIElement? {
    if isScrollContainer, await scroll(toward: element, maxAttempts: maxAttempts) { return element }
    return await swipe(toward: element, maxAttempts: maxAttempts) ? element : nil
  }

  /**
   Swipe this scroll container down until its content stops moving, returning whether it reached
   the top within `maxSwipes` swipes.

   After each swipe the frame of the container's first cell (or, in a container without cells, its
   first descendant) is read again; a swipe that leaves it where it was means the content is at its
   top, and ends the swipes. Content already at the top costs a single swipe.

   Scrolling back up also expands an iOS 26 tab bar that minimized while the content scrolled
   down, so its tab buttons can be tapped again.

   On iOS, `XCUIApplication.scrollToTop()` reaches the top in one status-bar tap from any depth,
   but on iPhone UIKit ignores that tap when more than one on-screen scroll view would answer it,
   and on iPadOS 26 the tap pulls a full-screen app into a window. This works on the container
   given.

   - Parameter maxSwipes: The most swipes to make.
   - Returns: Whether the content stopped moving within `maxSwipes` swipes.
   */
  @discardableResult
  public func swipeToTop(maxSwipes: UInt = 10) async -> Bool {
    guard exists else { return false }
    return await Repetition.untilUnchanged(
      limit: maxSwipes,
      reading: { scrollPositionMarkerFrame },
      gesture: { swipeDown() }
    )
  }

  private func scroll(toward element: XCUIElement, maxAttempts: UInt) async -> Bool {
    var attempts: UInt = 0
    while !element.isVisible, attempts < maxAttempts {
      await Polling.suspend()
      let start = coordinate(withNormalizedOffset: Self.scrollDragStart)
      let end = coordinate(withNormalizedOffset: Self.scrollDragEnd)
      start.press(forDuration: Self.scrollGestureDuration, thenDragTo: end)
      attempts += 1
    }
    return element.isVisible
  }

  private func swipe(toward element: XCUIElement, maxAttempts: UInt) async -> Bool {
    var attempts: UInt = 0
    while !element.isVisible, attempts < maxAttempts {
      await Polling.suspend()
      swipeUp()
      attempts += 1
    }
    return element.isVisible
  }
}
