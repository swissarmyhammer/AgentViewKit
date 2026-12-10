// swift-tools-version: 6.2
//
// AgentViewKit: a SwiftUI agent UI component library (plan.md).
//
// plan.md §11 decision 1: two library products. The `AgentViewKit` target
// holds the views and the ACP helpers in `Sources/AgentViewKit/ACP/`. The
// views bind directly to the models of FoundationModelsACPClient. The target
// links FoundationModelsACP and FoundationModelsACPClient directly.
//
// AgentViewKit is the shared visual layer of the view kits (user decision,
// 2026-10-28). The `AgentViewKitStyle` target holds the shared look: the
// content tile, the selectable surface, the shared symbols, the file chips,
// the status bar and the diff renderer setup. It links only EditorKit, and
// no ACP product, so that SnapshotViewKit and KanbanViewKit link it with no
// ACP package in their closure. The `AgentViewKit` target links it and keeps
// no copy of it.
//
// The kit is an ACP client kit. It does not depend on FoundationModels,
// FoundationModelsRouter or FoundationModelsExtras. A FoundationModels agent
// and a Router agent reach the kit through FoundationModelsACPAgent and ACP
// (plan.md §1).
//
// Two more library products are test support only: `AgentViewKitTestSupport`
// and `AgentViewKitDemoSupport`. The nested `IntegrationTests/` package links
// them by path, because a test target of this package cannot be a dependency.
// No host of the kit links them (plan.md §11 decision 1). Each target name
// starts with `AgentViewKit`, because SwiftPM needs a target name to be unique
// in the whole package graph, and a host may link more than one view kit.
//
// The tiers of the tests (plan.md §11 decision 21). `swift test` here runs
// the unit tests only: no test of this package mounts a view in a window or a
// hosting view, or captures a window. The hosted tests are in a nested
// package, and run with `swift test --package-path IntegrationTests`. The
// review gallery is in another, and runs locally with
// `swift test --package-path ScreenshotTests`.

import PackageDescription

// MARK: - Isolation

/// The library targets default each declaration to `@MainActor` (SE-0466).
///
/// This is the EditorKit rule for UI targets. The client models of
/// FoundationModelsACPClient are `@MainActor`, so the targets that are not UI
/// use the same default.
let mainActorIsolated: [SwiftSetting] = [.defaultIsolation(MainActor.self)]

// MARK: - Dependency products

/// The EditorKit products that the model and view target links.
let editorKitProducts: [Target.Dependency] = [
  .product(name: "EditorSwiftUI", package: "EditorKit"),
  .product(name: "EditorCore", package: "EditorKit"),
  .product(name: "EditorText", package: "EditorKit"),
  .product(name: "EditorTheme", package: "EditorKit"),
  .product(name: "EditorCommands", package: "EditorKit"),
  .product(name: "EditorCommandsUI", package: "EditorKit"),
  .product(name: "EditorComplete", package: "EditorKit"),
  .product(name: "EditorDecorations", package: "EditorKit"),
  // The completion source protocol and its value types (plan.md §4.1).
  .product(name: "EditorExtensions", package: "EditorKit"),
  // The unified diff parser under the default diff renderer (plan.md §4.1,
  // decision 12). The view of the renderer is in `EditorSwiftUI`.
  .product(name: "EditorDiff", package: "EditorKit"),
  // The shared style of the kits: the radius scale and the layout tokens
  // (`\.editorStyle`), the concentric surface shape, the inline edge, the
  // floating glass and the status and priority symbols (KanbanViewKit
  // plan.md §5.1, decision 18).
  .product(name: "EditorStyle", package: "EditorKit"),
  // The inspector: `Inspectable`, `InspectorView` and its field kinds. Each
  // inspector of the kit is an `InspectorView`, and the client models have
  // an inspection (`Sources/AgentViewKit/Inspection/`).
  .product(name: "EditorInspector", package: "EditorKit"),
  // The shared Trash of the kits: `TrashList`, the Trash commands and the
  // alerts of Finder. The session Trash and the session list use it.
  .product(name: "EditorTrash", package: "EditorKit"),
]

