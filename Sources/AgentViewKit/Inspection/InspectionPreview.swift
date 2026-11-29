import EditorDiff
import EditorSwiftUI
import EditorText
import FoundationModelsACP
import FoundationModelsACPClient

/// The values that the preview rows of the inspectors of the transcript
/// entries show: EditorKit's `PreviewValue`, which a `Field` shows as a
/// read-only `PreviewField` under its label.
enum InspectionPreview {
  /// The empty preview: the value of a preview row while it shows for no
  /// entry. The row is hidden then, so no row shows it.
  static let none = PreviewValue.text("")

  /// A JSON value as code, pretty printed with sorted keys, with the JSON
  /// grammar.
  ///
  /// - Parameter value: The JSON value, or `nil`.
  /// - Returns: The code preview, or ``none`` for `nil`.
  static func json(_ value: JSONValue?) -> PreviewValue {
    guard let value else { return none }
    return .code(value.prettyPrinted, language: .json)
  }

  /// The data of an error as JSON code (``json(_:)``).
  ///
  /// - Parameter error: The error entry.
  /// - Returns: The code preview, or `nil` when the error has no data.
  static func data(of error: ErrorEntry) -> PreviewValue? {
    error.data.map { json($0) }
  }

  /// The text of a message as rendered Markdown, as the thread shows it
  /// (``InspectionText/text(of:)``).
  ///
  /// - Parameter content: The content blocks of the message.
  /// - Returns: The Markdown preview.
  static func markdown(of content: [FoundationModelsACP.ContentBlock]) -> PreviewValue {
    .markdown(InspectionText.text(of: content))
  }

  /// The changes of a tool call: one diff of the files of each `git_patch`
  /// of its content that EditorKit can read, in order.
  ///
  /// A structured diff with no patch text has no lines, so it adds no file.
  ///
  /// - Parameter call: The tool call.
  /// - Returns: The diff preview, or `nil` when the call has no patch that
  ///   EditorKit can read.
  static func changes(of call: ToolCallEntry) -> PreviewValue? {
    let files = call.parts.flatMap { part -> [FileDiff] in
      guard case .diff(let diff) = part, let patch = DiffSummary.gitPatchText(of: diff),
        case .success(let parsed) = DiffView.diff(of: patch, file: nil)
      else { return [] }
      return parsed.files
    }
    return files.isEmpty ? nil : .diff(UnifiedDiff(files: files))
  }

  /// The text of the content blocks of a tool call, as the thread shows it:
  /// the output of a command as plain text (`CommandOutputView`), and each
  /// other text as rendered Markdown (`TextBlockView`).
  ///
  /// - Parameter call: The tool call.
  /// - Returns: The text or Markdown preview, or `nil` when the call has no
  ///   text for the user.
  static func content(of call: ToolCallEntry) -> PreviewValue? {
    let blocks = call.parts.compactMap { part -> FoundationModelsACP.ContentBlock? in
      if case .block(let block) = part { block } else { nil }
    }
    let text = InspectionText.text(of: blocks)
    guard !text.isEmpty else { return nil }
    return call.shownKind == .execute ? .text(text) : .markdown(text)
  }
}
