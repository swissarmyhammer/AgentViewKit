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
///   commands of ``AgentAttachmentVerb`` (Open, Reveal in Finder, Copy, Quick
///   Look), the same in each place. A chip that stands alone also shows the
///   file menu of those commands. A chip inside a row, a tab or a header with
///   a context menu of its own shows no menu: the menu of the container holds
///   on the whole surface (``PathChipContextMenu``).
///
/// What a press does is the same in each place too: it changes the files of
/// the inspector of the environment as a press on an ``AttachmentView`` does (a
/// click selects, a Command-click adds or takes out, a Shift-click extends).
/// A place whose primary action is another one, such as the file chips of a
/// diff that choose the file the renderer shows, gives that action with
/// `action`; its chip keeps the scope, the drag and the context menu.
///
/// The icon is the one file type icon of the kit (``FileTypeIcon``): the icon
/// that Finder shows for the type of the path, and for the file of a diff the
/// same icon with a badge of the change. The same icon is the whole chip when
/// it has no room for a name.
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

  /// Whether the chip stands selected: the selection fill of the chip and the
  /// selected trait. A chip that chooses what another view shows, such as the
  /// file chips of a diff, sets it.
  let isSelected: Bool

  @Environment(\.attachmentSelect) private var selectForInspector
  @Environment(\.pathChipContextMenu) private var contextMenu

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
  ///   - isSelected: Whether the chip stands selected.
  ///   - action: What a press does in place of selecting the file in the
  ///     inspector, or `nil`.
  public init(
    path: String, isFolder: Bool? = nil, kind: EditorSymbol.FileKind? = nil, line: Int? = nil,
    counts: PathChip.LineCounts? = nil, origin: Origin? = nil, identifier: String? = nil,
    isSelected: Bool = false, action: (@MainActor () -> Void)? = nil
  ) {
    self.isSelected = isSelected
    self.origin = origin
    self.identifier = identifier
    self.path = Self.wholePath(path)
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
  ///   - isSelected: Whether the chip stands selected.
  ///   - action: What a press does in place of selecting the file in the
  ///     inspector, or `nil`.
  public init(
    _ url: URL, isFolder: Bool? = nil, kind: EditorSymbol.FileKind? = nil, line: Int? = nil,
    counts: PathChip.LineCounts? = nil, origin: Origin? = nil, identifier: String? = nil,
    isSelected: Bool = false, action: (@MainActor () -> Void)? = nil
  ) {
    self.init(
      path: url.path(percentEncoded: false), isFolder: isFolder ?? (url.hasDirectoryPath ? true : nil),
      kind: kind, line: line, counts: counts, origin: origin, identifier: identifier, isSelected: isSelected,
      action: action)
  }

  /// The path as every chip says it: with no trailing separator, so a folder
  /// reads the same wherever it shows. The root, `/`, stays.
  ///
  /// - Parameter path: The path, perhaps with a trailing separator, which
  ///   marks a folder.
  /// - Returns: The path without its trailing separator.
  static func wholePath(_ path: String) -> String {
    path.count > 1 && path.hasSuffix("/") ? String(path.dropLast()) : path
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
    FileTypeIcon.fileURL(path: path, isFolder: kind == .folder).map(Attachment.init(url:))
  }

  public var body: some View {
    scoped
  }

  /// The icon of the chip: the file type icon of its path, with the badge of
  /// its change for the file of a diff.
  var icon: PathChip.Icon {
    Self.icon(path: path, kind: kind)
  }

  /// The icon of a path, by the one rule of each place that shows a path.
  ///
  /// - Parameters:
  ///   - path: The path of the file or the folder.
  ///   - isFolder: What the host knows, or `nil` to find out.
  ///   - kind: The kind of the chip, or `nil` to take ``kind(ofPath:isFolder:)``.
  /// - Returns: The file type icon of the path, with the badge of its change.
  static func icon(path: String, isFolder: Bool? = nil, kind: EditorSymbol.FileKind? = nil) -> PathChip.Icon {
    let kind = kind ?? Self.kind(ofPath: path, isFolder: isFolder)
    return FileTypeIcon.icon(path: path, isFolder: kind == .folder, kind: kind)
  }

  /// What the icon of ``icon(path:isFolder:kind:)`` is built from: the rule
  /// that each place shows, without the image.
  ///
  /// - Parameters:
  ///   - path: The path of the file or the folder.
  ///   - isFolder: What the host knows, or `nil` to find out.
  ///   - kind: The kind of the chip, or `nil` to take ``kind(ofPath:isFolder:)``.
  /// - Returns: The file, the type and the badge of the icon.
  static func iconSource(
    path: String, isFolder: Bool? = nil, kind: EditorSymbol.FileKind? = nil
  ) -> FileTypeIcon.Source {
    let kind = kind ?? Self.kind(ofPath: path, isFolder: isFolder)
    return FileTypeIcon.source(path: path, isFolder: kind == .folder, kind: kind)
  }

  /// What VoiceOver reads after the name when the chip has an origin: the
  /// counts of the chip, as the chip reads them alone, then the origin
  /// ("3 added, 1 removed, renamed from Scanner.swift").
  var originLabel: String? {
    guard let origin else { return nil }
    let name = PathChip.Parts(path: path, line: line).name
    guard let shown = kind == .binary ? nil : counts else { return origin.phrase }
    let spoken = EditorSwiftUIStrings.pathChipLabel(name: name, added: shown.added, removed: shown.removed)
    let tail = spoken.hasPrefix(name) ? String(spoken.dropFirst(name.count)).drop { $0 == "," || $0 == " " } : spoken[...]
    return "\(tail), \(origin.phrase)"
  }

  /// The chip: the file type icon, and the origin as the tooltip line and the
  /// words after the name that VoiceOver reads.
  private func pathChip(action: (@MainActor () -> Void)? = nil) -> PathChip {
    PathChip(
      path, kind: kind, isFolder: kind == .folder,
      icon: icon,
      line: line, counts: counts, action: action, help: origin?.helpPhrase, label: originLabel,
      isSelected: isSelected)
  }

  /// The chip with the scope of its file.
  @ViewBuilder
  private var scoped: some View {
    if let file {
      let select = { (change: AttachmentSelectionChange) in selectForInspector(file, change: change) }
      chip(selecting: file, select: select)
        .attachmentDragSource(file)
        .agentAttachmentScope(file, focusLook: .contentSurface, select: action == nil ? select : nil,
          attachesContextMenu: contextMenu == .own)
    } else {
      pathChip(action: action)
        .withoutSystemFocusEffect()
        .identified(identifier)
    }
  }

  /// The chip with its press: the action of the host, or the selection of
  /// the file in the inspector.
  @ViewBuilder
  private func chip(selecting file: Attachment, select: @escaping (AttachmentSelectionChange) -> Void) -> some View {
    if let action {
      pathChip(action: action)
        .withoutSystemFocusEffect()
        .identified(identifier)
    } else {
      pathChip()
        .identified(identifier)
        .modifier(InspectorSelectable(file: file, corners: .step(.medium), action: select))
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