/// The EditorKit products that the style target links: the shared style and
/// the theme, the SwiftUI views and the diff parser of the diff renderer, the
/// focus segment of a scope kind, and the look of the selection and the focus
/// of an item (`.selectableItem`, EditorKit style.md, "Selection and focus").
/// None of them links an ACP product. `EditorSwiftUI` links
/// `EditorCommandsUI` already, so the closure of the style target does not
/// grow.
let styleEditorKitProducts: [Target.Dependency] = [
  .product(name: "EditorStyle", package: "EditorKit"),
  .product(name: "EditorTheme", package: "EditorKit"),
  .product(name: "EditorSwiftUI", package: "EditorKit"),
  .product(name: "EditorDiff", package: "EditorKit"),
  .product(name: "EditorCommands", package: "EditorKit"),
  .product(name: "EditorCommandsUI", package: "EditorKit"),
]

/// The ACP products: the wire types, the client connection, and the Markdown
/// renderer of a session (`SessionMarkdown`, D202), whose options and labels
/// the Export as Markdown… verb gives to `SessionModel.markdown(options:)`.
/// The kit target links them directly (plan.md §11 decision 1).
let acpProducts: [Target.Dependency] = [
  .product(name: "FoundationModelsACP", package: "FoundationModelsACP"),
  .product(name: "ACPMarkdown", package: "FoundationModelsACP"),
  .product(name: "FoundationModelsACPClient", package: "FoundationModelsACPClient"),
]

/// The agent product of the demo app. Only the demo-only target
/// `AgentViewKitDemoSupport` links it: the ACP tab runs
/// FoundationModelsACPAgent in the process of the app with the live model,
/// and the Gallery tab runs it over the recorded sessions with the stub model.
/// The kit target does not import it.
let demoAgentProducts: [Target.Dependency] = [
  .product(name: "FoundationModelsACPAgent", package: "FoundationModelsACPAgent")
]

/// The EditorKit products that the demo support target links: the button
/// of the toolbar of the gallery columns and the choice fields
/// (`EditorSwiftUI`), the scroll view and the style tokens (`EditorStyle`),
/// the themes of the Gallery look (`EditorTheme`), the spinner of the start
/// view and the key router of the settings sheet (`EditorCommandsUI`), the
/// commands of the ACP tab (`EditorCommands`), and the forms of the settings
/// sheet and of the Gallery look (`EditorInspector`).
let demoSupportEditorKitProducts: [Target.Dependency] = [
  .product(name: "EditorSwiftUI", package: "EditorKit"),
  .product(name: "EditorCommands", package: "EditorKit"),
  .product(name: "EditorStyle", package: "EditorKit"),
  .product(name: "EditorTheme", package: "EditorKit"),
  .product(name: "EditorCommandsUI", package: "EditorKit"),
  .product(name: "EditorInspector", package: "EditorKit"),
]

/// The EditorKit test support products that the model and view tests link:
/// the recording command system, the hosted window and accessibility
/// helpers, such as the accessibility hit test, and the secret name check of
/// the inspections (`expectSecretRowsMarked()`).
let editorKitTestSupportProducts: [Target.Dependency] = [
  .product(name: "EditorCommandsTestSupport", package: "EditorKit"),
  .product(name: "EditorTestSupport", package: "EditorKit"),
  .product(name: "EditorInspectorTestSupport", package: "EditorKit"),
]

/// The EditorKit test support product that the style tests link: the hosted
/// window and accessibility helpers. The recording command system is not in
/// it, because no style view registers a command.
let styleTestSupportProducts: [Target.Dependency] = [
  .product(name: "EditorTestSupport", package: "EditorKit")
]

/// The template engine of the text that the kit builds in loops: the Markdown
/// export and the copy text
/// (`Sources/AgentViewKit/Text/TextTemplates.swift`).
/// Docs/decisions/dependencies.md records the version.
let templateEngineProducts: [Target.Dependency] = [
  .product(name: "Stencil", package: "Stencil")
]

/// libgit2 in the process, for the git modules and the language probe of the
/// status line (D194: never a `git` program). The pin is the pin of
/// EditorKit, because SwiftPM resolves one copy of the `libgit2` target.
let gitProducts: [Target.Dependency] = [
  .product(name: "libgit2", package: "swift-libgit2")
]

