import EditorCommands
import EditorCommandsUI
import EditorStyle
import EditorSwiftUI
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI

/// The quick-open list of Jump to Session: the descendants and the ancestors
/// of the shown session, filtered by name, each with its path, such as
/// "Agent › Reviewer › Linter".
///
/// The filter field is a kit one-line field (``AgentOneLineField``), the
/// EditorKit `SingleLineField`. A commit of the field only keeps its text.
///
/// The list reads the path entries that the model gives (``SessionModel``
/// `ancestors` and `descendants`) and keeps no copy of the tree. The field
/// filters as the user types. The list shows each entry at any level of the
/// tree.
///
/// The list has its own command scope (``segment``), and registers its
/// commands there (``SessionJumpListCommands``): Go to Session
/// (`agent.jumpToSession`), the default action of the list, Close Jump List
/// (`edit.cancel`), and the `nav.*` commands of EditorKit, with the list as
/// their layer. Return and Command-Return in the filter field run Go to
/// Session, which shows the selected row, or the first entry that matches. A
/// press of a row runs Go to Session with the session of the row
/// (``SessionJumpRow``). The first Esc in the filter field is Cancel Edit,
/// which moves the focus out of the field to the list (`nav.drillOut`). Esc
/// with no edit runs Close Jump List, which runs `close`. The arrow keys
/// move the focus from row to row. The
/// keys need the key router of EditorKit (`.commandKeyRouting()`) in the
/// window of the list, such as on the content of a sheet. When no ancestor
/// installs a command system, the list uses a system of its own, so a press
/// of a row still runs Go to Session.
///
/// The rows stand in EditorKit's `EditorSelectionList`, not in a SwiftUI
/// `List`: the native table of a `List` draws its own focus ring and its own
/// selection fill (EditorKit style.md, "Controls"). The selection of the
/// list follows the focus of the rows, and a press of a row chooses its
/// session.
struct SessionJumpList: View {
  /// The accessibility identifier of the filter field.
  static let fieldIdentifier = "session-jump-field"

  /// The accessibility identifier of the row of a session.
  ///
  /// - Parameter id: The id of the session.
  /// - Returns: The identifier.
  static func rowIdentifier(for id: SessionId) -> String { "session-jump-row-" + id.rawValue }

  /// The least width of the list.
  static let minimumWidth: CGFloat = 360

  /// The least height of the list.
  static let minimumHeight: CGFloat = 240

  /// The kind of the scope segment of each row of the selection list.
  static let rowKind = "sessionJumpRow"

  /// The segment of the command scope of the list.
  static let segment = FocusSegment(kind: "sessionJumpList")

  /// The name of the agent, the first name of each path, or `nil`.
  let agent: String?

  /// The entries to choose from.
  let entries: [SessionPathEntry]

  /// The close action of the host, or `nil`. Close Jump List runs it.
  let close: (() -> Void)?

  /// Called with the id of the chosen session. Go to Session runs it.
  let choose: (SessionId) -> Void

  /// The model of the text of the filter field.
  @State private var query = OwnModelSlot(editable: true)

  /// The id of the row that holds the selection of the list, or `nil`.
  /// Return in the filter field chooses this row when the list shows it
  /// (``returnChoice(selection:shown:)``).
  @State private var selection: SessionId?

  /// The target of the commands of the list.
  @State private var target = SessionJumpListTarget()

  /// The system that the list uses when no ancestor installs one.
  @State private var standaloneSystem = CommandSystem()

  @Environment(\.commandSystem) private var ambientSystem
  @Environment(\.commandScopePath) private var parentPath
  @Environment(\.editorStyle) private var editorStyle
  @Environment(\.locale) private var locale

  /// Makes the list of `entries`.
  ///
  /// - Parameters:
  ///   - agent: The name of the agent, the first name of each path, or `nil`.
  ///   - entries: The entries to choose from.
  ///   - close: The close action of the host, or `nil` for a list that does
  ///     not close. The default is `nil`.
  ///   - choose: Called with the id of the chosen session.
  init(
    agent: String?, entries: [SessionPathEntry], close: (() -> Void)? = nil,
    choose: @escaping (SessionId) -> Void
  ) {
    self.agent = agent
    self.entries = entries
    self.close = close
    self.choose = choose
  }

  /// The text of the path of an entry: the agent, then the titles of the
  /// path, joined by the visible path pattern of the catalog
  /// (``ChainText/visiblePath(_:locale:)``).
  ///
  /// - Parameters:
  ///   - entry: The path entry.
  ///   - agent: The name of the agent, or `nil`.
  ///   - locale: The locale of the text.
  /// - Returns: Text such as "Agent › Reviewer › Linter".
  static func pathText(of entry: SessionPathEntry, agent: String?, locale: Locale = .autoupdatingCurrent) -> String {
    ChainText.visiblePath((agent.map { [$0] } ?? []) + entry.path, locale: locale)
  }

