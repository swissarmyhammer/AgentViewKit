import Foundation
import Testing

/// The rule: every behavior is a named command, and a key is only a binding
/// of the keymap. No view of the kit handles a key (EditorKit
/// `FocusPathsAndCommands`, "Keys map to commands").
///
/// This structural test reads each Swift file under `Sources/` and
/// `Examples/`, and finds each entry point that runs code with no command: a
/// raw SwiftUI `Button` with an action, an `.onTapGesture`, an `.onKeyPress`
/// and a `.keyboardShortcut`. It finds each tooltip (`.help(…)`) too: the kit
/// shows no help text in the UI. Each entry point must be on
/// ``KeyEntryPointAudit/allowList`` with its kind and its reason. A new entry
/// point is not on the list, so the test fails.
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
///
/// This is the AgentViewKit copy of EditorKit's `KeyEntryPointAuditTests`
/// (card ^r35tfdm).
@Suite struct KeyEntryPointAuditTests {
  /// A production change that fails this test: a view of the kit adds a raw
  /// `Button` with an action, a tap gesture, a key handler, a key shortcut or
  /// a tooltip, or removes a listed one.
  @Test func eachEntryPointOfTheSourcesIsListed() throws {
    let findings = KeyEntryPointAudit.audit(try KeyEntryPointAudit.sourceFiles())
    #expect(findings.isEmpty, "\(findings.joined(separator: "\n"))")
  }

  /// A production change that fails this test: the audit stops reading the
  /// sources of a library or the demo application.
  @Test func theAuditReadsTheSourcesAndTheExamples() throws {
    let paths = Set(try KeyEntryPointAudit.sourceFiles().map(\.path))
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
    let entries = KeyEntryPointAudit.allowList.filter { $0.reason.isEmpty }
    #expect(entries.isEmpty, "\(entries.map { "\($0.path): \($0.pattern)" })")
  }

  /// A production change that fails this test: the audit does not read a raw
  /// `Button` with an action, on one line or over two lines.
  @Test func aPlantedRawButtonFailsTheAudit() throws {
    let planted = KeyEntryPointAudit.SourceFile(
      path: "Sources/AgentViewKit/PlantedButton.swift",
      text: "HStack {\n  Button(\"Retry\") { retry() }\n  SwiftUI.Button {\n    retry()\n  } label: {}\n}\n")
    let findings = KeyEntryPointAudit.audit(try KeyEntryPointAudit.sourceFiles() + [planted])
    #expect(findings == ["Sources/AgentViewKit/PlantedButton.swift: Button, 2 found, 0 listed"])
  }

  /// A production change that fails this test: the audit does not read a tap
  /// gesture.
  @Test func aPlantedTapGestureFailsTheAudit() throws {
    let planted = KeyEntryPointAudit.SourceFile(
      path: "Sources/AgentViewKit/PlantedTap.swift", text: "row\n  .onTapGesture(count: 2) { open() }\n")
    let findings = KeyEntryPointAudit.audit(try KeyEntryPointAudit.sourceFiles() + [planted])
    #expect(findings == ["Sources/AgentViewKit/PlantedTap.swift: onTapGesture, 1 found, 0 listed"])
  }

  /// A production change that fails this test: the audit does not read a key
  /// handler of a view.
  @Test func aPlantedKeyHandlerFailsTheAudit() throws {
    let planted = KeyEntryPointAudit.SourceFile(
      path: "Sources/AgentViewKit/PlantedKeys.swift", text: "view\n  .onKeyPress(.escape) { dismiss(); return .handled }\n")
    let findings = KeyEntryPointAudit.audit(try KeyEntryPointAudit.sourceFiles() + [planted])
    #expect(findings == ["Sources/AgentViewKit/PlantedKeys.swift: onKeyPress, 1 found, 0 listed"])
  }

  /// A production change that fails this test: the audit does not read a key
  /// shortcut, such as the default button of a sheet.
  @Test func aPlantedKeyboardShortcutFailsTheAudit() throws {
    let planted = KeyEntryPointAudit.SourceFile(
      path: "Examples/AgentViewKitDemo/PlantedShortcut.swift",
      text: "EditorButton(\"Save\") { save() }\n  .keyboardShortcut(.defaultAction)\n")
    let findings = KeyEntryPointAudit.audit(try KeyEntryPointAudit.sourceFiles() + [planted])
    #expect(findings == ["Examples/AgentViewKitDemo/PlantedShortcut.swift: keyboardShortcut, 1 found, 0 listed"])
  }