/// The shared FSEvents watcher of the family: one stream for each host, and
/// the proof that FSEvents gives the events of each watched folder. The
/// status line follows the working folder with it.
let folderWatchProducts: [Target.Dependency] = [
  .product(name: "FolderWatch", package: "FolderWatch")
]

/// The fakes of the FSEvents service and of the clock of FolderWatch, for
/// the tests of the status line.
let folderWatchTestSupportProducts: [Target.Dependency] = [
  .product(name: "FolderWatchTestSupport", package: "FolderWatch")
]

/// The content-safety check of the telemetry of the family, for the tests
/// that prove that a secret goes to no log: the capture of the swift-log
/// records, the spans and the metrics of a test (`TelemetryCapture`), and the
/// swift-log API that writes the marker of the check. The client models of
/// FoundationModelsACPClient log only through swift-log. No library target
/// links these products.
let telemetryTestSupportProducts: [Target.Dependency] = [
  .product(name: "TelemetryTestSupport", package: "FoundationModelsExtras"),
  .product(name: "Logging", package: "swift-log"),
]

let package = Package(
  name: "AgentViewKit",
  // The language of the source strings of the string catalog of the kit.
  defaultLocalization: "en",
  platforms: [
    .macOS("27.0")
  ],
  products: [
    .library(name: "AgentViewKit", targets: ["AgentViewKit"]),
    .library(name: "AgentViewKitStyle", targets: ["AgentViewKitStyle"]),
    // Test support only, for the nested IntegrationTests package.
    .library(name: "AgentViewKitTestSupport", targets: ["AgentViewKitTestSupport"]),
    .library(name: "AgentViewKitDemoSupport", targets: ["AgentViewKitDemoSupport"]),
  ],
  dependencies: [
    // The in-family packages use the SSH URL and `branch: "main"`, as each
    // sibling package does. EditorKit is pre-1.0 and has no tag (plan.md §4.1).
    .package(url: "git@github.com:swissarmyhammer/EditorKit.git", branch: "main"),
    .package(url: "git@github.com:swissarmyhammer/FoundationModelsACP.git", branch: "main"),
    .package(url: "git@github.com:swissarmyhammer/FoundationModelsACPClient.git", branch: "main"),
    // The agent of the ACP tab and of the Gallery tab of the demo app. Only
    // `AgentViewKitDemoSupport` links it, so a host of the kit does not build
    // it.
    .package(url: "git@github.com:swissarmyhammer/FoundationModelsACPAgent.git", branch: "main"),
    // The shared folder watcher (coordinator decision, 2026-12-07).
    .package(url: "git@github.com:swissarmyhammer/FolderWatch.git", branch: "main"),
    // The content-safety check of the telemetry of the family, for the unit
    // tests only (`telemetryTestSupportProducts`). The kit targets do not
    // link FoundationModelsExtras. A host resolves both packages in any case,
    // because FoundationModelsACPClient puts them into the graph, so these
    // lines add no package to the graph of a host. The URL, the branch and
    // the floor are the ones of FoundationModelsACPClient.
    .package(url: "git@github.com:swissarmyhammer/FoundationModelsExtras.git", branch: "main"),
    .package(url: "https://github.com/apple/swift-log.git", from: "1.15.1"),
    // The template engine is a 0.x package, so the pin is exact. It is the
    // same package and version as the template engine of
    // FoundationModelsExtras, which the skills use.
    .package(url: "https://github.com/stencilproject/Stencil.git", exact: "0.15.1"),
    // libgit2, with the exact pin of EditorKit.
    .package(url: "https://github.com/danielctull-forks/swift-libgit2.git", exact: "1.9.7"),
  ],
  targets: [
    // The shared look of the view kits. It links only EditorKit and no ACP
    // product. The string catalog holds its own English text.
    .target(
      name: "AgentViewKitStyle",
      dependencies: styleEditorKitProducts,
      resources: [
        .process("Resources/Localizable.xcstrings")
      ],
      swiftSettings: mainActorIsolated
    ),
    // The views and the ACP helpers. No target imports
    // FoundationModels, FoundationModelsRouter or FoundationModelsExtras.
    .target(
      name: "AgentViewKit",
      dependencies: ["AgentViewKitStyle"] + editorKitProducts + acpProducts + templateEngineProducts
        + gitProducts + folderWatchProducts,
      // The TextMate grammars of GrammarBundle, and their licenses. The string
      // catalog holds the English source text of each localized string of
      // the kit. Each `String(localized:)` call and each SwiftUI text key of
      // the kit names `bundle: .module`, so that a host app gets the text
      // from this catalog and not from its main bundle. Each entry has an
      // explicit English value in the `translated` state, because the build
      // does not compile an entry that has no value.
      resources: [
        .copy("Resources/Grammars"),
        // The Stencil templates of the text that the kit builds in loops.
        .copy("Resources/Templates"),
        // The language icons of the status line (Simple Icons, CC0).
        .copy("Resources/LanguageIcons"),
        .process("Resources/Localizable.xcstrings"),
      ],
      swiftSettings: mainActorIsolated
    ),
    // The agent-specific test helpers: the recording fakes, and the session
    // model over the scripted agent of `AgentViewKitDemoSupport`. The generic
    // helpers, such as the hosted view harness, are EditorKit's
    // `EditorTestSupport`.
    // Each test target that links a package target links it too. It is a
    // test support product, so that the nested packages and the unit tests
    // share one copy of each fixture; no host of the kit links it.
    .target(
      name: "AgentViewKitTestSupport",
      dependencies: ["AgentViewKit", "AgentViewKitDemoSupport"] + acpProducts + styleTestSupportProducts,
      swiftSettings: mainActorIsolated
    ),
    // The scripted in-memory ACP agent, the agent starter of the demo app
    // (`DemoAgent`), the launch options of the demo app, and the views of
    // the demo app that show EditorKit controls: the settings sheet of the
    // ACP tab, the start view of a tab and the look controls of the Gallery
    // tab. The ACP tests and the control tests of these views link this
    // target. The demo app (Examples/AgentViewKitDemo) compiles its sources
    // into the app. It is a test support product for the IntegrationTests
    // package; the two library products of a host are the kit and its style
    // (plan.md §11 decision 1). It links FoundationModelsACPAgent for the
    // agent of the ACP tab and of the Gallery tab, which runs in the process
    // of the app.
    .target(
      name: "AgentViewKitDemoSupport",
      dependencies: ["AgentViewKit"] + demoSupportEditorKitProducts + acpProducts + demoAgentProducts,
      swiftSettings: mainActorIsolated
    ),
    .testTarget(
      name: "AgentViewKitTests",
      dependencies: [
        "AgentViewKit",
        "AgentViewKitStyle",
        "AgentViewKitTestSupport",
        // The scripted wire agent and the in-memory demo agent of the ACP
        // tests.
        "AgentViewKitDemoSupport",
        // The Trash commands of the session Trash tests.
        .product(name: "EditorTrash", package: "EditorKit"),
      ]
        + acpProducts + editorKitTestSupportProducts + gitProducts + folderWatchProducts
        + folderWatchTestSupportProducts + telemetryTestSupportProducts,
      swiftSettings: mainActorIsolated
    ),
    // The unit tests of the public API of the style library. No file imports
    // it with `@testable`, so each test reads only what a host of the product
    // reads. It links no ACP product and no target of the kit. Its hosted
    // tests are in the IntegrationTests package.
    .testTarget(
      name: "AgentViewKitStyleTests",
      dependencies: ["AgentViewKitStyle"] + styleEditorKitProducts + styleTestSupportProducts,
      swiftSettings: mainActorIsolated
    ),
  ],
  swiftLanguageModes: [.v6]
)

// FoundationModelsACPAgent reaches the Router, whose llama.cpp C++ modules
// declare `requires cplusplus`. Each target that imports it, directly or
// through another module, needs C++ interoperability: the demo support
// target and the targets that depend on it. The kit targets (AgentViewKit,
// AgentViewKitStyle) do not get it, because a module built with C++
// interoperability forces it on each package that imports the module, for
// example KanbanViewKit and SnapshotViewKit.
let cxxInteropTargets: Set<String> = [
    "AgentViewKitDemoSupport", "AgentViewKitTestSupport", "AgentViewKitTests",
]
for target in package.targets where cxxInteropTargets.contains(target.name) {
    target.swiftSettings = (target.swiftSettings ?? []) + [.interoperabilityMode(.Cxx)]
}
