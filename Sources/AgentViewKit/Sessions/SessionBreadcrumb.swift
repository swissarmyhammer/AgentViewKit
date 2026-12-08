import EditorStyle
import EditorSwiftUI
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI

/// The crumbs of the sessions after the agent in the header: one crumb for
/// each session on the path from the root to the shown session, in an
/// EditorKit `EditorBreadcrumbBar`, and the menu of the children of the shown
/// session after it.
///
/// Each crumb opens a menu with the siblings at its level: the sessions with
/// the same parent. Each choice shows the title, the work state and the count
/// of the open questions. A crumb shows the warning mark when
/// `needsAttention` is true, so a question of a session deep in the tree
/// shows on each crumb above it, and VoiceOver speaks the mark as the value
/// of the crumb. A choice gives the id of the session to the host through
/// `select`; the view keeps no state of the choice.
///
/// When the host gives a title, the first crumb shows it in place of the
/// title of its session, such as the title of a tab (D142).
///
/// The bar owns the layout of the path: with less room it hides the oldest
/// ancestors in a leading "…" crumb, and a last crumb that still lacks room
/// collapses into it too, so no title is cut or wrapped. Each crumb is one accessibility
/// element and a jump target at `FocusSegment.editorBreadcrumb(id:)`, whose
/// id is the id of its session. The bar is the scope of the session path
/// (``AgentKeyScope/sessionPath``), so in an agent command scope the keys of
/// Go to Parent, Open Child and the siblings bind around the crumbs
/// (``AgentKeymap``). The scope is no jump target and no nav stop, so the
/// crumbs stay the targets.
struct SessionBreadcrumb: View {
  /// The accessibility identifier of the crumb of a session: the identifier
  /// that the bar gives the crumb whose id is the id of the session.
  ///
  /// - Parameter id: The id of the session.
  /// - Returns: The identifier, `breadcrumb-<sessionId>`.
  static func crumbIdentifier(for id: SessionId) -> String {
    EditorBreadcrumbBar.accessibilityIdentifier(ofCrumb: id.rawValue)
  }

  /// The accessibility identifier of the bar of the crumbs, whose label
  /// speaks the whole path.
  static let barIdentifier = "session-breadcrumb"

  /// The accessibility identifier of the dropdown of the children of the
  /// shown session.
  static let childrenIdentifier = "session-crumb-children"

  /// The sessions from the root to the shown session.
  let path: [SessionModel]

  /// The title that the host gives to the first crumb, or `nil` for the
  /// title of its session.
  let rootTitle: String?

  /// The shown session: the last session of ``path``.
  private var shown: SessionModel? { path.last }

  /// Called with the id of the session that the user chooses.
  let select: (SessionId) -> Void

  @Environment(\.locale) private var locale

  var body: some View {
    separator
    EditorBreadcrumbBar(path.map(crumb))
      .accessibilityIdentifier(Self.barIdentifier)
      // The bar is the scope of the keys of the session tree: Go to Parent,
      // Open Child and the siblings (`AgentKeymap`). It is no nav stop, so
      // the crumbs stay the targets.
      .agentKeyScope(.sessionPath)
    if let shown, shown.children.contains(where: { !$0.isClosed }) {
      separator
      childrenDropdown(of: shown)
    }
  }

  /// The separator before the bar and before the children menu: the
  /// disclosure symbol that the bar puts between two crumbs, decorative and
  /// hidden from accessibility.
  private var separator: some View {
    EditorSymbolImage(.action(.disclosure))
      .imageScale(.small)
      .accessibilityHidden(true)
  }

  /// The title of the crumb of a session: the title of the host for the
  /// first crumb, and the title of the session for the others.
  private func title(of session: SessionModel) -> String {
    Self.title(of: session, in: path, rootTitle: rootTitle)
  }

  /// The title of the crumb of a session of a path.
  ///
  /// - Parameters:
  ///   - session: The session of the crumb.
  ///   - path: The sessions from the root to the shown session.
  ///   - rootTitle: The title that the host gives to the first crumb, or
  ///     `nil`.
  /// - Returns: The host title for the first crumb, when there is one, and
  ///   the display title of the session otherwise.
  static func title(of session: SessionModel, in path: [SessionModel], rootTitle: String?) -> String {
    guard let rootTitle, session.sessionId == path.first?.sessionId else { return session.displayTitle }
    return rootTitle
  }

