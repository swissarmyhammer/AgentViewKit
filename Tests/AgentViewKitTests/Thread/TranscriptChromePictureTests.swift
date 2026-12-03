import CoreGraphics
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// No picture of a chrome line of a flat row shows the placeholder of
/// `ImageRenderer` (card 01M8XZTTA1WY6XZ6EZXY2VFABQ): a yellow box with a
/// red prohibited sign, which the renderer draws in place of a platform
/// view that it cannot draw. The user saw the placeholder on transcript
/// rows while scrolling.
///
/// The tests draw each chrome line through
/// ``TranscriptChromePictures/image(of:size:environment:)``, the path of the
/// flat row, in Light and in Dark, and they draw a view that the renderer
/// cannot draw. They open no window.
@MainActor @Suite struct TranscriptChromePictureTests {
  /// The size of the place of a line.
  static let size = CGSize(width: 600, height: 32)

  /// The scale of the pictures.
  static let scale: CGFloat = 2

  /// The most placeholder pixels that a picture can have. A line draws no
  /// pure yellow, so one small placeholder is far more than this.
  static let placeholderPixelLimit = 0

  /// Each chrome line, with each status and each disclosure of a tool call.
  nonisolated static var lines: [TranscriptChromeLine] {
    var lines: [TranscriptChromeLine] = MessageRole.allCases.map { .messageHeader($0) }
    lines += [SendState.pending, .sent, .failed].map { .sendState($0) }
    lines.append(
      .messageActions(
        MessageActionsLook(
          buttons: [
            MessageActionsLook.Button(title: "Copy", systemImage: "doc.on.doc", isEnabled: true),
            MessageActionsLook.Button(title: "Retry", systemImage: "arrow.clockwise", isEnabled: false),
          ])))
    lines.append(.codeBlockHeader(title: "swift"))
    lines.append(.thoughtHeader(title: "Thought for 3 seconds"))
    let statuses: [ToolCallStatus] = [.pending, .inProgress, .paused, .completed, .failed]
    let disclosures: [TranscriptToolCallHeader.Disclosure] = [.hidden, .collapsed, .expanded]
    for status in statuses {
      for disclosure in disclosures {
        lines.append(
          .toolCallHeader(
            TranscriptToolCallHeader(
              title: "Read Sources/Chrome.swift", kind: .read, status: status, disclosure: disclosure)))
      }
    }
    return lines
  }

  /// A production change that fails this test: the real view of a chrome
  /// line holds a platform view, such as an AppKit control or spinner, so
  /// its picture is the yellow placeholder of `ImageRenderer`.
  @Test(arguments: lines, [ColorScheme.light, .dark])
  func thePictureOfAChromeLineHasNoPlaceholder(line: TranscriptChromeLine, scheme: ColorScheme) throws {
    var environment = EnvironmentValues()
    environment.colorScheme = scheme
    environment.displayScale = Self.scale
    let image = try #require(TranscriptChromePictures().image(of: line, size: Self.size, environment: environment))

    #expect(Self.placeholderPixels(in: image) <= Self.placeholderPixelLimit, "\(line) \(scheme)")
  }

  /// A production change that fails this test: the renderer of the chrome
  /// pictures keeps the placeholder picture of a view that it cannot draw,
  /// so the flat row shows a yellow box with a red sign in place of the
  /// line.
  @Test(arguments: [ColorScheme.light, .dark])
  func aViewThatTheRendererCannotDrawGivesNoPicture(scheme: ColorScheme) {
    var environment = EnvironmentValues()
    environment.colorScheme = scheme
    environment.displayScale = Self.scale

    #expect(TranscriptChromePictures.picture(of: ProgressView(), size: Self.size, environment: environment) == nil)
  }

  /// A production change that fails this test: the check of the
  /// placeholder drops the picture of a view that the renderer draws, so
  /// the flat row shows no chrome picture.
  @Test(arguments: [ColorScheme.light, .dark])
  func aViewThatTheRendererDrawsGivesAPicture(scheme: ColorScheme) {
    var environment = EnvironmentValues()
    environment.colorScheme = scheme
    environment.displayScale = Self.scale

    #expect(
      TranscriptChromePictures.picture(of: Text(verbatim: "Header"), size: Self.size, environment: environment) != nil)
  }

  /// The count of pixels of a picture in the yellow of the placeholder of
  /// `ImageRenderer`.
  ///
  /// - Parameter image: The picture.
  /// - Returns: The count of opaque pixels with a high red, a high green
  ///   and a low blue.
  static func placeholderPixels(in image: CGImage) -> Int {
    let width = image.width
    let height = image.height
    var bytes = [UInt8](repeating: 0, count: width * height * 4)
    let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
      guard
        let context = CGContext(
          data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
          space: CGColorSpace(name: CGColorSpace.sRGB)!,
          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
      else { return false }
      context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
      return true
    }
    guard drawn else { return Int.max }
    var count = 0
    for index in stride(from: 0, to: bytes.count, by: 4) {
      let (red, green, blue, alpha) = (bytes[index], bytes[index + 1], bytes[index + 2], bytes[index + 3])
      if alpha > 200 && red > 200 && green > 160 && blue < 80 {
        count += 1
      }
    }
    return count
  }
}
