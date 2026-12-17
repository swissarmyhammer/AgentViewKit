import Foundation
import Testing

/// The rule of EditorKit `style.md` "Review gallery" (rule 9): a picture of
/// the gallery comes only from a real window, as the window server shows it,
/// for a person to look at. No file of this package draws a view into a bitmap
/// or renders it offscreen.
///
/// The test reads the text of the sources, not a pixel. It needs no window and no
/// permission, so `--filter NoOffscreenCaptureTests` runs it on any Mac.
@Suite struct NoOffscreenCaptureTests {
  /// The calls that draw a view into an image of the process. Each is written
  /// in two parts, so this file does not name it.
  static let forbidden: [String] = [
    "cache" + "Display", "Image" + "Renderer", "bitmapImageRep" + "ForCachingDisplay",
    "NSBitmap" + "ImageRep", "CG" + "Context", "tiff" + "Representation", "InProcess" + "Capture",
  ]

  /// The folder of the sources of this package.
  static let sources = URL(fileURLWithPath: #filePath).deletingLastPathComponent()

  /// The Swift files of the folder, this file left out.
  ///
  /// - Returns: The URLs of the files.
  static func swiftFiles() -> [URL] {
    let files =
      FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil)?
      .compactMap { $0 as? URL } ?? []
    return files.filter { $0.pathExtension == "swift" && $0.lastPathComponent != "NoOffscreenCaptureTests.swift" }
  }

  /// The guard sees the sources: it finds Swift files beside this one.
  @Test func theGuardSeesTheSources() {
    #expect(Self.swiftFiles().count > 10)
  }

  /// No file draws a view into a bitmap or renders it offscreen.
  @Test func noFileCapturesOffscreen() throws {
    var hits: [String] = []
    for file in Self.swiftFiles() {
      let text = try String(contentsOf: file, encoding: .utf8)
      for word in Self.forbidden where text.contains(word) {
        hits.append("\(file.lastPathComponent): \(word)")
      }
    }
    #expect(hits.isEmpty, "Offscreen capture is not allowed in the gallery: \(hits.sorted())")
  }
}
