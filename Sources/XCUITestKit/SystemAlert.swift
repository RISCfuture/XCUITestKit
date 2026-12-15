#if os(iOS)
  public import Foundation
  public import Testing
  public import XCUIAutomation
#endif

/**
 Handling of system alerts — permission prompts ("… would like to use your
 location"), confirmation dialogs, and similar — which are presented by
 SpringBoard rather than the app under test.

 The preferred entry point is `SystemAlert.dismiss(accepting:labels:timeout:)`,
 which taps the alert button on SpringBoard directly at a known point in the
 flow. For an alert whose timing you cannot predict, give the test or suite
 the `SystemAlertHandling` trait — `@Test(.handlingSystemAlerts())` — so the
 kit's tap helpers clear the alert before they touch the app. Both are
 iOS-only.
 */
public enum SystemAlert {
  /**
   Button labels that grant or confirm a system prompt, tried in this order.
   Ordered most- to least-permissive so a one-shot "while using" grant is
   preferred over a blanket "always".
   */
  public static let acceptButtonLabels = [
    "Allow While Using App",
    "Allow Once",
    "Allow",
    "Always Allow",
    "OK",
    "Continue"
  ]

  /// Button labels that decline or dismiss a system prompt, tried in this order.
  public static let dismissButtonLabels = [
    "Don’t Allow",
    "Don't Allow",
    "Cancel",
    "Not Now",
    "Dismiss"
  ]

  #if os(iOS)
    /// Interval between SpringBoard polls while waiting for an alert button.
    private static let pollInterval: TimeInterval = 0.2

    /// How many times ``dismissIfPresent(accepting:labels:)`` taps a button that its alert ignores.
    private static let maxDismissalTaps = 3

    /// How long ``dismissIfPresent(accepting:labels:)`` waits for an alert to go after each tap.
    private static var dismissalTimeout: TimeInterval { ScaledTimeouts.scaled(1) }

    /// The SpringBoard application, which hosts system alert UI.
    @MainActor public static var springboard: XCUIApplication {
      XCUIApplication(bundleIdentifier: "com.apple.springboard")
    }

    /// The button labels a ``SystemAlertHandling`` trait around the running test taps, if any.
    @TaskLocal static var handledButtonLabels: [String]?

    /**
     Dismiss a system alert if one is presented, by tapping the first button
     whose label matches, in order. Returns whether a button was tapped.

     Polls SpringBoard until `timeout` so it tolerates the alert appearing a
     beat after the action that triggered it; returns `false` (without
     failing) if no matching button surfaces, so it is safe to call
     defensively when an alert may or may not appear.

     - Parameters:
       - accepting: When `true` (default) taps an ``acceptButtonLabels``
         button; when `false` taps a ``dismissButtonLabels`` button.
       - labels: Explicit button labels to try, overriding `accepting`.
       - timeout: How long to wait for a matching button to appear.
     */
    @MainActor
    @discardableResult
    public static func dismiss(
      accepting: Bool = true,
      labels: [String]? = nil,
      timeout: TimeInterval = ScaledTimeouts.short
    ) async -> Bool {
      let candidates = buttonLabels(accepting: accepting, labels: labels)
      let springboard = Self.springboard
      let deadline = Date().addingTimeInterval(timeout)
      repeat {
        for label in candidates {
          let button = springboard.buttons[label]
          if button.exists, button.isHittable {
            button.tap()
            return true
          }
        }
        try? await Task.sleep(for: .seconds(pollInterval))
      } while Date() < deadline
      return false
    }

    /**
     Dismiss the system alert on screen, if there is one, by tapping the
     first button whose label matches, in order. Returns whether a button was
     tapped.

     Unlike ``dismiss(accepting:labels:timeout:)`` this does not wait for an
     alert: it answers for the screen as it is now, at the cost of one
     SpringBoard query. It taps the button again while the alert stays up,
     since an alert drops a tap that lands while it is still being presented,
     and returns once the alert has gone.

     - Parameters:
       - accepting: When `true` (default) taps an ``acceptButtonLabels``
         button; when `false` taps a ``dismissButtonLabels`` button.
       - labels: Explicit button labels to try, overriding `accepting`.
     */
    @MainActor
    @discardableResult
    public static func dismissIfPresent(accepting: Bool = true, labels: [String]? = nil) -> Bool {
      let alert = springboard.alerts.firstMatch
      guard alert.exists else { return false }
      for label in buttonLabels(accepting: accepting, labels: labels) {
        let button = alert.buttons[label]
        if button.exists {
          tap(button, untilGone: alert)
          return true
        }
      }
      return false
    }

    @MainActor
    private static func tap(_ button: XCUIElement, untilGone alert: XCUIElement) {
      for _ in 1...maxDismissalTaps {
        guard button.exists else { return }
        button.tap()
        if !alert.exists || alert.waitForNonExistence(timeout: dismissalTimeout) { return }
      }
    }

    private static func buttonLabels(accepting: Bool, labels: [String]?) -> [String] {
      labels ?? (accepting ? acceptButtonLabels : dismissButtonLabels)
    }
  #endif
}

#if os(iOS)
  /**
   A test or suite trait that clears system alerts out of the way of the kit's
   tap helpers.

   While a test with this trait runs, ``XCUIElement/forceTap(holdFor:)``,
   ``XCUIElement/tapStable(timeout:holdFor:sourceLocation:)``,
   ``XCUIElement/coordinateTapWhenFrameStable(timeout:holdFor:sourceLocation:)``,
   the `tap(until…)` retries, and ``XCUIElement/setSwitch(to:in:maxAttempts:)`` first
   look for a system alert and, if one is up, tap the first of its buttons
   labeled with one of ``buttonLabels``. So do the helpers that tap through
   `forceTap`. Use it for an alert whose timing you cannot predict; where you
   know when an alert appears, call
   ``SystemAlert/dismiss(accepting:labels:timeout:)`` there instead.

   ```swift
   @MainActor
   @Suite(.handlingSystemAlerts(buttonLabels: ["Allow While Using App"]))
   struct LocationTests { … }
   ```

   Each of those taps then costs one SpringBoard query. The kit's swipes and
   drags, and XCUIAutomation's own `tap()` and `click()`, do not consult the
   trait.
   */
  public struct SystemAlertHandling: TestTrait, SuiteTrait, TestScoping {
    /// The labels of the buttons to tap, tried in order.
    public var buttonLabels: [String]

    @concurrent
    public func provideScope(
      for _: Test,
      testCase _: Test.Case?,
      performing function: @concurrent @Sendable () async throws -> Void
    ) async throws {
      try await SystemAlert.$handledButtonLabels.withValue(buttonLabels) { try await function() }
    }
  }

  extension Trait where Self == SystemAlertHandling {
    /**
     Clear system alerts out of the way of the kit's tap helpers by tapping the
     first button labeled with one of `buttonLabels`.

     - Parameter buttonLabels: The labels of the buttons to tap, tried in
       order. Defaults to ``SystemAlert/acceptButtonLabels``.
     */
    public static func handlingSystemAlerts(
      buttonLabels: [String] = SystemAlert.acceptButtonLabels
    ) -> Self {
      Self(buttonLabels: buttonLabels)
    }
  }
#endif

/// Dismiss the system alert on screen when a ``SystemAlertHandling`` trait asks for it.
@MainActor
func dismissHandledSystemAlert() {
  #if os(iOS)
    guard let labels = SystemAlert.handledButtonLabels else { return }
    SystemAlert.dismissIfPresent(labels: labels)
  #endif
}
