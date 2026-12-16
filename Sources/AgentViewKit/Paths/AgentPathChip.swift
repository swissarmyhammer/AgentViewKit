import EditorSwiftUI
import EditorStyle
import Foundation
import SwiftUI

/// The one chip of a path that a person sees in the kit.
///
/// Every place that shows a file or a folder shows this chip, around
/// EditorKit's `PathChip`, and no place draws a path as text. The rule:
///
/// - A path never shows as free text beside the chip or in place of it, never
///   wraps, and is never cut with an ellipsis.
/// - With less room the chip drops the folder, then the counts, then the
///   name, and keeps the symbol alone, in a circle. The chip never has two
///   lines.
/// - At each size the whole path is the tooltip (`.help`) and the
///   accessibility value of the chip, and the name is its accessibility label.
/// - A chip in a row of chips (`EditorChipRows`) may move whole to the next
///   line. The rule is about the text of one path, not the flow of several
///   chips.
/// - Each chip is the scope of its file: a drag source of the file, and the
///   context menu and the commands of ``AgentAttachmentVerb`` (Open, Reveal
///   in Finder, Copy, Quick Look), the same in each place.
///
/// What a press does is the same in each place too: it changes the files of
/// the inspector of the environment as a press on an ``AttachmentView`` does (a
/// click selects, a Command-click adds or takes out, a Shift-click extends).
/// A place whose primary action is another one, such as the file chips of a
/// diff that choose the file the renderer shows, gives that action with
/// `action`; its chip keeps the scope, the drag and the context menu.
///
/// The symbol is the kind of the path (``kind``): a folder, a document, or the
/// kind of a change for the file of a diff.
public struct AgentPathChip: View {
  /// The path of the file or the folder, whole and absolute.
  let path: String

  /// The kind of the path, which gives the symbol of the chip.
  let kind: EditorSymbol.FileKind

  /// The line in the file, or `nil`.
  let line: Int?

  /// The line counts of a changed file, or `nil`.
  let counts: PathChip.LineCounts?

  /// What a press does instead of selecting the file in the inspector, or
  /// `nil` for the selection.
  let action: (@MainActor () -> Void)?

  /// Where the file came from when the change renamed or copied it, or `nil`.
  let origin: Origin?

  /// The accessibility identifier of the chip, or `nil`. It is set on the
  /// chip itself, inside its scope, so a test and a host find the chip.
  let identifier: String?

  @Environment(\.attachmentSelect) private var selectForInspector

  /// Where a renamed or copied file came from.
  ///
  /// The chip tells the old path in its tooltip and in its accessibility
  /// label ("Lexer.swift, renamed from Scanner.swift"), because the chip
  /// shows only the path after the change.
  public enum Origin: Hashable, Sendable {
    /// The file was renamed or moved from the path.
    case renamed(from: String)

    /// The file was copied from the path.
    case copied(from: String)

    /// The old path.
    var path: String {
      switch self {
      case .renamed(let path), .copied(let path): path
      }
    }

    /// The words that tell the origin, with the name of the old file.
    var phrase: String {
      let name = (path as NSString).lastPathComponent
      return switch self {
      case .renamed: String(localized: "renamed from \(name)", bundle: .module)
      case .copied: String(localized: "copied from \(name)", bundle: .module)
      }
    }

    /// The words of the tooltip: the origin with the whole old path.
    var helpPhrase: String {
      switch self {
      case .renamed: String(localized: "Renamed from \(path)", bundle: .module)
      case .copied: String(localized: "Copied from \(path)", bundle: .module)
      }
    }
  }

  /// Makes the chip of a path.
  ///
  /// - Parameters:
  ///   - path: The absolute path of the file or the folder.
  ///   - isFolder: Whether the path is a folder, or `nil` to find out: a
  ///     trailing separator, or a folder on disk, is a folder.
  ///   - kind: The kind of a change, for the file of a diff. Without it the
  ///     kind is a folder or a document.
  ///   - line: The line in the file, or `nil`.
  ///   - counts: The added and removed lines of a changed file, or `nil`.
  ///   - origin: Where a renamed or copied file came from, or `nil`.
  ///   - identifier: The accessibility identifier of the chip, or `nil`.
  ///   - action: What a press does in place of selecting the file in the
  ///     inspector, or `nil`.
  public init(
    path: String, isFolder: Bool? = nil, kind: EditorSymbol.FileKind? = nil, line: Int? = nil,
    counts: PathChip.LineCounts? = nil, origin: Origin? = nil, identifier: String? = nil,
    action: (@MainActor () -> Void)? = nil
  ) {
    self.origin = origin
    self.identifier = identifier
    self.path = path
    self.kind = kind ?? Self.kind(ofPath: path, isFolder: isFolder)
    self.line = line
    self.counts = counts
    self.action = action
  }

