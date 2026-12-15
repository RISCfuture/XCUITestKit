// swift-tools-version: 6.2

import PackageDescription

let upcomingFeatures: [SwiftSetting] = [
  .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
  .enableUpcomingFeature("InferIsolatedConformances"),
  .enableUpcomingFeature("ImmutableWeakCaptures"),
  .enableUpcomingFeature("MemberImportVisibility"),
  .enableUpcomingFeature("ExistentialAny"),
  .enableUpcomingFeature("InternalImportsByDefault"),
  .strictMemorySafety()
]

// XCUITestKit links XCUIAutomation, which vends the XCUI* automation types, and
// Swift Testing, which it reports failures through. It is meant to be added to
// an app's UI-test bundle and built with Xcode's toolchain: XCUIAutomation
// ships only with Xcode, not with the open-source swift.org toolchain.
let package = Package(
  name: "XCUITestKit",
  platforms: [
    .iOS(.v16),
    .macOS(.v13),
    .watchOS(.v9),
    .visionOS(.v1)
  ],
  products: [
    .library(
      name: "XCUITestKit",
      targets: ["XCUITestKit"]
    ),
    .library(
      name: "CloudKitSchemaTesting",
      targets: ["CloudKitSchemaTesting"]
    )
  ],
  dependencies: [
    .package(url: "https://github.com/swiftlang/swift-docc-plugin", from: "1.5.0")
  ],
  targets: [
    .target(
      name: "XCUITestKit",
      swiftSettings: upcomingFeatures
    ),
    .testTarget(
      name: "XCUITestKitTests",
      dependencies: ["XCUITestKit"],
      swiftSettings: upcomingFeatures
    ),
    .target(
      name: "CloudKitSchemaTesting",
      swiftSettings: upcomingFeatures
    ),
    .testTarget(
      name: "CloudKitSchemaTestingTests",
      dependencies: ["CloudKitSchemaTesting"],
      swiftSettings: upcomingFeatures
    )
  ],
  swiftLanguageModes: [.v5, .v6]
)
