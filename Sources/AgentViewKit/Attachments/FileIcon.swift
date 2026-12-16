import AppKit
import QuickLookThumbnailing
import SwiftUI
import UniformTypeIdentifiers

/// The image of a file, as Finder shows it (D196).
///
/// A small icon, with a side less than ``previewMinimumSide``, shows the icon
/// of the file type from `NSWorkspace`, as Finder does: a preview of the
/// content at the size of a row or a pill looks like a blank page (Testudo
/// D243, 2026-12-05). A large icon shows the Quick Look thumbnail of the
/// content of the file, which `QLThumbnailGenerator` makes at the scale of the
/// screen. Until the thumbnail is ready, and when Quick Look makes no
/// thumbnail, the large icon shows the icon of the file from `NSWorkspace`.
/// The system makes each image, so the kit draws no type icons of its own.
///
/// ``AttachmentChip`` and the header of ``ArtifactView`` show it.
public struct FileIcon: View {
  /// The location of the file, or `nil` for content that has no file.
  let url: URL?

  /// The type of the content. The placeholder shows the icon of this type
  /// when no file is at ``url``.
  let type: UTType

  /// The width and the height of the image, in points.
  let side: CGFloat

  /// The smallest side, in points, at which the icon shows a preview of the
  /// content of the file. A smaller icon shows the icon of the file type.
  /// The value keeps the icon of ``AttachmentChip`` and of the header of
  /// ``ArtifactView`` small at each text size.
  public static let previewMinimumSide: CGFloat = 64

  /// Tells if an icon with a side shows a preview of the content.
  ///
  /// - Parameter side: The side of the icon, in points.
  /// - Returns: `true` when `side` is ``previewMinimumSide`` or more.
  static func showsPreview(side: CGFloat) -> Bool {
    side >= previewMinimumSide
  }

  /// Tells if the view takes only the width of the paint of its image, and
  /// not the empty sides of the square of the icon.
  private var isSideMarginTrimmed = false

  @Environment(\.displayScale) private var displayScale
  @Environment(\.fileThumbnailLoader) private var loader
  @State private var thumbnail: NSImage?

  /// Makes the image of an attached file.
  ///
  /// - Parameters:
  ///   - attachment: The file.
  ///   - side: The width and the height of the image, in points.
  public init(_ attachment: Attachment, side: CGFloat) {
    self.init(url: attachment.url, type: attachment.type, side: side)
  }

  /// Makes the image of content that has no file: the icon of its type.
  ///
  /// - Parameters:
  ///   - type: The type of the content.
  ///   - side: The width and the height of the image, in points.
  public init(type: UTType, side: CGFloat) {
    self.init(url: nil, type: type, side: side)
  }

  private init(url: URL?, type: UTType, side: CGFloat) {
    self.url = url
    self.type = type
    self.side = side
  }

  /// The icon with the width of its paint. A document icon of macOS stands
  /// in a square with empty sides, so a surface with equal padding around the
  /// square shows more space beside the icon than at its other edge.
  ///
  /// - Returns: The view.
  func trimmingSideMargins() -> FileIcon {
    var icon = self
    icon.isSideMarginTrimmed = true
    return icon
  }

  public var body: some View {
    let image = Self.image(url: url, type: type, side: side, thumbnail: thumbnail)
    let margin = isSideMarginTrimmed ? Self.sideMargin(of: image, side: side) : 0
    Image(nsImage: image)
      .resizable()
      .scaledToFit()
      .frame(width: side, height: side)
      .padding(.horizontal, -margin)
      .accessibilityHidden(true)
      // A new file starts with no thumbnail, so the image of the last file
      // does not show for the new file.
      .id(url)
      .task(id: FileThumbnails.Size(url: url, side: side, scale: displayScale)) {
        guard let url, Self.showsPreview(side: side) else { return }
        thumbnail = await loader.thumbnail(url, CGSize(width: side, height: side), displayScale)
      }
  }

  /// The image that the view shows.
  ///
  /// - Parameters:
  ///   - url: The location of the file, or `nil`.
  ///   - type: The type of the content.
  ///   - side: The side of the icon, in points.
  ///   - thumbnail: The thumbnail that the view loaded, or `nil`.
  /// - Returns: For a small side, the icon of `type`. Else `thumbnail`, else
  ///   the thumbnail of the file in the cache of ``FileThumbnails``, else the
  ///   placeholder.
  static func image(url: URL?, type: UTType, side: CGFloat, thumbnail: NSImage?) -> NSImage {
    guard showsPreview(side: side) else { return FileThumbnails.placeholder(for: .type(type)) }
    if let thumbnail { return thumbnail }
    if let url, let cached = FileThumbnails.cached(url) { return cached }
    return FileThumbnails.placeholder(for: FileThumbnails.placeholderSource(url: url, type: type))
  }
}

