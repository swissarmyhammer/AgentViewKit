import AgentViewKitTestSupport
import EditorCommands
import EditorCommandsUI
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
/// The renderer of the pictures drops a picture with the placeholder, and
/// gives `nil` (``TranscriptChromePictures/picture(of:size:environment:)``).
/// Thus a line has no placeholder when its picture exists. The tests ask for
/// the picture of each chrome line through
/// ``TranscriptChromePictures/image(of:size:environment:)``, the path of the
/// flat row, in Light and in Dark, and for the picture of a view that the
/// renderer cannot draw. They read no pixel and open no window.
@MainActor @Suite struct TranscriptChromePictureTests {
  /// The size of the place of a line.
  static let size = CGSize(width: 600, height: 32)

  /// The scale of the pictures.
  static let scale: CGFloat = 2

  /// Each chrome line, with each status and each disclosure of a tool call.
  nonisolated static var lines: [TranscriptChromeLine] {
    var lines: [TranscriptChromeLine] = MessageRole.allCases.map { .messageHeader($0, nil) }
    lines += [SendState.pending, .sent, .failed].map { .messageHeader(.user, $0) }
    lines.append(
      .messageActions(
        MessageActionsLook(
          buttons: [
            MessageActionsLook.Button(title: "Copy", systemImage: "doc.on.doc", isEnabled: true),
            MessageActionsLook.Button(title: "Retry", systemImage: "arrow.clockwise", isEnabled: false),
          ])))
    lines.append(.codeBlockHeader(title: "swift", iconName: "swift"))
    lines.append(.codeBlockHeader(title: CodeBlockView.plainTextName, iconName: nil))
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

    #expect(
      TranscriptChromePictures().image(of: line, size: Self.size, environment: environment) != nil,
      "\(line) \(scheme)")
  }

  /// The environment of a view in a command scope of a command system, as
  /// the rows of a thread in an app have it.
  ///
  /// - Parameter scheme: The color scheme.
  /// - Returns: The environment.
  static func scopedEnvironment(_ scheme: ColorScheme) throws -> EnvironmentValues {
    let record = EnvironmentRecord()
    StyleViewHost.layOut(
      EnvironmentReader(record: record)
        .commandScope(segment: FocusSegment(kind: "chromePictureTests"))
        .commandSystem(CommandSystem()))
    var environment = try #require(record.environment)
    environment.colorScheme = scheme
    environment.displayScale = scale
    return environment
  }

  /// A production change that fails this test: the picture of a chrome line
  /// draws a view that adds a platform view in a command scope, such as an
  /// EditorKit button with its geometry probe, so the picture is the yellow
  /// placeholder in an app with a command system (Testudo, ^pg2npxk), or
  /// the renderer tries a line that it cannot draw there.
  @Test(arguments: lines, [ColorScheme.light, .dark])
  func eachChromeLinePictureInACommandScopeHasNoPlaceholder(line: TranscriptChromeLine, scheme: ColorScheme) throws {
    let environment = try Self.scopedEnvironment(scheme)
    guard line.hasPicture(in: environment) else {
      #expect(TranscriptChromePictures.picture(of: line.view, size: Self.size, environment: environment) == nil)
      return
    }

    #expect(
      TranscriptChromePictures().image(of: line, size: Self.size, environment: environment) != nil,
      "\(line) \(scheme)")
  }

  /// A production change that fails this test: no chrome line has a picture
  /// in a command scope, so each flat row of an app builds the real views of
  /// its headers.
  @Test func theHeaderOfAToolCallHasAPictureInACommandScope() throws {
    let environment = try Self.scopedEnvironment(.light)
    let line = TranscriptChromeLine.toolCallHeader(
      TranscriptToolCallHeader(title: "Read a.swift", kind: .read, status: .completed, disclosure: .collapsed))

    #expect(line.hasPicture(in: environment))
  }

  /// A production change that fails this test: the view of the picture of a
  /// line takes another place than the real view of the line, such as a still
  /// tool call header with another font or inset than the button.
  ///
  /// The two views fit the same size at the width of the place of the line,
  /// and the real view of the line draws with no placeholder out of a command
  /// scope, so the picture has the place of the real view.
  @Test(arguments: lines, [ColorScheme.light, .dark])
  func thePictureViewOfALineLooksAsItsRealView(line: TranscriptChromeLine, scheme: ColorScheme) throws {
    var environment = EnvironmentValues()
    environment.colorScheme = scheme
    environment.displayScale = Self.scale

    let real = StyleViewHost.size(of: line.view.environment(\.self, environment), width: Self.size.width)
    let still = StyleViewHost.size(of: line.pictureView.environment(\.self, environment), width: Self.size.width)

    #expect(real == still, "\(line) \(scheme)")
    #expect(TranscriptChromePictures.picture(of: line.pictureView, size: Self.size, environment: environment) != nil)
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
}

/// The environment that an ``EnvironmentReader`` read.
@MainActor final class EnvironmentRecord {
  /// The environment, or `nil` before the first body.
  var environment: EnvironmentValues?
}

/// A view that records its environment.
private struct EnvironmentReader: View {
  /// The record of the environment.
  let record: EnvironmentRecord

  @Environment(\.self) private var environment

  var body: some View {
    record.environment = environment
    return Color.clear.frame(width: 10, height: 10)
  }
}
