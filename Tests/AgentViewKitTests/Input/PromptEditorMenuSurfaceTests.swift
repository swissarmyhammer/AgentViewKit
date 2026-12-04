import CoreGraphics
import EditorStyle
import SwiftUI
import Testing

@testable import AgentViewKit

/// The surface of the completion menu of the composer is opaque (card
/// 01M90K55D5D8H81WG286H8TXF4).
///
/// The user: "allowing the status message to bleed through is odd". In the
/// glass container of the bottom bar of a thread, the glass of each control
/// draws under the content of all controls, so a menu on glass alone shows
/// the state banner and the transcript through its rows. The test draws the
/// fill of the surface (``PromptEditorMenuFill``) over a pure red view, with
/// no window. `ImageRenderer` draws no view with a glass effect, so the test
/// draws the fill with no glass.
@MainActor @Suite(.serialized) struct PromptEditorMenuSurfaceTests {
  /// The size of the surface of the test.
  static let size = CGSize(width: 200, height: 120)

  /// The margin from the edges that the test does not read, for the round
  /// corners of the surface.
  static let cornerMargin = 24

  /// A production change that fails this test: the menu has no fill of its
  /// own, so what is behind it, such as the state banner or the transcript,
  /// shows through its rows.
  @Test(arguments: [ColorScheme.light, .dark])
  func nothingBehindTheMenuShowsThroughItsSurface(scheme: ColorScheme) throws {
    let view = ZStack {
      Color(red: 1, green: 0, blue: 0)
      Color.clear.frame(width: Self.size.width, height: Self.size.height).modifier(PromptEditorMenuFill())
    }
    .frame(width: Self.size.width, height: Self.size.height)
    .environment(\.colorScheme, scheme)
    let renderer = ImageRenderer(content: view)
    renderer.scale = 1
    let image = try #require(renderer.cgImage)

    #expect(Self.redPixels(in: image, margin: Self.cornerMargin) == 0)
  }

  /// A red view with ``PromptEditorMenuHiding`` over a white view, while
  /// the composer shows its menu or not.
  ///
  /// - Parameter menuShows: Whether the composer shows its menu.
  /// - Returns: The count of the red pixels of its picture.
  static func redPixelsOfACoveredRow(menuShows: Bool) throws -> Int {
    let view = ZStack {
      Color.white
      Color(red: 1, green: 0, blue: 0).modifier(PromptEditorMenuHiding(hides: menuShows))
    }
    .frame(width: size.width, height: size.height)
    let renderer = ImageRenderer(content: view)
    renderer.scale = 1
    return redPixels(in: try #require(renderer.cgImage), margin: 0)
  }

  /// A production change that fails this test: a row of the bottom bar,
  /// such as the state banner, shows between the open menu and the field,
  /// or at the sides of the menu (the user: "somewhat 'far' away from the
  /// composer").
  @Test func aRowAboveTheComposerHidesWhileTheMenuShows() throws {
    #expect(try Self.redPixelsOfACoveredRow(menuShows: true) == 0)
  }

  /// A production change that fails this test: a row of the bottom bar
  /// hides also when the composer shows no menu.
  @Test func aRowAboveTheComposerShowsWhileNoMenuShows() throws {
    #expect(try Self.redPixelsOfACoveredRow(menuShows: false) > 0)
  }

  /// The count of the pure red pixels of a picture, inside a margin.
  ///
  /// - Parameters:
  ///   - image: The picture.
  ///   - margin: The pixels at each edge that the count leaves out.
  /// - Returns: The count of the opaque pixels with a high red and a low
  ///   green and blue.
  static func redPixels(in image: CGImage, margin: Int) -> Int {
    let width = image.width
    let height = image.height
    var bytes = [UInt8](repeating: 0, count: width * height * 4)
    bytes.withUnsafeMutableBytes { buffer in
      let context = CGContext(
        data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
      context?.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    }
    var count = 0
    for y in margin..<(height - margin) {
      for x in margin..<(width - margin) {
        let index = (y * width + x) * 4
        if bytes[index] > 200 && bytes[index + 1] < 60 && bytes[index + 2] < 60 {
          count += 1
        }
      }
    }
    return count
  }
}