/// Makes the thumbnail of a file for a ``FileIcon``.
///
/// The default loader, ``quickLook``, asks Quick Look. A test or a
/// `#Preview` gives a loader of its own.
struct FileThumbnailLoader {
  /// Makes the thumbnail of the file at a URL, at a size in points and a
  /// scale. The result is `nil` when there is no thumbnail.
  let thumbnail: @MainActor (URL, CGSize, CGFloat) async -> NSImage?

  /// The loader that asks Quick Look, through the cache of
  /// ``FileThumbnails``.
  static let quickLook = FileThumbnailLoader { url, size, scale in
    await FileThumbnails.thumbnail(of: url, size: size, scale: scale)
  }
}

extension EnvironmentValues {
  /// The loader that each ``FileIcon`` gets its thumbnail from.
  @Entry var fileThumbnailLoader = FileThumbnailLoader.quickLook
}

/// The Quick Look thumbnails of files, as Finder shows them, and their
/// placeholders (D196).
///
/// A cache holds each thumbnail by the location and the modification date of
/// its file. So a view that shows the file again shows the thumbnail at
/// once, and a changed file gets a new thumbnail.
enum FileThumbnails {
  /// The representation types of each request: the thumbnail of the
  /// content, and the icon of the file when Quick Look has no thumbnail.
  static let representationTypes: QLThumbnailGenerator.Request.RepresentationTypes = [.thumbnail, .icon]

  /// The size of a thumbnail that a view asks for, as the key of its load.
  struct Size: Hashable {
    /// The location of the file.
    let url: URL?
    /// The width and the height, in points.
    let side: CGFloat
    /// The scale of the screen.
    let scale: CGFloat
  }

  /// The source of the placeholder of a file.
  enum PlaceholderSource: Equatable {
    /// The icon of the file at this path.
    case file(String)
    /// The icon of this type, for content that has no file on disk.
    case type(UTType)
  }

  /// A thumbnail in the cache, with its size in pixels.
  private final class Entry {
    /// The thumbnail.
    let image: NSImage
    /// The larger side of the bitmap that Quick Look made, in pixels.
    let pixels: CGFloat

    init(image: NSImage, pixels: CGFloat) {
      self.image = image
      self.pixels = pixels
    }
  }

  /// The thumbnails, by ``key(of:)``.
  private static let cache = NSCache<NSString, Entry>()

  /// The request of the thumbnail of a file.
  ///
  /// - Parameters:
  ///   - url: The location of the file.
  ///   - size: The size of the thumbnail, in points.
  ///   - scale: The scale of the screen.
  /// - Returns: A request for ``representationTypes`` in icon mode, so that
  ///   the thumbnail has the look of the icon that Finder shows.
  static func request(for url: URL, size: CGSize, scale: CGFloat) -> QLThumbnailGenerator.Request {
    let request = QLThumbnailGenerator.Request(
      fileAt: url, size: size, scale: scale, representationTypes: representationTypes)
    request.iconMode = true
    return request
  }

  /// Makes the thumbnail of a file, or gives it from the cache.
  ///
  /// - Parameters:
  ///   - url: The location of the file.
  ///   - size: The size of the thumbnail, in points.
  ///   - scale: The scale of the screen.
  ///   - generate: Makes the image of a request. The default asks Quick
  ///     Look.
  /// - Returns: The thumbnail, or `nil` when the URL is not a file URL, when
  ///   the file is empty (``isEmptyFile(_:)``), or when `generate` gives no
  ///   image.
  static func thumbnail(
    of url: URL, size: CGSize, scale: CGFloat,
    generate: @MainActor (QLThumbnailGenerator.Request) async -> NSImage? = generate(_:)
  ) async -> NSImage? {
    // For an empty file, Quick Look gives a blank page. The placeholder, the
    // icon of the type, stays.
    guard url.isFileURL, !isEmptyFile(url), let key = key(of: url) else { return nil }
    let pixels = max(size.width, size.height) * scale
    if let entry = cache.object(forKey: key), entry.pixels >= pixels {
      return entry.image
    }
    guard let image = await generate(request(for: url, size: size, scale: scale)) else { return nil }
    cache.setObject(Entry(image: image, pixels: pixels), forKey: key)
    return image
  }

  /// The thumbnail of a file in the cache.
  ///
  /// - Parameter url: The location of the file.
  /// - Returns: The thumbnail of the file as it is now, or `nil`.
  static func cached(_ url: URL) -> NSImage? {
    key(of: url).flatMap { cache.object(forKey: $0)?.image }
  }

