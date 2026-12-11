import EditorTestSupport
import Foundation
import Testing

/// The rule: every behavior is a named command, and a key is only a binding
/// of the keymap. No view of the kit handles a key (EditorKit
/// `FocusPathsAndCommands`, "Keys map to commands").
///
/// This structural test runs EditorKit's ``KeyEntryPointAudit`` (product
/// `EditorTestSupport`) over each Swift file under `Sources/` and
/// `Examples/`. The audit finds each key entry point of EditorKit's
/// ``KeyEntryPointAudit/standardPatterns``, such as a raw SwiftUI `Button`
/// with an action, an `.onTapGesture`, an `.onKeyPress` and a
/// `.keyboardShortcut`. ``AgentViewKitKeyAudit/patterns`` adds a
/// `TapGesture` and a tooltip (`.help(…)`): the kit shows no help text in the
/// UI. Each entry point must be on ``AgentViewKitKeyAudit/allowList`` with its
/// kind and its reason. A new entry point is not on the list, so the test
/// fails.
///
/// Fix a new entry point. Do not add it to the list:
///
/// - A button whose action is a command is `EditorButton(command:)`.
/// - Another button of the kit is EditorKit's `PressButton`, or a view with
///   `.pressCommand(_:isEnabled:action:)` in a scope of its own, so that its
///   action is its Press command (`control.press`).
/// - The default button of a card or a sheet is the default action of its
///   scope (`.defaultActionCommand(…)`), never
///   `.keyboardShortcut(.defaultAction)`.
/// - A button of a system alert is EditorKit's `EditorDialogAction`.
/// - A click that gives the focus to the scope of a view is EditorKit's
///   `.focusesScopeOnClick()`, and a click with modifier keys that the
///   keymap binds is `.commandClick(command:)`.
@Suite struct KeyEntryPointAuditTests {
  /// A production change that fails this test: a view of the kit adds a raw
  /// `Button` with an action, a tap gesture, a key handler, a key shortcut or
  /// a tooltip, or removes a listed one.
  @Test func eachEntryPointOfTheSourcesIsListed() throws {
    let findings = try AgentViewKitKeyAudit.audit()
    #expect(findings.isEmpty, "\(findings.map(\.description).joined(separator: "\n"))")
  }

  /// A production change that fails this test: the audit stops reading the
  /// sources of a library or the demo application.
  @Test func theAuditReadsTheSourcesAndTheExamples() throws {
    let paths = Set(try AgentViewKitKeyAudit.sourceFiles().map(\.path))
    let expected: Set = [
      "Sources/AgentViewKit/StatusLine/StatusLineView.swift",
      "Sources/AgentViewKitStyle/Status/StatusBar.swift",
      "Examples/AgentViewKitDemo/AgentViewKitDemoFeature/DemoRootView.swift",
    ]
    #expect(expected.isSubset(of: paths))
  }

  /// A production change that fails this test: an entry of the list has no
  /// reason.
  @Test func eachEntryHasAReason() {
    let entries = AgentViewKitKeyAudit.allowList.filter { $0.reason.isEmpty }
    #expect(entries.isEmpty, "\(entries.map { "\($0.file): \($0.pattern)" })")
  }

  /// A production change that fails this test: the audit does not read a raw
  /// `Button` with an action, a tap gesture, a key handler, a key shortcut or
  /// a tooltip in a new file.
  ///
  /// - Parameter planted: The new file and the one finding it gives.
  @Test(arguments: PlantedEntryPoint.all)
  func aPlantedEntryPointFailsTheAudit(_ planted: PlantedEntryPoint) throws {
    let file = KeyEntryPointAudit.SourceFile(path: planted.path, text: planted.text)
    #expect(AgentViewKitKeyAudit.findings(of: file) == [planted.finding])
  }

