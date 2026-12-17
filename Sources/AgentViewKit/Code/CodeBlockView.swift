import EditorStyle
import EditorSwiftUI
import EditorText
import EditorTheme
import SwiftUI

/// A read-only code block on EditorKit (plan.md §4.1, §9).
///
/// The view shows a header with a code symbol, the filename or the language
/// and a Copy button (``CodeBlockHeader``), in the chrome of the header of a
/// ``TerminalView``. Below the header, an EditorKit editor shows the code with line
/// numbers. The editor takes the height of the code and wraps a long line to
/// its width, with no scroll of its own, so its host scrolls the block
/// (`EditorView.sizedToContent()`). When EditorKit has a
/// tree-sitter grammar for the language, the editor colors the code with it.
/// If not, and ``GrammarBundle`` ships a TextMate grammar for the language,
/// the editor colors the code with that grammar.
///
/// The editor, the frame and the header read the EditorKit theme of the
/// environment. The view sets no theme of its own.
///
/// The Copy button writes the code to the pasteboard of the environment.
/// See `EnvironmentValues.pasteboard`.
public struct CodeBlockView: View {
  /// The accessibility identifier of the code block.
  public static let identifier = "code-block"

  /// The accessibility identifier of the Copy button.
  public static let copyIdentifier = "code-block-copy"

  /// The title of the Copy Code button.
  static var copyTitle: String { String(localized: "Copy Code", bundle: .module) }

  /// The accessibility identifier of the title of the header: the filename,
  /// the language, or ``plainTextName``.
  public static let titleIdentifier = "code-block-title"

  /// The name of the language in the header when the block has no language.
  public nonisolated static let plainTextName = "plain text"

  /// The code to show.
  let code: String
  /// The language, with no whitespace at the start or the end, or `nil`.
  let language: String?
  /// The filename to show in the header, or `nil`.
  let filename: String?
  /// The file that the block shows, or `nil` for code that is no file. The
  /// header shows the path chip of the file in place of its name (^21ja05j).
  let file: URL?
  /// The model that the host gives, or `nil` when the view keeps its own.
  let suppliedModel: EditorModel?

  /// The model that the view keeps when the host gives no model.
  @State private var ownModel = OwnModelSlot()

  @Environment(\.pasteboard) private var pasteboard

  /// Makes a code block that keeps its own model.
  ///
  /// - Parameters:
  ///   - code: The code to show.
  ///   - language: The language of the code, such as `swift`, or `nil`.
  ///   - filename: The filename to show in the header, or `nil`.
  ///   - file: The file URL of the code, or `nil` when the code is no file on
  ///     disk. The header shows the path chip of a file.
  public init(code: String, language: String?, filename: String? = nil, file: URL? = nil) {
    self.init(code: code, language: language, filename: filename, file: file, model: nil)
  }

  /// Makes a code block that shows `model`.
  ///
  /// The view makes `model` read-only, and changes its text to `code` with
  /// `EditorModel.syncStreaming(to:)` when `code` changes. A
  /// host gives a model from a ``CodeBlockModelCache``, so that a settled
  /// block keeps its layout.
  ///
  /// - Parameters:
  ///   - code: The code to show.
  ///   - language: The language of the code, such as `swift`, or `nil`.
  ///   - filename: The filename to show in the header, or `nil`.
  ///   - file: The file URL of the code, or `nil`.
  ///   - model: The model to show, or `nil` to keep an own model.
  public init(code: String, language: String?, filename: String? = nil, file: URL? = nil, model: EditorModel?) {
    self.code = code
    self.language = Self.normalized(language)
    self.filename = Self.normalized(filename)
    self.file = file?.isFileURL == true ? file : nil
    self.suppliedModel = model
  }

  public var body: some View {
    let model = suppliedModel ?? ownModel.model(text: code, make: Self.makeModel)
    ContentTileStack {
      header
    } body: {
      // In the static form of a thread row, the code shows the picture
      // that the height cache drew of it, or else SwiftUI `Text` with no
      // syntax colors (card ^9ync5h3).
      StaticEditorSlot(picturePart: TranscriptTextPart(text: code, style: .code(language: language)), model: model) {
        editor(model: model)
      } still: {
        StaticCodeText(code, showsLineNumbers: true)
      }
    }
    .rowCardSection()
    .accessibilityElement(children: .contain)
    .accessibilityLabel(accessibilityLabel)
    .accessibilityIdentifier(Self.identifier)
    .rowCardSectionOutset()
    .onChange(of: code, initial: true) {
      model.syncReadOnly(to: code)
    }
  }

  /// The start of the ``BodyEvaluationCounter`` key of each model that
  /// ``makeModel(_:)`` makes.
  static let modelCounterKeyPrefix = "code-block-model-"

