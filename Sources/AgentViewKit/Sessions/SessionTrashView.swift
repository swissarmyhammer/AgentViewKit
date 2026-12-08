import AgentViewKitStyle
import EditorCommands
import EditorCommandsUI
import EditorStyle
import EditorSwiftUI
import EditorTheme
import Foundation
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI

/// One session in the Trash of the agent, as a row of the shared Trash list
/// (`TrashList` of `AgentViewKitStyle`).
///
/// The commands of the shared list read the items off the main actor, so the
/// type is `nonisolated`.
nonisolated struct SessionTrashItem: TrashListItem {
  /// The text before the session id in the identifier of a row.
  static let rowIdentifierPrefix = "session-trash-row-"

  /// The symbol of a row: the symbol of a conversation, as in the empty
  /// session list.
  static let symbol = EditorSymbol.action(.conversation)

  /// The id of the session.
  let id: String

  /// The title of the session, or ``SessionListView/untitledTitle``.
  let title: String

  /// The working directory of the session.
  let detail: String

  /// The time of the move to the Trash.
  let removedAt: Date

  /// The agent does not tell who moved a session to the Trash.
  var removedBy: String? { nil }

  /// The symbol of the row.
  var symbol: EditorSymbol { Self.symbol }

  /// The accessibility identifier of the row, such as
  /// `session-trash-row-s1`.
  var accessibilityIdentifier: String {
    AccessibilityIdentifier.make(prefix: Self.rowIdentifierPrefix, value: id)
  }

  /// Makes the row of a trashed session.
  ///
  /// When the agent sent no valid trash time, the row uses the time of the
  /// last activity of the session, and else the earliest date, so that the
  /// row is last in the list.
  ///
  /// - Parameter session: The trashed session of the model.
  init(_ session: TrashedSession) {
    id = session.id.rawValue
    title = SessionListView.title(of: session.info)
    detail = session.info.cwd.rawValue
    removedAt =
      session.trashedAt ?? session.info.updatedAt.flatMap(ISO8601Time.date(from:)) ?? .distantPast
  }
}

/// The Trash of the sessions of an agent: the shared Trash list of
/// AgentViewKit (`TrashList` of `AgentViewKitStyle`) over the Trash of a
/// connection model (`ConnectionModel.trashedSessions`).
///
/// The view loads the Trash when it shows, and when `canTrashSessions`
/// changes. The list shows the sessions newest first, with the title, the
/// working directory and the time of the move. It has Put Back, Delete
/// Immediately… and Empty Trash…, with the alerts of Finder: the list
/// registers those commands, with their keys, at the command scope of this
/// view. Put Back sends `_sah/session/putBack`. Empty Trash and Delete
/// Immediately send `_sah/session/emptyTrash`, which is the only call that
/// deletes a session for ever. After each call, the model loads its lists
/// again, so a session that the agent renamed on Put Back shows in the
/// session list with its new name.
///
/// The Trash is a list view in place of the session list (user decision,
/// 2026-12-08). A host shows the view when the user runs Show Trash
/// (`trash.show`): give ``SessionListView`` an `onShowTrash` action, and show
/// this view in place of the list. With an `onBack` action, the header of the
/// view has a Back button with the back symbol, and the host shows the list
/// again when the user presses it. The button has no key.
///
/// ```swift
/// SessionTrashView(connection: connection, onBack: { showsTrash = false }) { error in show(error) }
/// ```
public struct SessionTrashView: View {
  /// The segment kind of the command scope of the view.
  public static let scopeKind = "sessionTrash"

  /// The accessibility identifier of the Back button.
  public static let backIdentifier = "session-trash-back"

  /// The symbol of the Back button: the back action of EditorKit.
  static let backSymbol = EditorSymbol.action(.back)

  /// The connection model whose Trash the view shows.
  let connection: ConnectionModel

  /// The working directory that filters the trashed sessions, or `nil` for
  /// each trashed session of the agent.
  let cwd: AbsolutePath?

  /// Shows the session list again, or `nil` for no Back button.
  let onBack: (() -> Void)?

  /// Shows the error of an action or of a load that failed.
  let onError: @MainActor (any Error) -> Void

