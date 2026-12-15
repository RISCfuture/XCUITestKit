# XCUITestKit

[![CI](https://github.com/RISCfuture/XCUITestKit/actions/workflows/ci.yml/badge.svg)](https://github.com/RISCfuture/XCUITestKit/actions/workflows/ci.yml)

A shared robustness toolkit for Swift Testing UI tests on iOS, macOS, watchOS,
and visionOS, built on XCUIAutomation. It consolidates the wait / tap / text-entry / page-object helpers that
several apps had each reinvented, and adds the one mitigation they were all
missing: recovery from the accessibility-server failures that dominate slow-CI
flakes.

## Requirements

- A UI-test target on iOS 16+, macOS 13+, watchOS 9+, or visionOS 1+.
- Built with Xcode's toolchain — XCUIAutomation ships with Xcode, not the
  open-source swift.org toolchain. UI tests written with Swift Testing need
  Xcode 27.3 or later.

The kit links XCUIAutomation and Swift Testing, not XCTest. Its asserting
helpers record Swift Testing issues, attributed to the caller through a
`sourceLocation` parameter that defaults to the call site; a file that calls one
imports `Testing`. An issue recorded from an `XCTestCase` is reported as an
XCTest failure, so a bundle can move its tests over one file at a time.

The platform-agnostic core (timeouts, waits, asserts, frame-stability taps,
scrolling, retry/recovery) works on all four platforms. The soft-keyboard,
SpringBoard, and tab-bar helpers (`clearAndType`, `dismissKeyboardStable`,
`scrollToTop`, `tabButton`/`tapTab`, `SystemAlert.dismiss` / `SystemAlert.dismissIfPresent` /
`SystemAlert.springboard`, and the `.handlingSystemAlerts()` trait) are iOS-only, and the window / menu-bar / tab helpers
(`focusWindow`, `clickMenuItem`, `selectTab` / `selectSettingsTab` / `openSettings`) are
macOS-only.
tvOS is unsupported: it has no coordinate/touch/swipe XCUIAutomation surface (it is
`XCUIRemote` focus-driven), so the interaction helpers cannot apply.

## Installation

Add the package to your project and link `XCUITestKit` from your **UI-test
target only** (`CloudKitSchemaTesting`, below, goes in a unit-test target
instead):

```swift
.package(url: "https://github.com/RISCfuture/XCUITestKit", from: "2.0.0")
```

```swift
.testTarget(
  name: "MyAppUITests",
  dependencies: [.product(name: "XCUITestKit", package: "XCUITestKit")]
)
```

## What's inside

| Type | Purpose |
|------|---------|
| `ScaledTimeouts` | CI-scalable timeouts. Reads a multiplier from `XCUITEST_TIMEOUT_MULTIPLIER` (positive `Double`); defaults to `1` locally. Exposes `element` / `short` / `slowElement` / `launch`. |
| `XCUIElement` waits | `wait`, `wait(scaledSeconds:)`, `waitFor(_:)`, `waitUntilHittable`, `waitUntilGone`, and asserting variants `assertExists` / `assertHidden` / `assertNeverAppears` (each takes an optional leading `message` appended to the kit's auto-generated failure text). Each returns at once when its condition already holds, where XCUIAutomation's own waits take about a second to report it. Every helper that waits is async, suspends the test while it waits, and looks again until its deadline when XCUIAutomation cuts one of its own waits short (see `.terminatesApp`). The asserting variants record a Swift Testing issue at the caller's `sourceLocation`. |
| `XCUIElement` interaction | `forceTap`, `tapStable` / `coordinateTapWhenFrameStable` (frame-stability polling to dodge "Activation point invalid" and Liquid Glass hittability; each holds the touch for `tapHoldDuration`, because an iOS 26 SwiftUI control drops an instantaneous one — pass `holdFor: 0` to opt out), `waitUntilFrameStable` (non-asserting frame settle), `waitUntilSettled` (the same, also waiting for the element to exist and be hittable — use it on a just-opened macOS window before its first click), `isVisible`, `isOn` (normalizes a toggle/switch/checkbox's `Int`/`String`/`Bool` value bridging), `setSwitch(to:)` (drive a toggle to a state and report whether it got there, lengthening the hold on each retry), `makeVisible` (reveal an element inside a known scroll container), `swipeToTop` (swipe a scroll container down until its content stops moving), `commitByMovingFocus` (end editing on a Return-less `numberPad`/`decimalPad` field by focusing a sibling). |
| `XCUIApplication` queries | `descendant(id:)` (identifier lookup, any type), `staticText(value:)` (find a `Text` by the string it shows — SwiftUI surfaces it as `value`, not `label`). |
| `XCUIElement.clearAndType(_:app:perCharacter:)` _(iOS)_ | Clears and types text, **asserting the soft keyboard surfaced before typing** (kills the "Neither element nor any descendant has keyboard focus" flake) and clearing by reading the value back. `perCharacter` types one character at a time for self-canonicalizing formatter fields where a single burst races the format round-trip. |
| `XCUIApplication` helpers | `scrollToElement(_:direction:maxSwipes:)` (whole-screen directional scroll with a home-indicator-safe buffer; complements `makeVisible`), `launchAndWaitUntilReady` (foreground wait scaled by the multiplier; disables `os_log` stderr mirroring). iOS-only: `tabButton` / `tapTab` (iPhone tab bar vs iPad floating tabs), `dismissKeyboardStable(doneButtonIdentifier:)` (taps a Done button by identifier first, then nav-bar/swipe fallbacks), `scrollToTop`. macOS-only: `focusWindow(_:openingWith:modifiers:)` (raises **and focuses** a window by title, re-sending its scene shortcut so focus transfers across overlapping restored windows where `click()` only raises), `clickMenuItem(_:in:)` (drive a menu-bar command with no shortcut, matching the item by identifier or title), `selectTab(_:)` / `selectSettingsTab(_:)` / `openSettings()` (drive a SwiftUI `TabView`/`Settings` scene, whose tabs are `Button`s addressed by `title`; `selectSettingsTab` confirms the switch via the settings window's title). |
| `SystemAlert` _(iOS)_ | `dismiss(accepting:labels:timeout:)` taps a permission prompt's button on SpringBoard at a known point in the flow, polling until it appears; `dismissIfPresent(accepting:labels:)` answers for the screen as it is now. For a prompt whose timing you cannot predict, the `.handlingSystemAlerts(buttonLabels:)` test or suite trait has the kit's tap helpers (`forceTap` and the helpers built on it, `tapStable`, `coordinateTapWhenFrameStable`, the `tap(until…)` retries, `setSwitch`) clear it first. |
| `AppTermination` | The `.terminatesApp` test or suite trait terminates the target application, and every app `launchAndWaitUntilReady` launched, when each test ends. Give it to every UI-test suite: see [Usage](#usage). |
| `AXRecovery` | `run(maxAttempts:isHealthy:relaunch:action:)` — do → probe health → terminate+relaunch → retry. The in-test complement to a CI "retry on a fresh simulator" pass; targets `kAXErrorServerNotFound`. |

## Usage

```swift
import Testing
import XCUIAutomation
import XCUITestKit

@MainActor
@Suite(.terminatesApp, .handlingSystemAlerts(buttonLabels: ["Allow While Using App"]))
struct `About screen` {
  let app = XCUIApplication()

  init() async {
    await app.launchAndWaitUntilReady(readyElement: { $0.tabBars.firstMatch })
  }

  @Test
  func `shows the user's name`() async {
    app.tapTab("About")
    await app.navigationBars["About"].assertExists()

    let nameField = app.textFields["fullName"]
    await nameField.clearAndType("Ada Lovelace", app: app)
    #expect(nameField.value as? String == "Ada Lovelace")
  }
}
```

Give every UI-test suite the `.terminatesApp` trait. When a test ends with its
app still running, the next test's `launch()` terminates it, and XCTest then
waits up to 20 seconds for a crash report from it while the new test runs. When
that wait gives up, about 20 seconds into the new test, every blocking
XCUIAutomation call in flight is interrupted: element waits return `false` at
once, and other blocking calls throw "Interrupted by waiter". The trait
terminates the app at the end of each test, so the next launch has nothing to
terminate.

A helper that asserts on its caller's behalf takes a `sourceLocation` and passes
it on, so a failure points at the test rather than the helper:

```swift
func assertShown(sourceLocation: SourceLocation = #_sourceLocation) async {
  await sheet.assertExists(sourceLocation: sourceLocation)
}
```

Set the CI multiplier in your UI-test plan's environment variables, e.g.
`XCUITEST_TIMEOUT_MULTIPLIER = 3`, so every wait scales up on slow runners
without touching test code. From `xcodebuild`, pass it as
`TEST_RUNNER_XCUITEST_TIMEOUT_MULTIPLIER=3`.

## CI: hardened simulator setup

`ci-templates/setup-ios-simulator/action.yml` is a composite action that captures
the simulator-setup boilerplate (disable services → select Xcode → ensure
runtime → create → boot → configure → **settle**), including a
LaunchServices-migration settle gate so install/launch does not race a
half-booted device. It creates the simulator on an iOS runtime that supports
the requested device type, downloading one if none is installed — including a
device-specific runtime, such as the one iPhone Duo requires. Reference it from
a consuming app's workflow, pinned to a release tag rather than `main`:

```yaml
- id: sim
  uses: RISCfuture/XCUITestKit/ci-templates/setup-ios-simulator@2.0.0
  with:
    device: "iPhone 17 Pro"
    device-type: com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro
    raise-pty-cap: "true"
- run: xcodebuild test-without-building -destination "platform=iOS Simulator,id=${{ steps.sim.outputs.udid }}" ...
```

The broader UI-test CI standard these helpers support: a per-job
`timeout-minutes`, dropping unstable older-iOS UI legs (covering them via
build + unit), and an `xcresult` retry gate that counts a test as failed only if
every iteration failed.

## CloudKit schema checks

Production builds can't add CloudKit record types or fields, so a SwiftData model
property missing from a container's Production schema never leaves the device —
silently. Two pieces catch that before it ships.

**`CloudKitSchemaTesting`** is a separate library for an app's **unit-test**
target. Commit a Production export (`xcrun cktool export-schema --environment
production`) to the repository, then assert it covers the models the app syncs:

```swift
import CloudKitSchemaTesting
import Foundation
import Testing

struct CloudKitSchemaTests {
  @Test func productionCoversSyncedModels() {
    let schema = URL(filePath: #filePath)
      .deletingLastPathComponent()
      .appending(path: "../CloudKit/schema.ckdb")
    expectSchema(at: schema, covers: [Note.self, Tag.self])
  }
}
```

Each missing record type, missing field, or mismatched field type is recorded as
a Swift Testing **warning**, so a model change can be developed before its schema
is deployed. Set `CLOUDKIT_SCHEMA_STRICT=1` (from `xcodebuild`,
`TEST_RUNNER_CLOUDKIT_SCHEMA_STRICT=1`) to make them failures.

**`.github/workflows/cloudkit-schema.yml`** is a reusable workflow. Its
`production` job exports the live Production schema and fails unless it matches
the committed file, catching a console deploy nobody re-exported. Given a
`scheme` and `only-testing` (`MyAppTests/CloudKitSchemaTests` — a suite's Swift
identifier, not its display name), its `models` job runs the schema test
strictly, failing if it selects no tests; call it that way from a release
workflow to block shipping a model Production can't hold. It reads the
CloudKit management token from a certificates repository's `bin/cloudkit-token`,
and names no team or container of its own. See the header of the workflow for its
inputs.

## License

MIT — see [LICENSE.md](LICENSE.md).
