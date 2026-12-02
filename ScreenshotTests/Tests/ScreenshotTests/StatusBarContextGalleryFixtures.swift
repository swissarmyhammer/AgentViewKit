@testable import AgentViewKit
import AgentViewKitTestSupport
import EditorStyle
import EditorTheme
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI

/// The fixtures of the "Status Bar – Context" image: the context gauge of
/// the status bar of the composer at 0%, 45% and 85%, the three colors of
/// the scale of its arc, and the same gauge in a status line (Testudo D228).
enum StatusBarContextGalleryFixtures {
  /// The size of the image.
  static let size = CGSize(width: 520, height: 420)

  /// The size of the context window of each session, in tokens.
  static let windowSize = 200_000

  /// The used percentages of the sessions.
  static let percentages = [0, 45, 85]

  /// A preview session whose agent reported the use of `percentage` of the
  /// window, or no use for 0.
  ///
  /// - Parameter percentage: The used percentage.
  /// - Returns: The session.
  static func session(percentage: Int) -> SessionModel {
    guard percentage > 0 else { return .preview() }
    let usage = UsageUpdate(size: windowSize, used: windowSize * percentage / 100)
    return .preview(transcript: [.update(.usageUpdate(usage))])
  }

  /// The image.
  static var gallery: some View {
    StatusBarContextGallery()
  }
}

/// The captions and the gauges of the image.
private struct StatusBarContextGallery: View {
  @Environment(\.editorStyle) private var editorStyle
  @Environment(\.editorTheme) private var editorTheme

  var body: some View {
    let fixtures = StatusBarContextGalleryFixtures.self
    VStack(alignment: .leading, spacing: editorStyle.spacing.l) {
      ForEach(fixtures.percentages, id: \.self) { percentage in
        let session = fixtures.session(percentage: percentage)
        section(percentage == 0 ? "No usage update yet (0%)" : "\(percentage)% of the context window") {
          HStack(spacing: editorStyle.spacing.l) {
            StatusBarItems(session: session)
            StatusLineGalleryFixtures.header(
              StatusLineView(session: session, sessionTitle: "Status line", model: StatusLineModel())
                .statusLine(contextLine))
          }
        }
      }
    }
    .padding(editorStyle.tile.margin)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
  }

  /// A status line that shows only the gauge and the percentage of the
  /// `context` module.
  private var contextLine: StatusLineDefinition {
    var definition = StatusLines.defaultDefinition
    definition.format = "$context"
    definition.context.format = "$gauge $percentage%"
    return definition
  }

  private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
    VStack(alignment: .leading, spacing: editorStyle.spacing.s) {
      Text(title).font(editorTheme.font(for: .ui, style: .headline))
      content()
    }
  }
}
