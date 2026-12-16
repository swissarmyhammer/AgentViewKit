import AppKit
import EditorReviewGallery
import EditorTheme
import SwiftUI
import Testing

@testable import EditorTestSupport

/// The pictures of the gallery, drawn in the process: the window of each
/// picture draws its own content view into a bitmap
/// (`cacheDisplay(in:to:)`), so no run asks for the Screen Recording
/// permission or for any other permission of the machine.
///
/// This is the same call as `ReviewGallery/record(suite:named:size:window:appearances:theme:settle:content:)`
/// of EditorKit, with the same arguments and the same mount, and it shadows that
/// call in this package, so every picture of the package takes this path.
/// The window server composites the glass of a view; the bitmap of a view
/// does not, so a Liquid Glass part draws its edge and its tint with no
/// refraction of what is behind it and no shadow, and a few strokes of the
/// edge of a glass part can show as small ticks. A window of a screen with
/// one pixel per point draws each picture at that scale, and the picture
/// is then the larger copy of it.
extension ReviewGallery {
  /// How long the wait for a stable picture lasts.
  private static let stableTimeout: TimeInterval = 15

  /// Mounts any view in a window in each look, draws it, and writes it as the
  /// image `name` of `suite`, for the next page.
  ///
  /// - Parameters:
  ///   - suite: The section of the page, and the folder of the image.
  ///   - name: The name of the image: `<name>-<look>.png`.
  ///   - size: The size of the content of the window, in points.
  ///   - window: The window the view mounts in.
  ///   - appearances: The looks to draw; Light and Dark by default.
  ///   - theme: The theme of the view; `SystemTheme` by default.
  ///   - settle: The wait for an event of the mounted view before the picture.
  ///   - content: The view in a look.
  /// - Throws: A `ReviewScreenError`, a `WindowCaptureError`, or the error of
  ///   `settle`, of the encoding or of the write.
  func record<Content: View>(
    suite: String, named name: String, size: CGSize, window: ReviewWindowStyle = .content,
    appearances: [ReviewAppearance] = ReviewAppearance.allCases, theme: any Theme = SystemTheme(),
    settle: @escaping @MainActor (ReviewMount) async throws -> Void = { _ in },
    @ViewBuilder content: @escaping @MainActor (ReviewAppearance) -> Content
  ) async throws {
    for appearance in appearances {
      let controller = NSHostingController(rootView: ReviewScreenRoot(theme: theme) { content(appearance) })
      controller.sizingOptions = []
      if window == .titled { controller.sceneBridgingOptions = [.toolbars, .title] }
      let captureWindow = CaptureWindow(contentSize: size, styleMask: window.styleMask)
      captureWindow.appearance = NSAppearance(named: appearance.appearanceName(under: theme))
      captureWindow.contentViewController = controller
      captureWindow.setContentSize(size)
      defer { captureWindow.close() }
      captureWindow.orderInForCapture()

      _ = try await Self.stablePicture(of: captureWindow)
      try await settle(ReviewMount(window: captureWindow, hostingView: controller.view))
      let picture = try await Self.stablePicture(of: captureWindow)
      let needs = controller.sizeThatFits(in: size)
      guard needs.width <= size.width, needs.height <= size.height else {
        throw ReviewScreenError.clipped(needs: needs, window: size)
      }
      guard picture.hasMoreThanOneColor() else { throw WindowCaptureError.blank }
      try record(picture, suite: suite, named: name, in: appearance)
    }
  }

  /// The picture of `window` once two pictures in a row are the same: the
  /// layout and the first draw are done.
  ///
  /// - Parameter window: The window.
  /// - Returns: The picture.
  /// - Throws: `ReviewScreenError.layoutNeverSettled` when the pictures keep changing
  ///   until ``stableTimeout`` ends.
  private static func stablePicture(of window: NSWindow) async throws -> CapturedImage {
    let deadline = Date().addingTimeInterval(stableTimeout)
    var previous = try picture(of: window)
    while Date() < deadline {
      await EditorTestSupport.settle(for: settleSliceInterval)
      let next = try picture(of: window)
      if next == previous { return next }
      previous = next
    }
    throw ReviewScreenError.layoutNeverSettled(changing: [String(describing: type(of: window))])
  }

  /// The content view of `window`, drawn at the scale of every picture.
  ///
  /// - Parameter window: The window.
  /// - Returns: The picture.
  private static func picture(of window: NSWindow) throws -> CapturedImage {
    window.layoutIfNeeded()
    let view = try #require(window.contentView)
    let scale = CapturedImage.captureScale
    let bitmap = try #require(
      NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: Int(view.bounds.width) * scale, pixelsHigh: Int(view.bounds.height) * scale,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
        bytesPerRow: 0, bitsPerPixel: 0))
    bitmap.size = view.bounds.size
    // The content view draws no window background: fill it first, in the appearance of the window.
    window.effectiveAppearance.performAsCurrentDrawingAppearance {
      NSGraphicsContext.saveGraphicsState()
      NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
      NSColor.windowBackgroundColor.setFill()
      NSRect(origin: .zero, size: view.bounds.size).fill()
      NSGraphicsContext.restoreGraphicsState()
    }
    view.cacheDisplay(in: view.bounds, to: bitmap)
    return try CapturedImage(image: try #require(bitmap.cgImage))
  }
}