  /// A production change that fails this test: a listed file gets a second
  /// entry point of a listed kind, and the audit does not count it.
  @Test func aPlantedTapInAListedFileFailsTheAudit() throws {
    let path = "Sources/AgentViewKit/Items/ReasoningView.swift"
    let text = try String(contentsOf: AgentViewKitKeyAudit.packageRoot().appending(path: path), encoding: .utf8)
    let file = KeyEntryPointAudit.SourceFile(path: path, text: text + "\n  .onTapGesture { open() }\n")
    #expect(
      AgentViewKitKeyAudit.findings(of: file)
        == [KeyEntryPointAudit.Finding(file: path, pattern: "onTapGesture", found: 2, listed: 1)])
  }

  /// A production change that fails this test: the patterns of the kit count
  /// a button whose action is its Press command or a command, a button with
  /// an empty action, a value type named `Button` of a look, or the
  /// `help(of:)` method of a status line rendering.
  @Test func commandButtonsAndOtherNamesAreNoEntryPoints() {
    let file = KeyEntryPointAudit.SourceFile(
      path: "Sources/AgentViewKit/Buttons.swift",
      text: """
        PressButton("Retry") { retry() }
        EditorButton("Retry", systemImage: "arrow.clockwise") { retry() }
        EditorPlainButton("Retry") { retry() }
        EditorDialogAction("OK") { dismiss() }
        Button {} label: { Image(systemName: "circle") }
        Button {
        } label: {
          Image(systemName: "circle")
        }
        MessageActionsLook.Button(title: title, systemImage: symbol, isEnabled: true)
        rendering.help(of: .directory)
        public func help(of module: StatusLineModuleID) -> String? {
        .statusLineHelp(piece.help)
        """)
    #expect(KeyEntryPointAudit.entryPoints(in: file, patterns: AgentViewKitKeyAudit.patterns).isEmpty)
  }
}

/// A new source file with one kind of entry point, and the one finding of
/// the audit for it.
nonisolated struct PlantedEntryPoint: Sendable, CustomTestStringConvertible {
  /// The path of the file from the package root.
  let path: String

  /// The text of the file.
  let text: String

  /// The finding of the audit for the file.
  let finding: KeyEntryPointAudit.Finding

  var testDescription: String { path }

  /// Makes a planted file with no entry point on the allow list.
  ///
  /// - Parameters:
  ///   - path: The path of the file from the package root.
  ///   - text: The text of the file.
  ///   - pattern: The name of the pattern that the file holds.
  ///   - found: How many times the file holds the pattern.
  init(path: String, text: String, pattern: String, found: Int) {
    self.path = path
    self.text = text
    self.finding = KeyEntryPointAudit.Finding(file: path, pattern: pattern, found: found, listed: 0)
  }

  /// One file for each pattern: a raw `Button` on one line and over two
  /// lines, a tap gesture, a tap gesture value, a key handler, a key
  /// shortcut such as the default button of a sheet, and a tooltip as a
  /// modifier on its own line or after a call.
  static let all = [
    PlantedEntryPoint(
      path: "Sources/AgentViewKit/PlantedButton.swift",
      text: "HStack {\n  Button(\"Retry\") { retry() }\n  SwiftUI.Button {\n    retry()\n  } label: {}\n}\n",
      pattern: "Button", found: 2),
    PlantedEntryPoint(
      path: "Sources/AgentViewKit/PlantedTap.swift", text: "row\n  .onTapGesture(count: 2) { open() }\n",
      pattern: "onTapGesture", found: 1),
    PlantedEntryPoint(
      path: "Sources/AgentViewKit/PlantedTapGesture.swift",
      text:
        "row\n  .simultaneousGesture(TapGesture().onEnded { select() })\n"
        + "TapGesture().modifiers(.shift).onEnded { extend() }\n",
      pattern: "TapGesture", found: 2),
    PlantedEntryPoint(
      path: "Sources/AgentViewKit/PlantedKeys.swift",
      text: "view\n  .onKeyPress(.escape) { dismiss(); return .handled }\n",
      pattern: "onKeyPress", found: 1),
    PlantedEntryPoint(
      path: "Examples/AgentViewKitDemo/PlantedShortcut.swift",
      text: "EditorButton(\"Save\") { save() }\n  .keyboardShortcut(.defaultAction)\n",
      pattern: "keyboardShortcut", found: 1),
    PlantedEntryPoint(
      path: "Sources/AgentViewKit/PlantedHelp.swift",
      text: "Text(title)\n  .help(detail)\nText(title).help(Text(detail))\nhelp(Text(verbatim: detail))\n",
      pattern: "help", found: 3),
  ]
}

