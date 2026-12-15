/**
 In-test recovery for the accessibility-server failures that dominate slow-CI
 UI-test flakes — most visibly "Failed to get matching snapshots: Error
 getting main window kAXErrorServerNotFound", where the app stops vending an
 accessibility snapshot and every subsequent query fails.

 XCUIAutomation surfaces that condition as a test failure rather than a
 catchable Swift error, so this helper cannot intercept the error directly.
 Instead it runs an action, probes whether the UI is queryable again, and on
 failure terminates + relaunches the app before retrying — the in-test
 complement to the CI-level "retry on a fresh simulator" strategy. Probe with
 a wait such as `XCUIElement.wait(timeout:)`, which reports a missing element
 rather than failing.

 Use it around the first query on a screen that is prone to the failure
 (e.g. immediately after launch, or entering a heavy screen):

 ```swift
 await AXRecovery.run(
   isHealthy: { await app.navigationBars["About"].wait() },
   relaunch: { app.terminate(); app.launch() },
   action: { await aboutPage.openAboutTab() }
 )
 ```
 */
@MainActor
public enum AXRecovery {
  /**
   Run `action`, then check `isHealthy`. If unhealthy, `relaunch` the app and
   retry, up to `maxAttempts` times. Returns the final health state.
   */
  @discardableResult
  public static func run(
    maxAttempts: UInt = 2,
    isHealthy: () async -> Bool,
    relaunch: () async -> Void,
    action: () async -> Void
  ) async -> Bool {
    let attempts = max(1, maxAttempts)
    for attempt in 1...attempts {
      await action()
      if await isHealthy() { return true }
      if attempt < attempts { await relaunch() }
    }
    return await isHealthy()
  }
}
