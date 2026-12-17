@testable import AgentViewKit
import AgentViewKitTestSupport
import EditorInspector
import EditorSwiftUI
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI

/// The fixtures and the views of the places of ``PathPlace`` that are more
/// than a view of a path: the inspector rows, the session list and the
/// session Trash of a connection, and the status line (^bqg3xe1, ^p5ndywv,
/// ^q6xm74h).
///
/// A place with a connection opens one scripted agent for its path in its
/// `prepare` closure. The view reads the connection from here. The caller
/// closes each one with ``closeAll()``. `ScreenshotTests/Tests/ScreenshotTests`
/// holds a symlink to this file, as it does to ``PathPlace``.
@MainActor
enum PathPlaceFixtures {
  /// The width of the smallest inspector column of the app, in points: the
  /// smallest width of the inspector area of the window of TestudoApp
  /// (`ColumnLimits.inspectorMinimum`, `State/WindowLayout.swift`).
  nonisolated static let inspectorColumnWidth: CGFloat = 220

  /// The id of the session of the session list row.
  static let listedSessionID = "place-listed-session"

  /// The id of the trashed session of the Trash row.
  static let trashedSessionID = "place-trashed-session"

  /// The scripted agents of the places that have a connection, by place.
  private static var sessions: [String: ScriptedSession] = [:]

  /// Keeps `session` for `place`, and closes the one that the place had.
  private static func install(_ session: ScriptedSession, for place: String) {
    sessions.removeValue(forKey: place)?.close()
    sessions[place] = session
  }

  /// Closes the connection of each place.
  static func closeAll() {
    for session in sessions.values { session.close() }
    sessions.removeAll()
  }

  /// The connection of a place, or `nil` before its `prepare`.
  private static func connection(of place: String) -> ConnectionModel? {
    sessions[place]?.connection
  }

  // MARK: - The session list and the Trash

  /// Opens an agent that lists one session in `folder`, and loads the list,
  /// so the first render of the list has its row.
  ///
  /// - Parameter folder: The working directory of the listed session.
  static func prepareSessionList(folder: String) async throws {
    let page = #"{"sessions": [{"sessionId": "\#(listedSessionID)", "cwd": "\#(folder)", "title": "Fix the build"}]}"#
    let session = try await ScriptedSession.open { $0.results["session/list"] = page }
    install(session, for: "session-list-row")
    try await session.connection.refreshSessions(cwd: nil)
  }

  /// The session list of the agent of ``prepareSessionList(folder:)``.
  static var sessionList: AnyView {
    guard let connection = connection(of: "session-list-row") else { return AnyView(EmptyView()) }
    return AnyView(SessionListView(connection: connection, onOpen: { _ in }))
  }