/// The patterns, the allow list and the folders of the AgentViewKit audit.
/// EditorKit's ``KeyEntryPointAudit`` reads the files and counts the entry
/// points.
enum AgentViewKitKeyAudit {
  /// A raw SwiftUI `Button` with an action: not a name that ends in
  /// `Button`, such as `PressButton(`, not a member of another type, such as
  /// the value type `MessageActionsLook.Button(`, and not an empty action,
  /// `Button {}`. EditorKit's standard `Button` pattern counts a member of
  /// another type, so this pattern takes its place.
  static let button = KeyEntryPointAudit.Pattern(
    name: "Button", regex: #"(^|[^A-Za-z0-9_.]|SwiftUI\.)Button(\(| ?\{(?!\s*\}))"#)

  /// A tap gesture value, such as `.simultaneousGesture(TapGesture()…)`:
  /// `TapGesture(` as a whole name.
  static let tapGesture = KeyEntryPointAudit.Pattern(name: "TapGesture", regex: #"(^|[^A-Za-z0-9_])TapGesture\("#)

  /// A tooltip: `help(` as a whole name, and not the method `help(of:)` of a
  /// status line rendering.
  static let tooltip = KeyEntryPointAudit.Pattern(name: "help", regex: #"(?<![A-Za-z0-9_])help\((?!of\b)"#)

  /// The entry-point patterns: EditorKit's standard patterns, with
  /// ``button`` in place of the standard `Button` pattern, and
  /// ``tapGesture`` and ``tooltip``, which the standard patterns do not have.
  static let patterns = KeyEntryPointAudit.standardPatterns.filter { $0.name != button.name }
    + [button, tapGesture, tooltip]

  /// The reason of each tooltip of card ^zs51pw4, which removes the tooltips
  /// of the kit.
  static let tooltipReason = "a tooltip that card ^zs51pw4 removes (no help text in the UI)"

  /// Each entry point of the sources, with its kind and its reason.
  ///
  /// EditorKit's ``KeyEntryPointAudit/Kind`` has no kind for a tooltip. A
  /// tooltip shows on the pointer, and no key reaches it, so a tooltip has
  /// the kind ``KeyEntryPointAudit/Kind/pointer``.
  static let allowList: [KeyEntryPointAudit.AllowEntry] = [
    // The clicks of the pointer that do not run a command yet. Card
    // ^rxve0vn moves each one to a command with EditorKit's
    // `.runsDefaultActionOnClick()` (EditorKit card ^zjkgxc4).
    KeyEntryPointAudit.AllowEntry(
      file: "Sources/AgentViewKit/Lists/AgentRowList.swift", pattern: "onTapGesture", count: 2, kind: .pointer,
      reason:
        "a double click opens a row; in a list that opens on a click, a click opens the row, or selects a "
        + "row that does not open; the row holds buttons of its own; the keys open it through "
        + "`agentRowList.open` and select it through the `nav.*` commands; card ^rxve0vn moves the clicks "
        + "to commands"),
    KeyEntryPointAudit.AllowEntry(
      file: "Sources/AgentViewKit/Items/ReasoningView.swift", pattern: "onTapGesture", kind: .pointer,
      reason:
        "a click on the header opens or closes the block, as its chevron button does through "
        + "`agent.toggleReasoning`; the header holds that button; card ^rxve0vn moves the click to "
        + "`agent.toggleReasoning`"),
    KeyEntryPointAudit.AllowEntry(
      file: "Sources/AgentViewKit/Attachments/AttachmentView.swift", pattern: "TapGesture", count: 2,
      kind: .pointer,
      reason:
        "a click selects the attachment, and a click with Shift or Command and another key extends or "
        + "toggles the selection; a `PressButton` takes each click as its press, also a click with modifier "
        + "keys; a Shift-click and a Command-click already run `agent.extendFileSelection` and "
        + "`agent.addFileToSelection` through `.commandClick`; card ^rxve0vn moves the other clicks to commands"),
    // The click of the pointer that runs a named command, which the keymap
    // also runs.
    KeyEntryPointAudit.AllowEntry(
      file: "Sources/AgentViewKit/StatusLine/StatusBarItems.swift", pattern: "onTapGesture", kind: .pointer,
      reason: "a click on the context item runs the command `agent.showContextUse` of the thread"),
    // The actions that VoiceOver lists.
    KeyEntryPointAudit.AllowEntry(
      file: "Sources/AgentViewKit/Attachments/AttachmentView.swift", pattern: "Button",
      kind: .accessibilityAction, reason: "VoiceOver lists each selection change of an attachment as an action"),
    // The tooltips that a card removes.
    KeyEntryPointAudit.AllowEntry(
      file: "Sources/AgentViewKit/Attachments/AttachmentView.swift", pattern: "help", kind: .pointer,
      reason: "the tooltip Show in the inspector, which cards ^3hyqmmg and ^zs51pw4 remove"),
    tooltipEntry(in: "Sources/AgentViewKit/Config/ConfigCategoryChoice.swift"),
    tooltipEntry(in: "Sources/AgentViewKit/Config/ConfigOptionsView.swift"),
    tooltipEntry(in: "Sources/AgentViewKit/Content/OutputChrome.swift", count: 2),
    tooltipEntry(in: "Sources/AgentViewKit/Elicitation/ElicitationFieldViews.swift"),
    tooltipEntry(in: "Sources/AgentViewKit/Input/AttachmentChips.swift"),
    tooltipEntry(in: "Sources/AgentViewKit/Items/ErrorView.swift"),
    tooltipEntry(in: "Sources/AgentViewKit/Items/MessageActions.swift"),
    tooltipEntry(in: "Sources/AgentViewKit/Items/RowHeader.swift"),
    tooltipEntry(in: "Sources/AgentViewKit/Items/SessionMessageView.swift"),
    tooltipEntry(in: "Sources/AgentViewKit/Items/StatusCaption.swift"),
    tooltipEntry(in: "Sources/AgentViewKit/Status/StateBanner.swift", count: 2),
    tooltipEntry(in: "Sources/AgentViewKit/Status/TaskListView.swift"),
    tooltipEntry(in: "Sources/AgentViewKit/Status/UsageRingView.swift"),
    tooltipEntry(in: "Sources/AgentViewKit/StatusLine/StatusBarItems.swift"),
    tooltipEntry(in: "Sources/AgentViewKit/StatusLine/StatusLineView.swift"),
    tooltipEntry(in: "Sources/AgentViewKit/Terminal/TerminalView.swift", count: 2),
    tooltipEntry(in: "Sources/AgentViewKitStyle/Status/StatusBar.swift"),
  ]

  /// The allow-list entry of the tooltips of card ^zs51pw4 in one file.
  ///
  /// - Parameters:
  ///   - file: The path of the file from the package root.
  ///   - count: How many tooltips the file has. Defaults to one.
  /// - Returns: The entry, with the kind ``KeyEntryPointAudit/Kind/pointer``
  ///   and ``tooltipReason``.
  static func tooltipEntry(
    in file: String, count: Int = KeyEntryPointAudit.AllowEntry.singleOccurrence
  ) -> KeyEntryPointAudit.AllowEntry {
    KeyEntryPointAudit.AllowEntry(
      file: file, pattern: tooltip.name, count: count, kind: .pointer, reason: tooltipReason)
  }

  /// The folders of the package root whose Swift files the audit reads: the
  /// sources, and the demo application, which teaches a host how to use the
  /// kit.
  static let auditedFolders = ["Sources", "Examples"]

  /// The error of an audit that cannot find the package root.
  struct NoPackageRoot: Error {}

  /// The manifest file that marks the package root.
  static let manifestName = "Package.swift"

  /// The package root: the nearest folder above this file that holds
  /// ``manifestName``.
  ///
  /// - Returns: The folder of the package.
  /// - Throws: ``NoPackageRoot`` when no folder above this file holds the
  ///   manifest.
  static func packageRoot() throws -> URL {
    let folders = sequence(first: URL(filePath: #filePath).deletingLastPathComponent()) { folder in
      folder.pathComponents.count > 1 ? folder.deletingLastPathComponent() : nil
    }
    let root = folders.first { folder in
      FileManager.default.fileExists(atPath: folder.appending(path: manifestName).path(percentEncoded: false))
    }
    guard let root else { throw NoPackageRoot() }
    return root
  }

  /// The audited folders under the package root.
  ///
  /// - Returns: The URL of each of ``auditedFolders``.
  /// - Throws: ``NoPackageRoot``.
  static func folders() throws -> [URL] {
    let root = try packageRoot()
    return auditedFolders.map { root.appending(path: $0) }
  }

  /// The Swift files under `Sources/` and `Examples/`, each with its path
  /// from the package root.
  ///
  /// - Returns: Each `.swift` file.
  /// - Throws: ``NoPackageRoot``, or the error of a folder or a file that
  ///   cannot be read.
  static func sourceFiles() throws -> [KeyEntryPointAudit.SourceFile] {
    try KeyEntryPointAudit.sourceFiles(in: folders())
  }

  /// Compares the entry points of `Sources/` and `Examples/` with
  /// ``allowList``.
  ///
  /// - Returns: One finding for each file and pattern whose count is not the
  ///   listed count. Empty when each entry point is listed and each entry is
  ///   found.
  /// - Throws: ``NoPackageRoot``, or the error of a folder or a file that
  ///   cannot be read.
  static func audit() throws -> [KeyEntryPointAudit.Finding] {
    try KeyEntryPointAudit.audit(folders: folders(), patterns: patterns, allowList: allowList)
  }

  /// Compares the entry points of one file with the entries of
  /// ``allowList`` for its path. A test audits one changed or new file this
  /// way, and does not read each pattern in each source file again.
  ///
  /// - Parameter file: The source file.
  /// - Returns: One finding for each pattern whose count in `file` is not the
  ///   listed count.
  static func findings(of file: KeyEntryPointAudit.SourceFile) -> [KeyEntryPointAudit.Finding] {
    KeyEntryPointAudit.audit(files: [file], patterns: patterns, allowList: allowList)
      .filter { $0.file == file.path }
  }
}