  /// The entries that match a query.
  ///
  /// Each word of the query must be in the path of the entry. The comparison
  /// ignores case. A blank query matches each entry.
  ///
  /// - Parameters:
  ///   - entries: The entries to filter.
  ///   - query: The text of the filter field.
  ///   - agent: The name of the agent, the first name of each shown path.
  ///   - locale: The locale of the shown paths.
  /// - Returns: The matching entries, in their order.
  static func filter(
    _ entries: [SessionPathEntry], query: String, agent: String? = nil, locale: Locale = .autoupdatingCurrent
  ) -> [SessionPathEntry] {
    let words = query.lowercased().split(whereSeparator: \.isWhitespace)
    guard !words.isEmpty else { return entries }
    return entries.filter { entry in
      let path = pathText(of: entry, agent: agent, locale: locale).lowercased()
      return words.allSatisfy { path.contains($0) }
    }
  }

  /// The session that Return in the filter field chooses: the selected row
  /// when the list shows it, else the first shown row.
  ///
  /// A row that the filter hides cannot be chosen, so a selection that the
  /// filter hides gives the first shown row.
  ///
  /// - Parameters:
  ///   - selection: The id of the selected row of the list, or `nil`.
  ///   - shown: The entries that the list shows, in their order.
  /// - Returns: The id of the chosen session, or `nil` when the list is empty.
  static func returnChoice(selection: SessionId?, shown: [SessionPathEntry]) -> SessionId? {
    if let selection, shown.contains(where: { $0.sessionId == selection }) {
      return selection
    }
    return shown.first?.sessionId
  }

  var body: some View {
    let shown = Self.filter(entries, query: queryModel.text, agent: agent, locale: locale)
    let system = ambientSystem ?? standaloneSystem
    VStack(alignment: .leading, spacing: editorStyle.spacing.s) {
      AgentOneLineField(
        model: queryModel, identifier: Self.fieldIdentifier,
        placeholder: String(localized: "Jump to session", bundle: .module))
      EditorSelectionList(shown, selection: $selection, rowKind: Self.rowKind) { entry in
        SessionJumpRow(entry: entry, agent: agent)
      }
    }
    .withoutSystemFocusEffect()
    .padding(editorStyle.spacing.m)
    .frame(minWidth: Self.minimumWidth, minHeight: Self.minimumHeight)
    .background(
      AgentScopeAnchor(
        target: target, system: system, path: parentPath?.appending(Self.segment) ?? .root(Self.segment),
        unregister: { [target] path, registry in
          SessionJumpListCommands.deregister(target, at: path, from: &registry)
        },
        write: { [entries, selection, close, choose, system] target, _ in
          target.useNavigation(of: system)
          target.entries = entries
          target.shown = shown
          target.selection = selection
          target.close = close
          target.choose = choose
        },
        register: SessionJumpListCommands.register(_:at:into:))
    )
    .commandScope(segment: Self.segment)
    .commandSystem(system)
  }

  /// The model of the text of the filter field. The first read makes an
  /// empty model.
  private var queryModel: EditorModel {
    query.model(text: "")
  }
}

/// The row of one session of a ``SessionJumpList``: the path of the session
/// and its state, in EditorKit's `EditorPlainButton`. A press runs Go to
/// Session (`agent.jumpToSession`) with the session of the row, at the scope
/// of the row: the command that Return in the filter field runs with no
/// payload.
struct SessionJumpRow: View {
  /// The path entry of the session.
  let entry: SessionPathEntry

  /// The name of the agent, the first name of the path, or `nil`.
  let agent: String?

  @Environment(\.commandSystem) private var system
  @Environment(\.commandScopePath) private var scopePath
  @Environment(\.locale) private var locale

  var body: some View {
    let path = SessionJumpList.pathText(of: entry, agent: agent, locale: locale)
    EditorPlainButton(path) {
      _ = AgentCommandDispatch.perform(
        SessionJumpListVerb.goToSession.id, in: system, at: scopePath,
        payload: AgentCommandPayload.session(entry.sessionId))
    } label: {
      VStack(alignment: .leading) {
        Text(path)
        Text(SessionStateText.choiceLabel(for: entry, locale: locale))
          .font(.caption)
          .foregroundStyle(.secondary)
      }
    }
    .accessibilityIdentifier(SessionJumpList.rowIdentifier(for: entry.sessionId))
  }
}