  /// Asks Quick Look for the best image of a request.
  ///
  /// - Parameter request: The request.
  /// - Returns: The image, or `nil` when Quick Look makes none, such as for
  ///   a missing file.
  static func generate(_ request: QLThumbnailGenerator.Request) async -> NSImage? {
    try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request).nsImage
  }

  /// The source of the placeholder of content.
  ///
  /// - Parameters:
  ///   - url: The location of the file, or `nil`.
  ///   - type: The type of the content.
  /// - Returns: The file, when a file that is not empty is at `url`, else
  ///   the type.
  static func placeholderSource(url: URL?, type: UTType) -> PlaceholderSource {
    guard let url, url.isFileURL, FileManager.default.fileExists(atPath: url.path(percentEncoded: false)),
      !isEmptyFile(url)
    else { return .type(type) }
    return .file(url.path(percentEncoded: false))
  }

  /// The placeholder of content: the icon that `NSWorkspace` gives.
  ///
  /// - Parameter source: The source of the placeholder.
  /// - Returns: The icon of the file, or of the type.
  static func placeholder(for source: PlaceholderSource) -> NSImage {
    switch source {
    case .file(let path): NSWorkspace.shared.icon(forFile: path)
    case .type(let type): NSWorkspace.shared.icon(for: type)
    }
  }

  /// The key of a file in the cache: its path and its modification date.
  ///
  /// - Parameter url: The location of the file.
  /// - Returns: The key, or `nil` when the file has no modification date,
  ///   such as a missing file.
  /// Tells if the file at `url` has size 0. For such a file, Quick Look and
  /// the icon of the file give a blank page, so the icon shows the icon of
  /// the file type.
  ///
  /// - Parameter url: The URL of a file.
  /// - Returns: `true` when the file exists and has size 0.
  static func isEmptyFile(_ url: URL) -> Bool {
    let attributes = try? FileManager.default.attributesOfItem(atPath: url.path(percentEncoded: false))
    return (attributes?[.size] as? NSNumber)?.intValue == 0
  }

  private static func key(of url: URL) -> NSString? {
    // The attributes of the file manager have no cache, as the resource
    // values of a URL have, so a changed file gives a new key.
    let path = url.path(percentEncoded: false)
    guard let date = (try? FileManager.default.attributesOfItem(atPath: path))?[.modificationDate] as? Date
    else { return nil }
    return "\(path)|\(date.timeIntervalSinceReferenceDate)" as NSString
  }
}

extension FileIcon {
  /// The pixels for each point at which ``sideMargin(of:side:)`` reads an
  /// image.
  private static let marginScale: CGFloat = 2

  /// The opacity from which a pixel counts as paint. The soft shadow of a
  /// document icon is below it.
  private static let paintOpacity: CGFloat = 0.25

  /// The margins that are read, by the image and the side.
  private static let sideMargins = NSMapTable<NSImage, NSMutableDictionary>.weakToStrongObjects()

  /// The width of the empty space at each side of an image in a square: the
  /// smaller of the left and the right margin, so that no paint is lost.
  ///
  /// - Parameters:
  ///   - image: The image of an icon.
  ///   - side: The side of the square, in points.
  /// - Returns: The margin, in points. An image with no paint has none.
  static func sideMargin(of image: NSImage, side: CGFloat) -> CGFloat {
    let read = sideMargins.object(forKey: image) ?? NSMutableDictionary()
    if let margin = read[side] as? CGFloat { return margin }
    let margin = readSideMargin(of: image, side: side)
    read[side] = margin
    sideMargins.setObject(read, forKey: image)
    return margin
  }

  /// Draws the image as the view does, fit in the square, and reads its
  /// first and last column with paint.
  private static func readSideMargin(of image: NSImage, side: CGFloat) -> CGFloat {
    let pixels = Int((side * marginScale).rounded())
    guard pixels > 0, image.size.width > 0, image.size.height > 0,
      let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
        bytesPerRow: 0, bitsPerPixel: 0),
      let context = NSGraphicsContext(bitmapImageRep: bitmap)
    else { return 0 }
    let fit = CGFloat(pixels) / max(image.size.width, image.size.height)
    let size = CGSize(width: image.size.width * fit, height: image.size.height * fit)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    image.draw(
      in: CGRect(
        x: (CGFloat(pixels) - size.width) / 2, y: (CGFloat(pixels) - size.height) / 2,
        width: size.width, height: size.height))
    NSGraphicsContext.restoreGraphicsState()
    let hasPaint = { (column: Int) in
      (0..<pixels).contains { bitmap.colorAt(x: column, y: $0)?.alphaComponent ?? 0 > paintOpacity }
    }
    guard let first = (0..<pixels).first(where: hasPaint),
      let last = (0..<pixels).last(where: hasPaint)
    else { return 0 }
    return CGFloat(min(first, pixels - 1 - last)) / marginScale
  }
}