  /// A production change that fails this test: the audit does not read a
  /// tooltip, as a modifier on its own line or after a call.
  @Test func aPlantedTooltipFailsTheAudit() throws {
    let planted = KeyEntryPointAudit.SourceFile(
      path: "Sources/AgentViewKit/PlantedHelp.swift",
      text: "Text(title)\n  .help(detail)\nText(title).help(Text(detail))\nhelp(Text(verbatim: detail))\n")
    let findings = KeyEntryPointAudit.audit(try KeyEntryPointAudit.sourceFiles() + [planted])
    #expect(findings == ["Sources/AgentViewKit/PlantedHelp.swift: help, 3 found, 0 listed"])
  }

  /// A production change that fails this test: a listed file gets a second
  /// entry point of a listed kind, and the audit does not count it.
  @Test func aPlantedTapInAListedFileFailsTheAudit() throws {
    let path = "Sources/AgentViewKit/Items/ReasoningView.swift"
    let files = try KeyEntryPointAudit.sourceFiles().map { file in
      file.path == path
        ? KeyEntryPointAudit.SourceFile(path: path, text: file.text + "\n  .onTapGesture { open() }\n")
        : file
    }
    #expect(KeyEntryPointAudit.audit(files) == ["\(path): onTapGesture, 2 found, 1 listed"])
  }

  /// A production change that fails this test: the audit counts a button
  /// whose action is its Press command or a command, a button with an empty
  /// action, a value type named `Button` of a look, or the `help(of:)`
  /// method of a status line rendering.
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
    #expect(KeyEntryPointAudit.entryPoints(in: file).isEmpty)
  }

  /// A production change that fails this test: the audit reads a comment
  /// that names an entry point.
  @Test func aCommentIsNoEntryPoint() {
    let file = KeyEntryPointAudit.SourceFile(
      path: "Sources/AgentViewKit/Notes.swift",
      text: "/// `.onKeyPress(.tab)` is not used here.\n  // .onTapGesture { open() }\n")
    #expect(KeyEntryPointAudit.entryPoints(in: file).isEmpty)
  }
}

/// The scan of ``KeyEntryPointAuditTests``.
enum KeyEntryPointAudit {
  /// One source file: its path from the package root, and its text.
  struct SourceFile {
    /// The path from the package root, such as
    /// `Sources/AgentViewKit/Items/ReasoningView.swift`.
    let path: String

    /// The text of the file.
    let text: String
  }

  /// Why a listed entry point stays.
  enum Kind {
    /// The entry point takes a click of the pointer on a view that holds
    /// buttons of its own, so it cannot be a `PressButton`, and no
    /// `.commandClick` of EditorKit takes a plain click
    /// (`KeyChord.isPlainClick`). The keys of the same work are commands of
    /// the keymap.
    case pointer

    /// The button is an action that VoiceOver lists for an element. No key
    /// reaches it.
    case accessibilityAction

    /// The tooltip is the work of a card that removes the tooltips of the
    /// kit. The reason names the card.
    case tooltip
  }

  /// One entry of the allow list.
  struct Entry {
    /// The path of the file from the package root.
    let path: String

    /// The name of the entry-point pattern (``patterns``).
    let pattern: String

    /// How many times the pattern occurs in the file.
    let count: Int

    /// Why the entry point stays.
    let kind: Kind

    /// Why the entry point stays, in words.
    let reason: String

    /// The number of times an entry finds its pattern when it gives no
    /// count.
    static let singleOccurrence = 1

    /// Makes an entry.
    ///
    /// - Parameters:
    ///   - path: The path of the file from the package root.
    ///   - pattern: The name of the entry-point pattern.
    ///   - count: How many times the pattern occurs in the file. Defaults to
    ///     one.
    ///   - kind: Why the entry point stays.
    ///   - reason: Why the entry point stays, in words.
    init(path: String, pattern: String, count: Int = singleOccurrence, kind: Kind, reason: String) {
      self.path = path
      self.pattern = pattern
      self.count = count
      self.kind = kind
      self.reason = reason
    }
  }

