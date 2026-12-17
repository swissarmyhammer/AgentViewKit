import SwiftUI
import Testing

@testable import AgentViewKit

/// Tests for the language icon of the header of a code block (card
/// ^2n1xvee): the bundled icon of the language of the block (Simple Icons,
/// ``StatusLineIcons``) in place of the code symbol
/// (``AgentSymbol/codeBlock``). A block with no language, or with a
/// language that has no icon, keeps the code symbol.
///
/// The tests read values: the names of the icons and the symbol that the
/// header resolves. No test shows a window or takes the focus.
@MainActor struct CodeBlockLanguageIconTests {
  /// A fence language and the name of the icon that it gives.
  struct FenceCase: Sendable, CustomTestStringConvertible {
    /// The language of the fence, as the message writes it.
    let language: String
    /// The name of the bundled icon.
    let iconName: String

    var testDescription: String { "\(language) → \(iconName)" }
  }

  /// The fence languages of the tests: icon names, extensions, the fence
  /// names that are no extension, and a name in capital letters.
  nonisolated static let fenceCases: [FenceCase] = [
    FenceCase(language: "swift", iconName: "swift"),
    FenceCase(language: "Swift", iconName: "swift"),
    FenceCase(language: "bash", iconName: "shell"),
    FenceCase(language: "zsh", iconName: "shell"),
    FenceCase(language: "sh", iconName: "shell"),
    FenceCase(language: "console", iconName: "shell"),
    FenceCase(language: "shell-session", iconName: "shell"),
    FenceCase(language: "py", iconName: "python"),
    FenceCase(language: "ts", iconName: "typescript"),
    FenceCase(language: "rs", iconName: "rust"),
    FenceCase(language: "objective-c", iconName: "objc"),
    FenceCase(language: "c++", iconName: "cpp"),
    FenceCase(language: "golang", iconName: "go"),
  ]

  /// The fence languages that give no icon: no language, and plain text.
  nonisolated static let languagesWithNoIcon: [String?] = [nil, "text", CodeBlockView.plainTextName]

  /// Each fence name of the alias table and each file extension of the
  /// builtin languages.
  nonisolated static var everyKnownFenceName: [String] {
    Array(CodeBlockView.iconNameAliases.keys) + StatusLineLanguages.builtin.flatMap(\.detectExtensions)
  }

  /// A name that no bundled icon has.
  static let missingIconName = "no-such-language-icon"

  // MARK: - The name of the icon

  /// A production change that fails this test: the fence language of a
  /// block does not give the icon of its language, so the header shows
  /// the code symbol for a known language.
  @Test(arguments: fenceCases)
  func aFenceLanguageGivesTheIconOfItsLanguage(_ fence: FenceCase) {
    #expect(CodeBlockView.iconName(language: fence.language, filename: nil) == fence.iconName)
  }

  /// A production change that fails this test: the extension of the file
  /// name does not give the icon, so a block with a file name and no
  /// language shows the code symbol.
  @Test func theExtensionOfTheFileNameGivesTheIcon() {
    #expect(CodeBlockView.iconName(language: nil, filename: "main.py") == "python")
  }

  /// A production change that fails this test: the fence language comes
  /// before the extension of the file name.
  @Test func theExtensionOfTheFileNameWinsOverTheFenceLanguage() {
    #expect(CodeBlockView.iconName(language: "swift", filename: "main.py") == "python")
  }

  /// A production change that fails this test: a file name with an
  /// extension that no language knows hides the icon of the fence
  /// language.
  @Test func aFileNameWithAnUnknownExtensionGivesTheIconOfTheFenceLanguage() {
    #expect(CodeBlockView.iconName(language: "swift", filename: "notes.unknown") == "swift")
  }

  /// A production change that fails this test: a block with no language,
  /// or with plain text, gets an icon, so it does not show the code
  /// symbol.
  @Test(arguments: languagesWithNoIcon)
  func aBlockWithNoLanguageGivesNoIcon(language: String?) {
    #expect(CodeBlockView.iconName(language: language, filename: nil) == nil)
  }

  /// A production change that fails this test: a name in the alias table or
  /// in the extensions of a language names no bundled SVG, so the header
  /// asks for an icon that the kit does not have.
  @Test(arguments: everyKnownFenceName)
  func eachIconNameOfAKnownFenceNameHasABundledIcon(language: String) throws {
    let name = try #require(CodeBlockView.iconName(language: language, filename: nil), "\(language)")

    #expect(StatusLineIcons.names.contains(name), "\(language) → \(name)")
  }

  // MARK: - The header

  /// A production change that fails this test: the header of a `swift`
  /// block shows the code symbol, as a header with no icon does.
  @Test func theHeaderOfASwiftBlockDoesNotDrawTheCodeSymbol() {
    let swift = CodeBlockHeader.symbol(iconName: CodeBlockView.iconName(language: "swift", filename: nil))

    #expect(swift == .icon("swift"))
    #expect(swift != CodeBlockHeader.symbol(iconName: nil))
  }

  /// A production change that fails this test: the header shows one icon
  /// for each language, not the icon of its own language.
  @Test func theHeadersOfTwoLanguagesDrawTwoIcons() {
    #expect(CodeBlockHeader.symbol(iconName: "swift") != CodeBlockHeader.symbol(iconName: "python"))
  }

  /// A production change that fails this test: a header with an icon name
  /// that has no bundled icon shows no symbol, not the code symbol.
  @Test func aHeaderWithAMissingIconDrawsTheCodeSymbol() {
    #expect(CodeBlockHeader.symbol(iconName: Self.missingIconName) == .codeSymbol)
    #expect(CodeBlockHeader.symbol(iconName: nil) == .codeSymbol)
  }

  // MARK: - The flat row

  /// The chrome lines of a layout tree, from top to bottom.
  ///
  /// - Parameter node: The tree.
  /// - Returns: The line of each chrome node of the tree that has one.
  static func chromeLines(in node: TranscriptRowNode) -> [TranscriptChromeLine] {
    switch node {
    case .text, .space: []
    case .chrome(_, let line): line.map { [$0] } ?? []
    case .stack(let nodes, _), .line(let nodes): nodes.flatMap(chromeLines(in:))
    case .inset(let child, _), .narrowed(let child, _), .card(let child, _), .section(let child, _, _):
      chromeLines(in: child)
    }
  }

  /// A production change that fails this test: the flat chrome line of a
  /// code block carries no icon name, so the static row shows the code
  /// symbol and the live row shows the icon.
  @Test func theFlatChromeLineOfASwiftBlockCarriesTheSwiftIcon() throws {
    let entry = try TranscriptRowHeightBed.entry([TranscriptRowFixtures.agentFenced])
    let content = TranscriptRowContent(entry: entry, isExpanded: false)
    let layout = try #require(TranscriptRowChrome.layout(of: content, metrics: TranscriptRowMetrics.probe()))

    #expect(Self.chromeLines(in: layout).contains(.codeBlockHeader(title: "swift", iconName: "swift")))
  }
}