  /// Opens an agent that serves the Trash with one trashed session in
  /// `folder`, and loads the Trash.
  ///
  /// - Parameter folder: The working directory of the trashed session.
  static func prepareSessionTrash(folder: String) async throws {
    let page = #"""
      {"sessions": [{"sessionId": "\#(trashedSessionID)", "cwd": "\#(folder)", "title": "Fix the build",
        "_meta": {"sah": {"trashed": {"at": "2026-12-01T10:00:00Z"}}}}]}
      """#
    let session = try await ScriptedSession.open { agent in
      agent.results["initialize"] = SessionTrashFixtures.initializeResult
      agent.results["session/list"] = page
    }
    install(session, for: "session-trash-row")
    try await session.connection.refreshTrashedSessions(cwd: nil)
  }

  /// The Trash of the agent of ``prepareSessionTrash(folder:)``.
  static var sessionTrash: AnyView {
    guard let connection = connection(of: "session-trash-row") else { return AnyView(EmptyView()) }
    return AnyView(SessionTrashView(connection: connection, onError: { _ in }))
  }

  // MARK: - The inspector rows

  /// The inspector of a client model, with the names of its rows, as the
  /// host of an inspector shows it.
  ///
  /// - Parameters:
  ///   - model: The model.
  ///   - iconProbe: A probe that reads the icon hook the inspector has, or
  ///     `nil`.
  /// - Returns: The inspector.
  static func inspector<Model: InspectableClientModel>(
    of model: Model, iconProbe: ChipIconProbe? = nil
  ) -> AnyView {
    AnyView(
      InspectorView(InspectedClientModel(model)).inspectorFieldLabels(.visible)
        .background { if let iconProbe { ChipIconProbeView(probe: iconProbe) } }
        .agentFileTypeIcons())
  }

  /// The identifier of the first chip of the paths row `group`.`field` of
  /// the inspector of `model`.
  ///
  /// - Parameters:
  ///   - model: The model.
  ///   - group: The group part of the row, such as `session`.
  ///   - field: The field part of the row, such as `working-directory`.
  /// - Returns: The identifier of the chip.
  static func inspectorChipIdentifier<Model: InspectableClientModel>(
    of model: Model, group: String, field: String
  ) -> String {
    let object = InspectedClientModel(model)
    let view = InspectedClientModel<Model>.inspection.id
    let row = InspectorScheme.rowIdentifier(
      view: view, object: InspectorScheme.objectID(of: object, key: view), group: group, field: field)
    return InspectorScheme.pathIdentifier(at: 0, inRow: row)
  }

  /// The value of the chip of a folder in an inspector row: the path of the
  /// folder URL of the row (``InspectionPath/folder(_:)``) in the one form of
  /// every chip: with no trailing slash, except the root, which stays `/`.
  /// EditorKit prints a file URL so (`FieldText.describe`), and whether a
  /// path is a folder is its kind, never a slash.
  static func folderValue(_ path: String) -> String {
    folderValue(AbsolutePath(rawValue: path))
  }

  /// The value of the chip of a folder in an inspector row, for a path of the
  /// model; `nil` is the root.
  static func folderValue(_ path: AbsolutePath?) -> String {
    let shown = InspectionPath.folder(path).path(percentEncoded: false)
    return shown.count > 1 && shown.hasSuffix("/") ? String(shown.dropLast()) : shown
  }

  /// The session whose working directory is `folder`.
  static func session(in folder: String) -> SessionModel {
    SessionModel.preview(cwd: AbsolutePath(rawValue: folder))
  }

  /// The terminal of a transcript whose working directory is `folder`.
  static func terminal(in folder: String) -> TerminalEntry? {
    let session = SessionModel.preview(transcript: [
      .update(
        .terminalUpdate(
          TerminalUpdate(
            terminalId: TerminalId(rawValue: "place-inspected-terminal"), command: .value("swift test"),
            cwd: .value(AbsolutePath(rawValue: folder)))))
    ])
    return PreviewFixtures.firstEntry(in: session, as: TerminalEntry.self)
  }

  /// The tool call of a transcript whose one location is `file`.
  static func toolCall(at file: String) -> ToolCallEntry? {
    let call = ToolCallUpdate(
      toolCallId: ToolCallId(rawValue: "place-inspected-call"), kind: .value(.read),
      locations: .value([ToolCallLocation(path: AbsolutePath(rawValue: file))]), title: .value("Read the file"))
    let session = SessionModel.preview(transcript: [.update(.toolCallUpdate(call))])
    return PreviewFixtures.firstEntry(in: session, as: ToolCallEntry.self)
  }

  // MARK: - The status line

  /// The header of a thread whose status line is the `directory` module
  /// alone, for a session in `folder`.
  ///
  /// - Parameter folder: The working directory of the session.
  /// - Returns: The header.
  static func directoryHeader(folder: String) -> AnyView {
    var definition = StatusLines.defaultDefinition
    if let format = try? StatusLineFormat(parsing: "$directory") { definition.format = format }
    return AnyView(
      ThreadStatusHeader(
        session: .preview(cwd: AbsolutePath(rawValue: folder)), connection: .preview(), sessionTitle: "Review",
        contextMenuPath: nil, select: { _ in }
      )
      .statusLine(definition))
  }
}

/// The icon hook that a view of the tree of an inspector sees in its
/// environment (`\.pathChipIcon`), which the test reads.
@MainActor final class ChipIconProbe {
  /// The hook, or `nil` when no modifier set it.
  var provider: PathChip.IconProvider?
}

/// Reads `\.pathChipIcon` into a ``ChipIconProbe``. It stands behind the
/// inspector and inside the modifiers around it, so it has the environment
/// that those modifiers give to the chips of the inspector.
private struct ChipIconProbeView: View {
  let probe: ChipIconProbe

  @Environment(\.pathChipIcon) private var provider

  var body: some View {
    Color.clear.onAppear { probe.provider = provider }
  }
}