  /// The ``BodyEvaluationCounter`` key of the models that ``makeModel(_:)``
  /// makes for `code`.
  ///
  /// A test counts the models of one code text. The key holds the whole
  /// code, so a test that uses codes of its own does not see the models of
  /// other tests.
  ///
  /// - Parameter code: The code of the model.
  /// - Returns: `code-block-model-<code>`.
  static func modelCounterKey(for code: String) -> String {
    EditorModel.readOnlyCounterKey(for: code, keyPrefix: modelCounterKeyPrefix)
  }

  /// Makes the read-only model of a code block: the model that the view
  /// keeps when the host gives no model, and the model of a code block in a
  /// ``CodeBlockModelCache``.
  ///
  /// In a debug build, each call adds one count to the key
  /// ``modelCounterKey(for:)`` of `code`.
  ///
  /// - Parameter code: The code.
  /// - Returns: The read-only model.
  static func makeModel(_ code: String) -> EditorModel {
    EditorModel.makeCountedReadOnly(code, keyPrefix: modelCounterKeyPrefix)
  }

  /// The label that VoiceOver reads for the block.
  var accessibilityLabel: String {
    guard let language else {
      return String(
        localized: "plain text code block", bundle: .module,
        comment: "The VoiceOver label of a code block that names no language.")
    }
    return String(
      localized: "\(language) code block", bundle: .module,
      comment: "The VoiceOver label of a code block: the name of its language, such as swift.")
  }

  /// The header with the symbol, the title and the Copy button
  /// (``CodeBlockHeader``).
  private var header: some View {
    CodeBlockHeader(
      title: Self.title(language: language, filename: filename),
      iconName: Self.iconName(language: language, filename: filename),
      file: file
    ) {
      pasteboard.copyText(code)
    }
  }

  /// The read-only editor that shows `model`.
  ///
  /// - Parameter model: The model to show.
  /// - Returns: The editor.
  @ViewBuilder
  private func editor(model: EditorModel) -> some View {
    // A right click on the code gives the menu of the row, not the text
    // menu of AppKit (D108, D193 (f)).
    let view = EditorView(model: model)
      .editorTextMenu(.ancestor)
      .sizedToContent()
      .editorGutter(LineNumbers())
    switch Self.grammar(of: language) {
    case .treeSitter(let id): view.editorSyntax(id)
    case .textMate(let grammar): view.editorSyntax(textMate: grammar)
    case .plainText: view
    }
  }

  /// The grammar that colors the code of a language: the EditorKit
  /// tree-sitter grammar of the language, else the TextMate grammar that
  /// ``GrammarBundle`` ships for it, else no grammar.
  ///
  /// A tree-sitter grammar gives better colors, so it is the first choice.
  /// The editor of the block and the height measure of the block
  /// (``EditorLayoutTranscriptTextMeasure``) use this one choice, so the
  /// measure breaks the lines with the font runs of the grammar of the
  /// editor.
  ///
  /// - Parameter language: The language of the code, with no whitespace at
  ///   the start or the end, or `nil`.
  /// - Returns: The grammar.
  nonisolated static func grammar(of language: String?) -> EditorLayoutMeasure.CodeGrammar {
    guard let language else { return .plainText }
    let id = LanguageID(language)
    if GrammarRegistry.grammar(for: id) != nil {
      return .treeSitter(id)
    }
    guard let textMateID = GrammarBundle.languageID(forFenceTag: language),
      let textMate = GrammarBundle.registry.grammar(for: textMateID)
    else { return .plainText }
    return .textMate(textMate)
  }

  /// The title of the header of a block: the file name, else the
  /// language, else ``plainTextName``, each with no whitespace at the start
  /// or the end.
  ///
  /// - Parameters:
  ///   - language: The language of the code, or `nil`.
  ///   - filename: The file name of the code, or `nil`.
  /// - Returns: The title.
  nonisolated static func title(language: String?, filename: String?) -> String {
    normalized(filename) ?? normalized(language) ?? plainTextName
  }

  /// The fence names that name a language with another word than its icon
  /// name, and the icon name of each. An extension of a language
  /// (``StatusLineLanguages/builtin``) is a fence name too, so this table
  /// holds the other names that messages write.
  nonisolated static let iconNameAliases: [String: String] = [
    "bash": "shell",
    "zsh": "shell",
    "console": "shell",
    "shell-session": "shell",
    "objective-c": "objc",
    "c++": "cpp",
    "golang": "go",
  ]

  /// The icon name of each file extension of the builtin languages
  /// (``StatusLineLanguages/builtin``). When two languages have one
  /// extension, the first language in the list has it.
  nonisolated static let iconNamesByExtension: [String: String] = Dictionary(
    StatusLineLanguages.builtin.flatMap { language in
      iconName(of: language).map { name in language.detectExtensions.map { ($0, name) } } ?? []
    },
    uniquingKeysWith: { first, _ in first })

  /// The icon names of the builtin languages.
  nonisolated static let languageIconNames = Set(StatusLineLanguages.builtin.compactMap(iconName(of:)))

  /// The name of the bundled icon of a builtin language.
  ///
  /// - Parameter language: The language.
  /// - Returns: The icon name, or `nil` when the symbol of the language is
  ///   no icon.
  nonisolated private static func iconName(of language: LanguagesModule.Language) -> String? {
    guard case .icon(let name) = language.symbol else { return nil }
    return name
  }

