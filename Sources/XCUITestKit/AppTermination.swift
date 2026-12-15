public import Testing
import XCUIAutomation

/**
 A test or suite trait that terminates the apps a test ran when the test ends, whether it passes,
 fails, or throws.

 Under Xcode 27.3, a test that ends with its app still running leaves XCTest monitoring that app.
 The next test's `launch()` terminates it, and XCTest then waits up to 20 seconds for a crash report
 from it, with the new test running inside that wait. When the wait gives up, about 20 seconds into
 the new test, it interrupts every blocking XCUIAutomation call in flight: element waits return
 `false` at once, and other blocking calls throw "Interrupted by waiter". Terminating the app at the
 end of each test leaves the next launch nothing to terminate, so no such wait starts.

 ```swift
 @MainActor
 @Suite(.terminatesApp)
 struct `About screen` { … }
 ```

 On a suite, the trait applies to each test in it. When a test ends, the trait terminates the
 target application, `XCUIApplication()`, and every app that
 ``XCUIAutomation/XCUIApplication/launchAndWaitUntilReady(readyElement:foregroundTimeout:disablingLogStderrMirroring:)``
 launched during the test, including apps launched by bundle identifier. It skips an app that is
 not running. An app launched by calling `launch()` directly on an instance made with
 `XCUIApplication(bundleIdentifier:)` is not terminated; launch it through
 `launchAndWaitUntilReady` instead, or terminate it in the test.

 The test bundle needs a target application, since `XCUIApplication()` requires one.
 */
public struct AppTermination: TestTrait, SuiteTrait, TestScoping {
  /// The apps launched during the running test, while an ``AppTermination`` trait tracks them.
  @TaskLocal static var launchedApps: LaunchedApps?

  public var isRecursive: Bool { true }

  @concurrent
  public func provideScope(
    for _: Test,
    testCase _: Test.Case?,
    performing function: @concurrent @Sendable () async throws -> Void
  ) async throws {
    let launchedApps = LaunchedApps()
    do {
      try await Self.$launchedApps.withValue(launchedApps) { try await function() }
    } catch {
      await launchedApps.terminateAll()
      throw error
    }
    await launchedApps.terminateAll()
  }
}

extension Trait where Self == AppTermination {
  /// Terminate the target application, and every app the kit launched, when each test ends.
  public static var terminatesApp: Self { Self() }
}

/// The apps launched while an ``AppTermination`` trait scopes the running test.
@MainActor
final class LaunchedApps {
  private var apps: [XCUIApplication] = []

  /// Track `app` for termination when the test ends.
  func add(_ app: XCUIApplication) {
    if !apps.contains(where: { $0 === app }) { apps.append(app) }
  }

  /// Terminate each tracked app, and the target application, that is still running.
  func terminateAll() {
    for app in apps + [XCUIApplication()] where app.state != .notRunning {
      app.terminate()
    }
  }
}