  /// The style that gives the space of the header.
  @Environment(\.editorStyle) private var editorStyle

  /// The theme that gives the font of the title.
  @Environment(\.editorTheme) private var editorTheme

  /// The ids of the selected rows.
  @State private var selection: Set<String> = []

  /// Makes the view of the Trash of the sessions of an agent.
  ///
  /// - Parameters:
  ///   - connection: The connection model whose Trash the view shows.
  ///   - cwd: The absolute path of the working directory that filters the
  ///     trashed sessions, or `nil` for each trashed session of the agent.
  ///   - onBack: Shows the session list again, or `nil` for no Back button.
  ///   - onError: Shows the error of an action or of a load that failed.
  public init(
    connection: ConnectionModel, cwd: AbsolutePath? = nil, onBack: (() -> Void)? = nil,
    onError: @escaping @MainActor (any Error) -> Void
  ) {
    self.connection = connection
    self.cwd = cwd
    self.onBack = onBack
    self.onError = onError
  }

  /// The segment of the command scope of the view of a connection model.
  ///
  /// - Parameter connection: The connection model.
  /// - Returns: The segment `sessionTrash:<id>`, with the identity of the
  ///   connection model as its id.
  public static func segment(for connection: ConnectionModel) -> FocusSegment {
    FocusSegment(kind: scopeKind, id: String(UInt(bitPattern: ObjectIdentifier(connection))))
  }

  public var body: some View {
    VStack(spacing: 0) {
      header
      TrashList(
        items: Self.items(of: connection), selection: $selection,
        actions: Self.actions(for: connection, onError: onError)
      )
    }
    .commandScope(segment: Self.segment(for: connection))
    .task(id: connection.canTrashSessions) { await refresh() }
  }

  /// The Back button and the title "Trash", as the header of the session
  /// list. The button shows its symbol alone, on the bordered style of a
  /// button on glass, and VoiceOver reads its title. It has no key.
  private var header: some View {
    ControlStack(.horizontal) {
      if let onBack {
        EditorButton(String(localized: "Back", bundle: .module), symbol: Self.backSymbol, look: .action, action: onBack)
          .accessibilityIdentifier(Self.backIdentifier)
      }
      Text("Trash", bundle: .module)
        .font(editorTheme.font(for: .ui, style: .headline))
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityAddTraits(.isHeader)
    }
    .editorButtonCaptions(.hidden)
    .editorButtonSurface(.glass)
    .padding(editorStyle.spacing.l)
  }

  /// The rows of the Trash of a connection model, in the order of the
  /// model. The list shows them newest first.
  ///
  /// - Parameter connection: The connection model.
  /// - Returns: One item for each trashed session.
  static func items(of connection: ConnectionModel) -> [SessionTrashItem] {
    connection.trashedSessions.map(SessionTrashItem.init)
  }

  /// The closures of the Trash list, which call the Trash of a connection
  /// model.
  ///
  /// - Parameters:
  ///   - connection: The connection model.
  ///   - onError: Shows the error of a call that failed.
  /// - Returns: The actions. Put Back sends one `_sah/session/putBack` for
  ///   each id, in list order. Empty Trash sends `_sah/session/emptyTrash`
  ///   with no ids. Delete Immediately sends it with the ids.
  static func actions(
    for connection: ConnectionModel, onError: @escaping @MainActor (any Error) -> Void
  ) -> TrashListActions {
    TrashListActions(
      putBack: { ids in
        for id in ids {
          try await connection.putBackSession(SessionId(rawValue: id))
        }
      },
      emptyTrash: { try await connection.emptyTrash() },
      deleteImmediately: { ids in try await connection.emptyTrash(ids.map(SessionId.init(rawValue:))) },
      onError: onError)
  }

  /// Loads the Trash when the agent serves it, and gives a failure to
  /// ``onError``. A load that stops because the view went is no failure.
  private func refresh() async {
    guard connection.canListSessions, connection.canTrashSessions else { return }
    do {
      try await connection.refreshTrashedSessions(cwd: cwd)
    } catch is CancellationError {
      return
    } catch {
      onError(error)
    }
  }
}
