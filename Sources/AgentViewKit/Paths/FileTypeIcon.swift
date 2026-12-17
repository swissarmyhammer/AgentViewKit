import AppKit
import EditorSwiftUI
import SwiftUI
import UniformTypeIdentifiers

/// The one file type icon of the kit: the icon of the type of a file or a
/// folder that the system gives, as Finder shows it (card ^c6v56hp, D196).
///
/// Every path chip shows it, so an icon alone, the chip with no room for a
/// name, still tells what the path is: a `.swift` file, a `.png` and a folder
/// have three icons, and the same icon in each place. The file of a change
/// (a diff) wears a small badge of its change on the icon, so the icon alone
/// still tells added, deleted, modified, renamed or copied.
enum FileTypeIcon {
  /// The icon of a path, as the host hook of EditorKit's `PathChip`
  /// (`\.pathChipIcon`) asks for it.
  ///
  /// - Parameters:
  ///   - path: The path of the file or the folder.
  ///   - isFolder: Whether the path is a folder.
  /// - Returns: The icon of the type of the path.
  @MainActor
  static func icon(path: String, isFolder: Bool) -> PathChip.Icon? {
    .image(image(path: path, isFolder: isFolder))
  }

  /// What an icon is built from: the file it reads on disk, the type it falls
  /// back to, and the badge of a change. Two icons are the same icon when
  /// their sources have the same type and badge.
  struct Source: Equatable {
    /// The file whose own icon shows, or `nil` for a path that is not absolute.
    let url: URL?
    /// The type of the path.
    let type: UTType
    /// The badge of the change, or `nil` for no change.
    let badge: Badge?
  }

  /// The source of the icon of a path.
  ///
  /// - Parameters:
  ///   - path: The path of the file or the folder.
  ///   - isFolder: Whether the path is a folder.
  ///   - kind: The kind of the chip: a change gives a badge.
  /// - Returns: The file, the type and the badge of the icon.
  static func source(path: String, isFolder: Bool, kind: EditorSymbol.FileKind) -> Source {
    Source(
      url: fileURL(path: path, isFolder: isFolder), type: type(of: path, isFolder: isFolder),
      badge: Badge(kind: kind))
  }

  /// The icon of a path, with the badge of its change when it has one.
  ///
  /// - Parameters:
  ///   - path: The path of the file or the folder.
  ///   - isFolder: Whether the path is a folder.
  ///   - kind: The kind of the chip: a change gives a badge.
  /// - Returns: The icon.
  @MainActor
  static func icon(path: String, isFolder: Bool, kind: EditorSymbol.FileKind) -> PathChip.Icon {
    let base = image(path: path, isFolder: isFolder)
    guard let badge = source(path: path, isFolder: isFolder, kind: kind).badge else { return .image(base) }
    return .image(badged(base, with: badge))
  }

  /// The image of the type of a path.
  ///
  /// - Parameters:
  ///   - path: The path of the file or the folder.
  ///   - isFolder: Whether the path is a folder.
  /// - Returns: The icon of the file when it is on disk and not empty, else
  ///   the icon of its type, which the extension of the path gives.
  @MainActor
  static func image(path: String, isFolder: Bool) -> NSImage {
    let url = fileURL(path: path, isFolder: isFolder)
    return FileThumbnails.placeholder(for: FileThumbnails.placeholderSource(url: url, type: type(of: path, isFolder: isFolder)))
  }

  /// The URL of the file at a path.
  ///
  /// - Parameters:
  ///   - path: The path.
  ///   - isFolder: Whether the path is a folder.
  /// - Returns: The file URL, or `nil` for a path that is not absolute, such
  ///   as the relative path of a patch: no file is at such a path.
  static func fileURL(path: String, isFolder: Bool) -> URL? {
    guard path.hasPrefix("/") else { return nil }
    return URL(filePath: path, directoryHint: isFolder ? .isDirectory : .notDirectory)
  }

  /// The type of a path, from its extension.
  ///
  /// - Parameters:
  ///   - path: The path.
  ///   - isFolder: Whether the path is a folder.
  /// - Returns: The folder type, the type of the extension, or the plain data
  ///   type for a name with no known extension.
  static func type(of path: String, isFolder: Bool) -> UTType {
    if isFolder { return .folder }
    return UTType(filenameExtension: (path as NSString).pathExtension) ?? .data
  }

  /// The badge of a change on an icon.
  enum Badge: Equatable {
    case added, deleted, modified, renamed, copied

    /// The badge of a kind, or `nil` for a kind with no change.
    init?(kind: EditorSymbol.FileKind) {
      switch kind {
      case .added: self = .added
      case .deleted: self = .deleted
      case .modified: self = .modified
      case .renamed: self = .renamed
      case .copied: self = .copied
      case .document, .folder, .binary, .unknown: return nil
      }
    }

    /// The SF Symbol of the badge.
    var symbol: String {
      switch self {
      case .added: "plus.circle.fill"
      case .deleted: "minus.circle.fill"
      case .modified: "circle.circle.fill"
      case .renamed: "arrow.right.circle.fill"
      case .copied: "plus.square.on.square"
      }
    }

    /// The color of the badge.
    var color: NSColor {
      switch self {
      case .added: .systemGreen
      case .deleted: .systemRed
      case .modified: .systemOrange
      case .renamed, .copied: .systemBlue
      }
    }
  }

  /// The weight of the symbol of a badge.
  private static let badgeWeight = NSFont.Weight.bold

  /// The side of a badge, as a part of the side of the icon.
  private static let badgeScale: CGFloat = 0.5

  /// The icon with a badge at its lower trailing corner, drawn when the image
  /// is drawn so it follows the appearance.
  private static func badged(_ base: NSImage, with badge: Badge) -> NSImage {
    let size = base.size
    let image = NSImage(size: size, flipped: false) { rect in
      base.draw(in: rect)
      let side = rect.width * badgeScale
      let badgeRect = CGRect(x: rect.maxX - side, y: rect.minY, width: side, height: side)
      let configuration = NSImage.SymbolConfiguration(paletteColors: [.white, badge.color])
        .applying(.init(pointSize: side, weight: badgeWeight))
      if let symbol = NSImage(systemSymbolName: badge.symbol, accessibilityDescription: nil)?
        .withSymbolConfiguration(configuration)
      {
        symbol.draw(in: badgeRect)
      }
      return true
    }
    image.isTemplate = false
    return image
  }
}

extension View {
  /// Shows the file type icon of the kit (Finder's icon of the type) in each
  /// path chip of EditorKit below this view that has no icon of its own, such
  /// as the Working Directory and Locations rows of an inspector.
  ///
  /// The kit's own chips (``AgentPathChip``) and the composer give the icon
  /// themselves; a host that builds an `InspectorView` of its own applies this
  /// modifier around it. ``SwiftUI/View/attachmentInspector(selection:)``
  /// applies it to its content.
  ///
  /// - Returns: The view with the icon hook in its environment.
  public func agentFileTypeIcons() -> some View {
    pathChipIcon { path, isFolder in FileTypeIcon.icon(path: path, isFolder: isFolder) }
  }
}
