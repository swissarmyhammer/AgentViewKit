import EditorStyle
import EditorTheme
import FoundationModelsACPClient
import SwiftUI

/// The items of the status bar of the composer, in the accessory row of
/// ``DefaultPromptAccessory`` (Testudo ^1c29x01, D228).
///
/// The view renders the ``StatusLineDefinition`` of
/// ``SwiftUI/EnvironmentValues/statusBarDefinition`` with the data of the
/// session, as the status line does. Each module of the rendered bar is one
/// item on its own capsule glass, with the text and the span views of the
/// status line (``StatusLinePieceText``). The literal text of the format
/// shows no item, and a module with no value shows no item. The empty gauge
/// of the `context` module before the first `usage` update is a value, so
/// its item shows. With no item, the view shows nothing. An item is not a button and has no help text
/// (D193 (f)).
///
/// Each item is one accessibility element with the identifier
/// ``identifier(for:)``.
struct StatusBarItems: View {
  /// The start of the accessibility identifier of each item.
  static let identifierPrefix = "agent-status-bar-"

  /// The session.
  let session: SessionModel

  @Environment(\.statusBarDefinition) private var definition
  @Environment(\.connectionModel) private var connection
  @Environment(\.statusLineHomeFolder) private var homeFolder
  @Environment(\.editorTheme) private var editorTheme
  @Environment(\.editorStyle) private var editorStyle

  /// The folder data of the bar. The bar reads the folder only when its
  /// format shows a module that needs it.
  @State private var model = StatusLineModel()

  /// The accessibility identifier of the item of a module.
  ///
  /// - Parameter module: The module.
  /// - Returns: `agent-status-bar-<module>`.
  static func identifier(for module: StatusLineModuleID) -> String {
    identifierPrefix + module.rawValue
  }

  /// The items of a rendered bar: each part of a module, in order.
  ///
  /// - Parameter rendering: The rendered bar.
  /// - Returns: The parts with a module. The literal text of the format is
  ///   no item.
  static func items(of rendering: StatusLineRendering) -> [StatusLinePiece] {
    rendering.pieces.filter { $0.module != nil }
  }

  var body: some View {
    let input = StatusLineView.input(
      session: session, connection: connection, sessionTitle: nil, model: model, homeFolder: homeFolder)
    StatusLineClock(definition: definition, date: input.date) { date in
      HStack(spacing: editorStyle.spacing.s) {
        ForEach(Array(Self.items(of: render(input, at: date)).enumerated()), id: \.offset) { _, piece in
          item(piece)
        }
      }
    }
    .followsStatusLineFolder(of: session, model: model, definition: definition)
  }

  /// The bar at a time.
  ///
  /// - Parameters:
  ///   - input: The data of the bar.
  ///   - date: The time of the `time` module.
  /// - Returns: The rendered bar.
  private func render(_ input: StatusLineInput, at date: Date) -> StatusLineRendering {
    var input = input
    input.date = date
    return StatusLineRenderer.render(definition, input: input)
  }

  /// One item of the bar: the runs of a module on capsule glass, in the
  /// text style of the status line.
  ///
  /// - Parameter piece: The part of the module.
  /// - Returns: The item.
  @ViewBuilder
  private func item(_ piece: StatusLinePiece) -> some View {
    if let module = piece.module {
      StatusLinePieceText(piece: piece)
        .font(editorTheme.font(for: .ui, style: StatusLineContent.textStyle))
        .lineLimit(1)
        .padding(.horizontal, editorStyle.spacing.m)
        .padding(.vertical, editorStyle.spacing.xs)
        .capsuleGlass()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(Self.identifier(for: module))
    }
  }
}