  /// The crumb of a session: its title, the warning mark when it needs the
  /// user, and the menu of its siblings.
  ///
  /// - Parameter session: The session of the crumb.
  /// - Returns: The crumb, whose id is the id of the session.
  private func crumb(_ session: SessionModel) -> EditorBreadcrumb {
    EditorBreadcrumb(id: session.sessionId.rawValue, title: title(of: session), mark: Self.attentionMark(of: session)) {
      choiceRows(session.siblingsIncludingSelf, current: session.sessionId)
    }
  }

  /// The mark of the crumb of a session: the warning when the session, or a
  /// session below it, needs the user, which VoiceOver speaks as
  /// `SessionStateText.needsAttention`.
  ///
  /// - Parameter session: The session of the crumb.
  /// - Returns: The warning mark, or `nil` when the session needs nothing.
  static func attentionMark(of session: SessionModel) -> EditorBreadcrumbMark? {
    attentionSymbol(needsAttention: session.needsAttention).map {
      .symbol($0, label: SessionStateText.needsAttention)
    }
  }

  /// The one rule of the warning of the breadcrumb: a session that needs the
  /// user shows the warning symbol, and a session that needs nothing shows
  /// no symbol. The crumb, the choice of a menu and the children menu use it.
  ///
  /// - Parameter needsAttention: Whether the session, or a session below
  ///   it, needs the user.
  /// - Returns: The warning symbol, or `nil` when the session needs nothing.
  static func attentionSymbol(needsAttention: Bool) -> EditorSymbol? {
    needsAttention ? .severity(.warning) : nil
  }

  /// The rows of a menu: a choice for each session entry, then the note of
  /// the entries that the menu does not list.
  ///
  /// - Parameters:
  ///   - choices: The sessions to choose from.
  ///   - current: The id of the shown session, or `nil`.
  ///   - more: The number of the entries that the menu does not list.
  @ViewBuilder
  private func choiceRows(_ choices: [SessionPathEntry], current: SessionId?, more: Int = 0) -> some View {
    ForEach(choices) { entry in
      Self.choice(entry, isCurrent: entry.sessionId == current, locale: locale, select: select)
    }
    if more > 0 {
      Text(String(localized: "\(more) more. Use Jump to Session to search.", bundle: .module))
    }
  }

  /// One choice of a menu: an EditorKit `EditorMenuItem`. The choice of the
  /// shown session shows the system check mark of the menu. The other
  /// choices show no mark, as each macOS menu does.
  ///
  /// - Parameters:
  ///   - entry: The session of the choice.
  ///   - isCurrent: Whether the choice is the shown session.
  ///   - locale: The locale of the label of the choice.
  ///   - select: Called with the id of the session when the user chooses it.
  /// - Returns: The row of the menu.
  static func choice(
    _ entry: SessionPathEntry, isCurrent: Bool, locale: Locale, select: @escaping (SessionId) -> Void
  ) -> some View {
    EditorMenuItem(
      SessionStateText.choiceLabel(for: entry, locale: locale), symbol: mark(of: entry), isSelected: isCurrent
    ) {
      select(entry.sessionId)
    }
    .accessibilityAddTraits(isCurrent ? .isSelected : [])
  }

  /// The menu of the children of the shown session, after the bar: an
  /// EditorKit `EditorMenuButton`, which hides its caption and keeps its
  /// symbol when squeezed. The symbol is the warning mark when a child needs
  /// the user.
  private func childrenDropdown(of session: SessionModel) -> some View {
    let entries = session.children.filter { !$0.isClosed }.map(\.pathEntry)
    let split = ChildrenMenu.split(entries)
    let attention = entries.contains(where: \.needsAttention)
    return EditorMenuButton(
      String(localized: "Children (\(entries.count))", bundle: .module),
      systemImage: Self.attentionSymbol(needsAttention: attention)?.systemImage ?? AgentSymbol.childSession
    ) {
      choiceRows(split.listed, current: nil, more: split.more)
    }
    .accessibilityLabel(
      attention
        ? String(localized: "Children, \(entries.count), one needs your attention", bundle: .module)
        : String(localized: "Children, \(entries.count)", bundle: .module)
    )
    .accessibilityIdentifier(Self.childrenIdentifier)
  }

  /// The symbol of a choice: a warning for a session that needs the user,
  /// and no symbol for the others. The check mark of the shown session is
  /// the system mark of the menu, not a symbol. The text of the choice tells
  /// the same, so the symbol is not the only sign.
  ///
  /// - Parameter entry: The choice.
  /// - Returns: The warning symbol, or `nil` when the session needs nothing.
  static func mark(of entry: SessionPathEntry) -> EditorSymbol? {
    attentionSymbol(needsAttention: entry.needsAttention)
  }
}
