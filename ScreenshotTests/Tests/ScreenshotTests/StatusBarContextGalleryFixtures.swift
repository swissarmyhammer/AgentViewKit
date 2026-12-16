@testable import AgentViewKit
import AgentViewKitTestSupport
import EditorStyle
import EditorTheme
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI

/// The fixtures of the "Status Bar – Context" image: the accessory row of
/// the composer with its context item at 0%, 45% and 85%, beside the mic and
/// the Send button, in the `default` bar (the gauge and the percentage) and
/// in the `minimal` bar (the round gauge) (Testudo D228).
enum StatusBarContextGalleryFixtures {
  /// The size of the image.
  static let size = CGSize(width: 520, height: 320)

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

/// The captions and the accessory rows of the image.
private struct StatusBarContextGallery: View {
  @Environment(\.editorStyle) private var editorStyle
  @Environment(\.editorTheme) private var editorTheme

  var body: some View {
    let fixtures = StatusBarContextGalleryFixtures.self
    VStack(alignment: .leading, spacing: editorStyle.spacing.l) {
      ForEach(fixtures.percentages, id: \.self) { percentage in
        let session = fixtures.session(percentage: percentage)
        let title = percentage == 0 ? "No usage update yet (0%)" : "\(percentage)% of the context window"
        section("\(title): default, minimal") {
          VStack(alignment: .leading, spacing: editorStyle.spacing.s) {
            // The real accessory row of the composer of each bar preset: the
            // context item, the mic and the Send button, so the heights
            // compare.
            ForEach(StatusBars.builtin, id: \.name) { bar in
              DefaultPromptAccessory()
                .environment(\.sessionModel, session)
                .environment(\.promptText, .constant(AttributedString()))
                .environment(\.promptSubmitAction, PromptSubmitAction(isEnabled: true) {})
                .statusBar(bar)
            }
          }
        }
      }
    }
    .padding(editorStyle.tile.margin)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
  }

  private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
    VStack(alignment: .leading, spacing: editorStyle.spacing.s) {
      Text(title).font(editorTheme.font(for: .ui, style: .headline))
      content()
    }
  }
}