  /// The entry-point patterns, by name. Each one is a regular expression for
  /// one line of code.
  static let patterns: [(name: String, regex: String)] = [
    ("onKeyPress", #"\.onKeyPress\("#),
    ("keyboardShortcut", #"\.keyboardShortcut\("#),
    // A raw SwiftUI `Button` with an action: not a name that ends in
    // `Button`, such as `PressButton(`, not a member of another type, such as
    // `MessageActionsLook.Button(`, and not an empty action, `Button {}`.
    ("Button", #"(^|[^A-Za-z0-9_.]|SwiftUI\.)Button(\(| ?\{(?!\s*\}))"#),
    ("onTapGesture", #"\.onTapGesture"#),
    // A tooltip: `help(` as a whole name, and not the method
    // `help(of:)` of a status line rendering.
    ("help", #"(?<![A-Za-z0-9_])help\((?!of\b)"#),
  ]

  /// The reason of each tooltip of card ^zs51pw4, which removes the tooltips
  /// of the kit.
  static let tooltipReason = "a tooltip that card ^zs51pw4 removes (no help text in the UI)"

  /// Each entry point of the sources, with its kind and its reason.
  static let allowList: [Entry] = [
    // The clicks of the pointer.
    Entry(
      path: "Sources/AgentViewKit/Lists/AgentRowList.swift", pattern: "onTapGesture", count: 2, kind: .pointer,
      reason:
        "a click or a double click opens or selects a row, which holds buttons of its own; the keys open "
        + "it through `agentRowList.open` and select it through the `nav.*` commands"),
    Entry(
      path: "Sources/AgentViewKit/Items/ReasoningView.swift", pattern: "onTapGesture", kind: .pointer,
      reason:
        "a click on the header opens or closes the block, as its chevron button does through "
        + "`agent.toggleReasoning`; the header holds that button"),
    Entry(
      path: "Sources/AgentViewKit/StatusLine/StatusBarItems.swift", pattern: "onTapGesture", kind: .pointer,
      reason: "a click on the context item runs the command `agent.showContextUse` of the thread"),
    // The actions that VoiceOver lists.
    Entry(
      path: "Sources/AgentViewKit/Attachments/AttachmentView.swift", pattern: "Button",
      kind: .accessibilityAction, reason: "VoiceOver lists each selection change of an attachment as an action"),
    // The tooltips that a card removes.
    Entry(
      path: "Sources/AgentViewKit/Attachments/AttachmentView.swift", pattern: "help", kind: .tooltip,
      reason: "the tooltip Show in the inspector, which cards ^3hyqmmg and ^zs51pw4 remove"),
    Entry(path: "Sources/AgentViewKit/Config/ConfigCategoryChoice.swift", pattern: "help", kind: .tooltip, reason: tooltipReason),
    Entry(path: "Sources/AgentViewKit/Config/ConfigOptionsView.swift", pattern: "help", kind: .tooltip, reason: tooltipReason),
    Entry(
      path: "Sources/AgentViewKit/Content/OutputChrome.swift", pattern: "help", count: 2, kind: .tooltip,
      reason: tooltipReason),
    Entry(
      path: "Sources/AgentViewKit/Elicitation/ElicitationFieldViews.swift", pattern: "help", kind: .tooltip,
      reason: tooltipReason),
    Entry(path: "Sources/AgentViewKit/Input/AttachmentChips.swift", pattern: "help", kind: .tooltip, reason: tooltipReason),
    Entry(path: "Sources/AgentViewKit/Items/ErrorView.swift", pattern: "help", kind: .tooltip, reason: tooltipReason),
    Entry(path: "Sources/AgentViewKit/Items/MessageActions.swift", pattern: "help", kind: .tooltip, reason: tooltipReason),
    Entry(path: "Sources/AgentViewKit/Items/RowHeader.swift", pattern: "help", kind: .tooltip, reason: tooltipReason),
    Entry(path: "Sources/AgentViewKit/Items/SessionMessageView.swift", pattern: "help", kind: .tooltip, reason: tooltipReason),
    Entry(path: "Sources/AgentViewKit/Items/StatusCaption.swift", pattern: "help", kind: .tooltip, reason: tooltipReason),
    Entry(
      path: "Sources/AgentViewKit/Status/StateBanner.swift", pattern: "help", count: 2, kind: .tooltip,
      reason: tooltipReason),
    Entry(path: "Sources/AgentViewKit/Status/TaskListView.swift", pattern: "help", kind: .tooltip, reason: tooltipReason),
    Entry(path: "Sources/AgentViewKit/Status/UsageRingView.swift", pattern: "help", kind: .tooltip, reason: tooltipReason),
    Entry(path: "Sources/AgentViewKit/StatusLine/StatusBarItems.swift", pattern: "help", kind: .tooltip, reason: tooltipReason),
    Entry(path: "Sources/AgentViewKit/StatusLine/StatusLineView.swift", pattern: "help", kind: .tooltip, reason: tooltipReason),
    Entry(
      path: "Sources/AgentViewKit/Terminal/TerminalView.swift", pattern: "help", count: 2, kind: .tooltip,
      reason: tooltipReason),
    Entry(path: "Sources/AgentViewKitStyle/Status/StatusBar.swift", pattern: "help", kind: .tooltip, reason: tooltipReason),
  ]

  /// The folders of the package root whose Swift files the audit reads: the
  /// sources, and the demo application, which teaches a host how to use the
  /// kit.
  static let auditedFolders = ["Sources", "Examples"]

  /// The folder of the package, above `Tests/AgentViewKitTests/Commands/`.
  static let packageRoot = URL(filePath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

  /// The Swift files under `Sources/` and `Examples/`, from the package root.
  ///
  /// - Returns: Each `.swift` file.
  /// - Throws: An error when a file cannot be read.
  static func sourceFiles() throws -> [SourceFile] {
    try auditedFolders.flatMap { folder in
      try swiftFiles(under: packageRoot.appending(path: folder))
    }
  }

  /// The Swift files under `folder`, with their paths from the package root.
  ///
  /// - Parameter folder: The folder to walk.
  /// - Returns: Each `.swift` file under `folder`.
  /// - Throws: An error when a file cannot be read.
  private static func swiftFiles(under folder: URL) throws -> [SourceFile] {
    guard let walk = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil) else { return [] }
    let rootPrefix = packageRoot.path(percentEncoded: false)
    return try walk.compactMap { $0 as? URL }
      .filter { $0.pathExtension == "swift" }
      .map { url in
        SourceFile(
          path: String(url.path(percentEncoded: false).dropFirst(rootPrefix.count)),
          text: try String(contentsOf: url, encoding: .utf8))
      }
  }

  /// An empty block whose braces stand on two lines, such as the action of
  /// `Button {` and `}` in the layout of `swift format`.
  static let emptyBlockOnTwoLines = #"\{[ \t]*\n[ \t]*\}"#

  /// The lines of code of `file`, each trimmed of white space: each line
  /// whose text does not start with `//`, which is a comment. An empty block
  /// on two lines reads as `{}`.
  ///
  /// - Parameter file: The source file.
  /// - Returns: The lines of code.
  static func codeLines(of file: SourceFile) -> [String] {
    file.text.replacingOccurrences(of: emptyBlockOnTwoLines, with: "{}", options: .regularExpression)
      .split(separator: "\n", omittingEmptySubsequences: false)
      .map { $0.trimmingCharacters(in: .whitespaces) }
      .filter { !$0.hasPrefix("//") }
  }

  /// The entry points of `file`: how many lines of code each pattern occurs
  /// in.
  ///
  /// - Parameter file: The source file.
  /// - Returns: The count of each pattern that occurs, by pattern name.
  static func entryPoints(in file: SourceFile) -> [String: Int] {
    let names = codeLines(of: file).flatMap { line in
      patterns.filter { line.range(of: $0.regex, options: .regularExpression) != nil }.map(\.name)
    }
    return Dictionary(names.map { ($0, Entry.singleOccurrence) }, uniquingKeysWith: +)
  }

  /// Compares the entry points of `files` with ``allowList``.
  ///
  /// - Parameter files: The source files.
  /// - Returns: One line for each file and pattern whose count is not the
  ///   listed count, sorted. Empty when each entry point is listed and each
  ///   entry is found.
  static func audit(_ files: [SourceFile]) -> [String] {
    let found = Dictionary(
      files.flatMap { file in entryPoints(in: file).map { ("\(file.path): \($0.key)", $0.value) } },
      uniquingKeysWith: +)
    let listed = Dictionary(allowList.map { ("\($0.path): \($0.pattern)", $0.count) }, uniquingKeysWith: +)
    return Set(found.keys).union(listed.keys).sorted().compactMap { key in
      let foundCount = found[key] ?? 0
      let listedCount = listed[key] ?? 0
      guard foundCount != listedCount else { return nil }
      return "\(key), \(foundCount) found, \(listedCount) listed"
    }
  }
}