  /// Makes the chip of a file URL.
  ///
  /// - Parameters:
  ///   - url: The file URL. A URL with a directory path is a folder.
  ///   - isFolder: Whether the URL is a folder, or `nil` to find out.
  ///   - kind: The kind of a change, for the file of a diff.
  ///   - line: The line in the file, or `nil`.
  ///   - counts: The added and removed lines of a changed file, or `nil`.
  ///   - origin: Where a renamed or copied file came from, or `nil`.
  ///   - identifier: The accessibility identifier of the chip, or `nil`.
  ///   - action: What a press does in place of selecting the file in the
  ///     inspector, or `nil`.
  public init(
    _ url: URL, isFolder: Bool? = nil, kind: EditorSymbol.FileKind? = nil, line: Int? = nil,
    counts: PathChip.LineCounts? = nil, origin: Origin? = nil, identifier: String? = nil,
    action: (@MainActor () -> Void)? = nil
  ) {
    self.init(
      path: url.path(percentEncoded: false), isFolder: isFolder ?? (url.hasDirectoryPath ? true : nil),
      kind: kind, line: line, counts: counts, origin: origin, identifier: identifier, action: action)
  }

  /// The kind of a path with no change.
  ///
  /// - Parameters:
  ///   - path: The path.
  ///   - isFolder: What the host knows, or `nil`.
  /// - Returns: A folder when the host says so, when the path ends with a
  ///   separator, or when a folder is on disk at the path; else a document.
  static func kind(ofPath path: String, isFolder: Bool?) -> EditorSymbol.FileKind {
    if let isFolder { return isFolder ? .folder : .document }
    if path.hasSuffix("/") { return .folder }
    var isDirectory: ObjCBool = false
    let exists = FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory)
    return exists && isDirectory.boolValue ? .folder : .document
  }

  /// The file that the commands of the chip act on, or `nil` for a path
  /// that is not absolute, such as the relative path of a patch: no file
  /// is at such a path, so the chip has no scope and no drag.
  var file: Attachment? {
    guard path.hasPrefix("/") else { return nil }
    return Attachment(url: URL(filePath: path, directoryHint: kind == .folder ? .isDirectory : .notDirectory))
  }

  public var body: some View {
    scoped
  }

  /// The chip with the label and the tooltip of its origin, on the element of
  /// the chip itself, so the element that carries the identifier has them.
  private func described(_ chip: PathChip) -> some View {
    chip.modifier(OriginDescription(label: originLabel, help: originHelp))
  }

  /// The label of the chip when it has an origin: the label of the chip, the
  /// name with the counts, and the words of the origin.
  private var originLabel: String? {
    guard let origin else { return nil }
    let name = PathChip.Parts(path: path, line: line).name
    let shown = kind == .binary ? nil : counts
    let base = shown.map { EditorSwiftUIStrings.pathChipLabel(name: name, added: $0.added, removed: $0.removed) } ?? name
    return "\(base), \(origin.phrase)"
  }

  /// The tooltip of the chip when it has an origin: the whole path, and the
  /// whole old path.
  private var originHelp: String? {
    origin.map { "\(path)\n\($0.helpPhrase)" }
  }

  /// The chip with the scope of its file.
  @ViewBuilder
  private var scoped: some View {
    if let file {
      let select = { (change: AttachmentSelectionChange) in selectForInspector(file, change: change) }
      chip(selecting: file, select: select)
        .attachmentDragSource(file)
        .agentAttachmentScope(file, focusLook: .contentSurface, select: action == nil ? select : nil)
    } else {
      described(PathChip(path, kind: kind, line: line, counts: counts, action: action))
        .withoutSystemFocusEffect()
        .identified(identifier)
    }
  }

  /// The chip with its press: the action of the host, or the selection of
  /// the file in the inspector.
  @ViewBuilder
  private func chip(selecting file: Attachment, select: @escaping (AttachmentSelectionChange) -> Void) -> some View {
    if let action {
      described(PathChip(path, kind: kind, line: line, counts: counts, action: action))
        .withoutSystemFocusEffect()
        .identified(identifier)
    } else {
      described(PathChip(path, kind: kind, line: line, counts: counts))
        .identified(identifier)
        .modifier(InspectorSelectable(file: file, corners: .step(.medium), action: select))
    }
  }
}

/// The label and the tooltip of a chip that has an origin, or no change for
/// a chip with none.
private struct OriginDescription: ViewModifier {
  /// The accessibility label, or `nil`.
  let label: String?

  /// The tooltip, or `nil`.
  let help: String?

  @ViewBuilder
  func body(content: Content) -> some View {
    if let label, let help {
      content.help(help).accessibilityLabel(label)
    } else {
      content
    }
  }
}

private extension View {
  /// This view with an accessibility identifier, or this view for `nil`.
  @ViewBuilder
  func identified(_ identifier: String?) -> some View {
    if let identifier { accessibilityIdentifier(identifier) } else { self }
  }
}

#Preview("Path chips") {
  VStack(alignment: .leading) {
    AgentPathChip(path: "/src/AgentViewKit/Paths/AgentPathChip.swift", line: 42)
    AgentPathChip(path: "/src/AgentViewKit/", isFolder: true)
  }
  .padding()
}