  /// The name of the bundled icon (``StatusLineIcons``) of the language of
  /// a block, for the header of the block.
  ///
  /// The extension of the file name comes first. Then comes the fence
  /// language, in small letters: an icon name such as `swift`, a fence
  /// name of ``iconNameAliases`` such as `bash`, or an extension of a
  /// language such as `py`.
  ///
  /// - Parameters:
  ///   - language: The language of the code, or `nil`.
  ///   - filename: The file name of the code, or `nil`.
  /// - Returns: The icon name, or `nil` when no bundled icon shows the
  ///   language. The header then shows ``AgentSymbol/codeBlock``.
  nonisolated static func iconName(language: String?, filename: String?) -> String? {
    if let fileExtension = normalized(filename).map({ ($0 as NSString).pathExtension.lowercased() }),
      let name = iconNamesByExtension[fileExtension]
    {
      return name
    }
    guard let fence = normalized(language)?.lowercased() else { return nil }
    if languageIconNames.contains(fence) { return fence }
    return iconNameAliases[fence] ?? iconNamesByExtension[fence]
  }

  /// `text` with no whitespace at the start or the end, or `nil` when no
  /// other character remains.
  ///
  /// - Parameter text: The text to normalize.
  /// - Returns: The trimmed text, or `nil`.
  nonisolated static func normalized(_ text: String?) -> String? {
    guard let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines),
      !trimmed.isEmpty
    else { return nil }
    return trimmed
  }
}

/// The header of a code block: a ``RowHeader`` with the symbol, the title
/// and the Copy button (the user, 2026-12-06).
///
/// The symbol is the bundled icon of the language of the block
/// (``StatusLineIcons``, ``CodeBlockView/iconName(language:filename:)``).
/// When no icon shows the language, the symbol is ``AgentSymbol/codeBlock``.
/// The symbol is hidden from VoiceOver. The symbol and the title have the
/// secondary color of a label. The Copy button is the tool button of the
/// rows (``RowToolButton``) in the action column, the column before the
/// status column. The status column of a code block is empty.
///
/// ``CodeBlockView`` shows it, and the flat form of a static row draws a
/// picture of it (``TranscriptChromeLine/codeBlockHeader(title:iconName:)``,
/// card ^9ync5h3).
struct CodeBlockHeader: View {
  /// The title: the file name, the language, or the plain text name.
  let title: String

  /// The name of the bundled icon of the language, or `nil` for the code
  /// symbol.
  let iconName: String?

  /// The file that the block shows, or `nil`. The title is the path chip of
  /// the file.
  var file: URL? = nil

  /// The action of the Copy button.
  let copy: @MainActor () -> Void

  @Environment(\.themeSecondary) private var themeSecondary

  var body: some View {
    RowHeader {
      symbol.foregroundStyle(themeSecondary)
    } title: {
      if let file {
        AgentPathChip(
          path: file.path(percentEncoded: false), isFolder: false, identifier: CodeBlockView.titleIdentifier)
      } else {
        RowTitle(title, look: .secondary)
          .accessibilityIdentifier(CodeBlockView.titleIdentifier)
      }
    } action: {
      RowToolButton(CodeBlockView.copyTitle, systemImage: AgentSymbol.copy, action: copy)
        .accessibilityIdentifier(CodeBlockView.copyIdentifier)
    }
  }

  /// The symbol of a header: the icon of the language, or the code symbol.
  enum Symbol: Equatable {
    /// The bundled icon of a language, by name.
    case icon(String)

    /// The code symbol (``AgentSymbol/codeBlock``).
    case codeSymbol
  }

  /// The symbol that a header shows for an icon name: the bundled icon when
  /// the kit has it, else the code symbol.
  ///
  /// - Parameter iconName: The name of the icon of the language, or `nil`.
  /// - Returns: The symbol.
  static func symbol(iconName: String?) -> Symbol {
    guard let iconName, StatusLineIcons.image(named: iconName) != nil else { return .codeSymbol }
    return .icon(iconName)
  }

  /// The icon of the language, else the code symbol.
  ///
  /// The icon is a template image, so it takes the color of the title. The
  /// hidden symbol gives the icon the size of a symbol in the font of the
  /// header, and the icon fits in it, as in ``AgentRowSourceIcon``.
  @ViewBuilder private var symbol: some View {
    if case .icon(let name) = Self.symbol(iconName: iconName), let icon = StatusLineIcons.image(named: name) {
      Image(systemName: AgentSymbol.sizeTemplate)
        .hidden()
        .overlay {
          Image(nsImage: icon)
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
        }
    } else {
      Image(systemName: AgentSymbol.codeBlock)
    }
  }
}

#Preview("Code block") {
  CodeBlockView(
    code: PreviewFixtures.codeSample, language: PreviewFixtures.codeSampleLanguage,
    filename: PreviewFixtures.codeSampleFilename)
}
