import AppKit
import EditorStyle
import EditorSwiftUI
import EditorTheme
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI

/// The theme metrics of the chrome rules: the spacing tokens of the style,
/// and the sizes of the one-line chrome views of the rows.
///
/// A chrome view of one line, such as a header text, a toolbar button or a
/// symbol, has the same size in each row and at each width. ``probe(theme:)``
/// lays out each one a single time on the main actor, so the chrome rules
/// need no view.
nonisolated public struct TranscriptRowMetrics: Hashable, Sendable {
  /// One chrome view of one line.
  enum Atom: Hashable, Sendable {
    /// The header line of a message (``MessageHeaderLine``).
    case messageHeader

    /// The row of the message actions in the footer of a message
    /// (``MessageActions``, card ^grwk69d).
    case messageActions

    /// A header line with a title of one line (``RowHeader``).
    case rowHeader

    /// A header line with a title of one line in an EditorKit plain button,
    /// such as the header of a tool call that can expand.
    case buttonRowHeader

    /// The file chip of a diff.
    case pathChip

    /// The time line below a row (``EntryTimingLine``): the height is the
    /// same in each row at a text size.
    case timeLine
  }

  /// The extra-small spacing token.
  let spacingXS: CGFloat

  /// The small spacing token.
  let spacingS: CGFloat

  /// The medium spacing token.
  let spacingM: CGFloat

  /// The large spacing token.
  let spacingL: CGFloat

  /// The padding of a content tile.
  let tilePadding: CGFloat

  /// The gap between the parts of a content tile.
  let tileGap: CGFloat

  /// The width of the symbol column.
  let symbolColumnWidth: CGFloat

  /// The space between two views of a stack with no spacing.
  let stackSpacing: CGFloat

  /// The size of each chrome view.
  let sizes: [Atom: CGSize]

  /// The height of a chrome view, or `nil` when the probe did not lay it out.
  ///
  /// - Parameter atom: The chrome view.
  /// - Returns: The height.
  func height(_ atom: Atom) -> CGFloat? {
    sizes[atom]?.height
  }

  /// The width of a chrome view, or `nil` when the probe did not lay it out.
  ///
  /// - Parameter atom: The chrome view.
  /// - Returns: The width.
  func width(_ atom: Atom) -> CGFloat? {
    sizes[atom]?.width
  }

  /// Lays out each chrome view of the rows one time, and reads its size.
  ///
  /// - Parameter theme: The theme of the rows, or `nil` for the environment
  ///   with no theme.
  /// - Returns: The metrics.
  @MainActor public static func probe(theme: (any Theme)? = nil) -> TranscriptRowMetrics {
    let probe = TranscriptRowProbe(theme: theme)
    let style = probe.environment.editorStyle
    return TranscriptRowMetrics(
      spacingXS: style.spacing.xs, spacingS: style.spacing.s, spacingM: style.spacing.m,
      spacingL: style.spacing.l, tilePadding: style.tile.padding, tileGap: style.tile.gap,
      symbolColumnWidth: style.symbolColumnWidth, stackSpacing: probe.stackSpacing(),
      sizes: probe.sizes())
  }
}

/// The names of the symbols that the chrome rules read.
@MainActor enum TranscriptRowSymbols {
  /// The symbol of a tool kind.
  ///
  /// - Parameter kind: The kind.
  /// - Returns: The symbol name.
  static func tool(_ kind: ToolKind) -> String {
    EditorSymbol.tool(.init(kind)).systemImage
  }

  /// The symbol of a tool call status.
  ///
  /// - Parameter status: The status.
  /// - Returns: The symbol name.
  static func status(_ status: ToolCallStatus) -> String {
    EditorStatus(status).systemImage
  }

  /// The symbol of a plan entry status.
  ///
  /// - Parameter status: The status.
  /// - Returns: The symbol name.
  static func planStatus(_ status: PlanEntryStatus) -> String {
    EditorStatus(status).systemImage
  }
}

/// Lays out the chrome views of the rows in the environment of a theme.
@MainActor private struct TranscriptRowProbe {
  /// A text of one line.
  static let sample = "Ag"

  /// The title of a probe button.
  static let buttonTitle = "Probe"

  /// A row of message actions with each button, enabled.
  static var actionsLook: MessageActionsLook {
    MessageActionsLook(
      buttons: MessageActions.Action.allCases.map { action in
        MessageActionsLook.Button(title: action.title, systemImage: action.systemImage, isEnabled: true)
      })
  }

  /// The theme, or `nil` for the environment with no theme.
  let theme: (any Theme)?

  /// The environment of the probe.
  var environment: EnvironmentValues {
    var values = EnvironmentValues()
    if let theme {
      values.editorTheme = theme
    }
    return values
  }

  /// The size of a view in the environment of the theme.
  ///
  /// - Parameter view: The view.
  /// - Returns: The size.
  func size(of view: some View) -> CGSize {
    NSHostingView(rootView: themed(view)).fittingSize
  }

  /// The view in the environment of the theme.
  ///
  /// - Parameter view: The view.
  /// - Returns: The view with the theme.
  @ViewBuilder private func themed(_ view: some View) -> some View {
    if let theme {
      view.environment(\.editorTheme, theme)
    } else {
      view
    }
  }

  /// The space that a stack with no spacing puts between two views.
  func stackSpacing() -> CGFloat {
    let one = size(of: VStack { Color.clear.frame(height: 1) }).height
    let two = size(of: VStack { Color.clear.frame(height: 1); Color.clear.frame(height: 1) }).height
    return two - one - one
  }

  /// The size of each chrome view.
  func sizes() -> [TranscriptRowMetrics.Atom: CGSize] {
    [
      .messageHeader: size(of: MessageHeaderLine(role: .assistant) {}),
      .messageActions: size(of: MessageActionsLookView(look: Self.actionsLook)),
      .rowHeader: size(of: header),
      .buttonRowHeader: size(of: EditorPlainButton(Self.buttonTitle, action: {}) { header }),
      .pathChip: size(of: PathChip(Self.sample, counts: PathChip.LineCounts(added: 1, removed: 1)) {}),
      .timeLine: size(of: EntryTimingLine(startedAt: Date(timeIntervalSince1970: 0), duration: nil, identifier: "")),
    ]
  }

  /// A header line with a title of one line.
  private var header: some View {
    RowHeader {
      EmptyView()
    } title: {
      RowTitle(Self.sample)
    }
  }
}
