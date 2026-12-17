import EditorCore
import EditorDecorations
import EditorStyle
import EditorSwiftUI
import Foundation
import SwiftUI

/// The face of an accepted `@file` reference in the prompt text: the path
/// chip of the file (^cxb9nax).
///
/// The editor draws the range of the reference as one token in place of its
/// text, so a long path no longer wraps with the text of the prompt. The
/// token has the icon of the file kind and the name, with the whole path as
/// its tooltip and its accessibility value, as each other place that shows a
/// path (``AgentPathChip``). The text that goes to the agent does not change:
/// the document still holds `@Sources/Parser/Lexer.swift`, and the link of
/// the range still carries the file URL.
///
/// The token is a mark and not a button: a click in the text puts the caret
/// beside it, as with each token of the editor, so the chip has no scope of
/// its own here.
struct FileReferenceTagRenderer: TagRenderer {
  /// The file root that the references are relative to, or `nil`.
  let root: URL?

  func body(for match: TagMatch, in context: EditorContext) -> some View {
    FileReferenceTagChip(path: Self.absolutePath(of: match.text, root: root))
  }

  /// The whole path of a reference.
  ///
  /// - Parameters:
  ///   - reference: The text of the token, such as `@Sources/Parser/Lexer.swift`.
  ///   - root: The file root, or `nil`.
  /// - Returns: The absolute path of the file under `root`. With no root, the
  ///   path as typed.
  static func absolutePath(of reference: String, root: URL?) -> String {
    let relative = reference.hasPrefix(FileReferenceSource.trigger)
      ? String(reference.dropFirst(FileReferenceSource.trigger.count)) : reference
    guard let root else { return relative }
    let base = root.path(percentEncoded: false)
    let separator = base.hasSuffix("/") ? "" : "/"
    return base + separator + relative
  }
}

/// The chip that a file reference shows: the path chip of the kit with no
/// press, scope or drag, because it stands among the text of the prompt.
struct FileReferenceTagChip: View {
  /// The whole path of the file or the folder. A trailing separator marks a
  /// folder.
  let path: String

  /// The accessibility identifier of the chip, or `nil`.
  var identifier: String?

  /// The row of text that the token stands in, which the editor gives.
  @Environment(\.editorLineHeight) private var rowHeight

  /// The style that gives the margin of the row around a chip.
  @Environment(\.editorStyle) private var editorStyle

  var body: some View {
    // An inline token is single-row: the chip draws its name at the largest
    // size that fits the row less its margin, as each chip of the editor does.
    let limit = (rowHeight * (1 - editorStyle.chip.inlineRowMarginRatio)).rounded(.down)
    let kind = AgentPathChip.kind(ofPath: path, isFolder: nil)
    let chip = PathChip(
      path, kind: kind, icon: FileTypeIcon.icon(path: path, isFolder: kind == .folder, kind: kind)
    )
      .environment(\.chipHeightLimit, limit)
    if let identifier {
      chip.accessibilityIdentifier(identifier)
    } else {
      chip
    }
  }
}
