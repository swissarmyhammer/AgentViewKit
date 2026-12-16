// swift-tools-version: 6.2

import PackageDescription

/// The root package, as this manifest names it in each product dependency.
///
/// SwiftPM names a path dependency after its directory, not after the `name:`
/// of its manifest (`AgentViewKit`). The directory is the checkout of the
/// repository: `AgentViewKit` in a plain clone, and the name of the worktree
/// folder in a git worktree. So the name comes from the folder above this
/// package, and the manifest builds in both.
let rootPackageName = Context.packageDirectory.split(separator: "/").dropLast().last.map(String.init) ?? "AgentViewKit"

/// The isolation of the root targets (SE-0466): each declaration defaults to
/// `@MainActor`.
let mainActorIsolated: [SwiftSetting] = [.defaultIsolation(MainActor.self)]

/// The products of the root package that the tests link: the kit, its style,
/// the agent-specific test helpers, and the scripted agents of the demo app.
let rootProducts: [Target.Dependency] = [
  .product(name: "AgentViewKit", package: rootPackageName),
  .product(name: "AgentViewKitStyle", package: rootPackageName),
  .product(name: "AgentViewKitTestSupport", package: rootPackageName),
  .product(name: "AgentViewKitDemoSupport", package: rootPackageName),
]

/// The EditorKit products that the measures import: the views, the style and
/// the theme of the kit, and the hosted window helpers of `EditorTestSupport`.
let editorKitProducts: [Target.Dependency] = [
  .product(name: "EditorSwiftUI", package: "EditorKit"),
  .product(name: "EditorTheme", package: "EditorKit"),
  .product(name: "EditorStyle", package: "EditorKit"),
  .product(name: "EditorDiff", package: "EditorKit"),
  .product(name: "EditorCommands", package: "EditorKit"),
  .product(name: "EditorCommandsUI", package: "EditorKit"),
  .product(name: "EditorComplete", package: "EditorKit"),
  .product(name: "EditorExtensions", package: "EditorKit"),
  .product(name: "EditorInspector", package: "EditorKit"),
  .product(name: "EditorInspectorTestSupport", package: "EditorKit"),
  .product(name: "EditorCommandsTestSupport", package: "EditorKit"),
  .product(name: "EditorTestSupport", package: "EditorKit"),
]

/// The ACP products: the wire types, the share snapshot of a read-only
/// session, and the client connection.
let acpProducts: [Target.Dependency] = [
  .product(name: "FoundationModelsACP", package: "FoundationModelsACP"),
  .product(name: "ACPMarkdown", package: "FoundationModelsACP"),
  .product(name: "FoundationModelsACPClient", package: "FoundationModelsACPClient"),
]

/// The SwiftPM manifest for the AgentViewKit speed measures.
///
/// `swift test -c release --package-path PerformanceTests` measures the scroll
/// of a long thread in a real window. The numbers mean something only in a
/// release build, and the files of `IntegrationTests` do not build in release
/// (the files of `#if DEBUG` hold types that other files use), so the measures
/// are a package of their own, as the review gallery is. Its tests exist only
/// in a release build (`#if !DEBUG`).
let package = Package(
  name: "PerformanceTests",
  // The same floor as the root package.
  platforms: [
    .macOS("27.0")
  ],
  dependencies: [
    .package(path: ".."),
    // The URL and the pin are the ones of the root manifest, so SwiftPM
    // resolves one copy of each package.
    .package(url: "git@github.com:swissarmyhammer/EditorKit.git", branch: "main"),
    .package(url: "git@github.com:swissarmyhammer/FoundationModelsACP.git", branch: "main"),
    .package(url: "git@github.com:swissarmyhammer/FoundationModelsACPClient.git", branch: "main"),
  ],
  targets: [
    .testTarget(
      name: "ScrollPerformanceTests",
      dependencies: rootProducts + editorKitProducts + acpProducts,
      // AgentViewKitDemoSupport and AgentViewKitTestSupport reach the Router of
      // FoundationModelsACPAgent, whose llama.cpp C++ modules declare `requires
      // cplusplus`. Thus this target needs C++ interoperability too.
      swiftSettings: mainActorIsolated + [.interoperabilityMode(.Cxx)]
    )
  ],
  // The same language mode as the root manifest.
  swiftLanguageModes: [.v6]
)
