@testable import AgentViewKit
import AgentViewKitTestSupport
import EditorInspector
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI

/// Each place of the kit that shows a path, as a table of the place and the
/// view that shows a path in it (^v7fsmy7).
///
/// The hosted test `PathPlacesHostedTests` walks the table, and the review
/// gallery shows each row in its "Paths" section. A place that shows a path
/// joins the table, so the rule of ``AgentPathChip`` holds for new views:
/// the path is the one chip, never free text; at a width that holds no name
/// the place shows the symbol alone, and the whole path is the accessibility
/// value and the tooltip. `ScreenshotTests/Tests/ScreenshotTests` holds a
/// symlink to this file, so that the two packages keep one copy.
@MainActor
struct PathPlace: Identifiable {
  /// A path that a place shows.
  struct Subject: Sendable {
    /// The accessibility identifier of the path in the place.
    let identifier: String

    /// The whole path, as the chip of the place has it as its value.
    let path: String

    /// The name of the last part of the path.
    var name: String { path.split(separator: "/").last.map(String.init) ?? path }
  }

  /// The name of the place, such as `tool-call-location`.
  let name: String

  /// Whether the place can show a folder.
  let showsFolders: Bool

  /// Whether the place can show a file. A place of a folder only, such as the
  /// working directory of a terminal, has `false`.
  var showsFiles = true

  /// The identifiers of the elements of the place that speak the path without
  /// drawing it, such as the spoken subject of a permission card. They are no
  /// free text.
  var spokenIdentifiers: [String] = []

  /// Whether each path of the place is a folder, for each kind of path that
  /// the place shows: a file is `false`, a folder `true`.
  var kinds: [Bool] { [showsFiles ? false : nil, showsFolders ? true : nil].compactMap { $0 } }

  /// The width of the narrow column of the place, in points: ``narrowWidth``
  /// for a bare chip, ``chatColumnWidth`` for a place that is a card, a row,
  /// a block or a header of the thread (^cs21kek). A card at 72 pt holds
  /// nothing, and no chat column of the app is so narrow.
  var narrowColumnWidth: CGFloat = PathPlace.narrowWidth

  /// The height of the row of one path of the place in the gallery, in points:
  /// ``chipRowHeight`` for a bare chip, ``cardRowHeight`` for a place whose view
  /// is more than the chip (a card, a block with a header, a terminal, a diff or
  /// a list), ``inspectorRowHeight`` for an inspector, which has the rows of the
  /// other fields above and under the row of the path.
  var rowHeight: CGFloat = PathPlace.chipRowHeight

  /// What the place shows at ``narrowColumnWidth``: `true` when the chip keeps
  /// its name there, `false` when it is the symbol alone. Each place says it,
  /// so the table tells a person what a narrow chat column shows.
  var showsNameWhenNarrow = false

  /// Why the place is not the path chip yet, or `nil` for a place that is.
  /// A place with a deviation is in the table and in the gallery, so that a
  /// person sees it; ``PathPlacesHostedTests`` checks that the deviation is
  /// true, and fails when a fix makes the place the chip, so that the
  /// deviation goes from the table.
  var deviation: String?

  /// Makes the fixture that the place needs for `path`, such as the
  /// connection of a session list. The view reads the fixture from
  /// ``PathPlaceFixtures``. A place with no fixture has `nil`.
  var prepare: (@MainActor (_ path: String) async throws -> Void)?

  /// The view of the place that shows the path of `subject`.
  let view: @MainActor (Subject) -> AnyView

  /// How the place names the path of a file or a folder, for a long path.
  let subject: @MainActor (_ path: String, _ isFolder: Bool) -> Subject

  var id: String { name }
}

extension PathPlace {
  /// The width of a column in which no name of ``longFile`` fits, in points:
  /// the width of a bare chip in a row of chips, never the width of a card
  /// (``chatColumnWidth``).
  nonisolated static let narrowWidth: CGFloat = 72

  /// The smallest width that the chat column can have in the app, in points:
  /// the smallest width of the small area of the window of TestudoApp
  /// (`ColumnLimits.smallAreaMinimum`, `State/WindowLayout.swift`), the area
  /// that holds the chat when the selected view is the large one. The
  /// column of the demo app has no minimum of its own: its split view takes
  /// the minimum of its content, which is more than this. Inside the column,
  /// a thread row has the margin of the style, so a card has less than this.
  nonisolated static let chatColumnWidth: CGFloat = 200

  /// The height of the row of a bare chip, in points: the chip and nothing of
  /// the view around it.
  nonisolated static let chipRowHeight: CGFloat = 40

  /// The height of the row of a place whose view has more than the chip, in
  /// points.
  nonisolated static let cardRowHeight: CGFloat = 150

  /// The height of the row of an inspector, in points.
  nonisolated static let inspectorRowHeight: CGFloat = 440

  /// The width of a column that holds the whole chip.
  nonisolated static let wideWidth: CGFloat = 720

  /// The file of the fixtures, with a long name.
  nonisolated static let longFile = "/Users/sample/Projects/AgentViewKit/Sources/Paths/TheLongNamedFileOfThePlaces.swift"

  /// The folder of the fixtures, under a long path.
  nonisolated static let longFolder = "/Users/sample/Projects/AgentViewKit/Sources/Paths/A Folder With A Space"

  /// The place of the chip on its own, and the places that exist in the kit
  /// now. The other places join this list with their own fix.
  static let all: [PathPlace] = [
    PathPlace(
      name: "path-chip", showsFolders: true,
      view: { AnyView(AgentPathChip(path: $0.path, identifier: $0.identifier)) },
      subject: { path, isFolder in Subject(identifier: "place-path-chip-\(isFolder)", path: path) }),
    PathPlace(
      name: "tool-call-location", showsFolders: false,
      view: { subject in
        AnyView(
          ToolCallLocationChips(locations: [
            ToolCallLocationChips.Location(path: subject.path, line: nil, identifier: subject.identifier)
          ]))
      },
      subject: { path, _ in Subject(identifier: "place-tool-call-location", path: path) }),
    PathPlace(
      name: "diff-file", showsFolders: false,
      narrowColumnWidth: chatColumnWidth,
      rowHeight: cardRowHeight,
      view: { subject in
        let path = subject.path
        let patch = """
          --- a/\(path)
          +++ b/\(path)
          @@ -1 +1,2 @@
           // \(subject.name)
          +// A line.

          """
        return AnyView(DiffView(patch: patch))
      },
      subject: { path, _ in
        let relative = String(path.drop { $0 == "/" })
        return Subject(identifier: DiffView.fileChipIdentifier(for: relative), path: relative)
      }),
    PathPlace(
      name: "attachment-chip", showsFolders: false,
      view: { subject in
        AnyView(AttachmentChip(Attachment(url: URL(filePath: subject.path)), identifier: subject.identifier))
      },
      subject: { path, _ in Subject(identifier: "place-attachment-chip", path: path) }),
    PathPlace(
      name: "attachment-view-chip", showsFolders: false,
      narrowColumnWidth: chatColumnWidth,
      rowHeight: cardRowHeight,
      view: { subject in AnyView(AttachmentView(Attachment(url: URL(filePath: subject.path)))) },
      subject: { path, _ in
        // A type with no other renderer shows the chip.
        let data = path.replacingOccurrences(of: ".swift", with: ".bin")
        return Subject(identifier: AttachmentView.identifier(for: .chip), path: data)
      }),
    PathPlace(
      name: "attachment-inspector-title", showsFolders: false,
      narrowColumnWidth: chatColumnWidth,
      rowHeight: inspectorRowHeight,
      view: { subject in AnyView(AttachmentInspector(Attachment(url: URL(filePath: subject.path)))) },
      subject: { path, _ in
        let id = Attachment(url: URL(filePath: path))
        return Subject(identifier: AttachmentInspector.nameIdentifier(of: id), path: path)
      }),
    PathPlace(
      name: "code-block-file", showsFolders: false,
      narrowColumnWidth: chatColumnWidth,
      rowHeight: cardRowHeight,
      view: { subject in
        AnyView(CodeBlockView(code: "let a = 1", language: "swift", filename: subject.name, file: URL(filePath: subject.path)))
      },
      subject: { path, _ in Subject(identifier: CodeBlockView.titleIdentifier, path: path) }),
    PathPlace(
      name: "composer-file-token", showsFolders: true,
      view: { subject in AnyView(FileReferenceTagChip(path: subject.path, identifier: subject.identifier)) },
      subject: { path, isFolder in Subject(identifier: "place-composer-file-token-\(isFolder)", path: path) }),
    PathPlace(
      name: "diff-file-of-a-call", showsFolders: false,
      narrowColumnWidth: chatColumnWidth,
      rowHeight: cardRowHeight,
      view: { subject in
        // A tool call that gives the location of the file and the git patch
        // of it: the relative path of the patch is the absolute file of the
        // location (^w8wdh4e).
        let relative = relativePatchPath(of: subject.path)
        let patch = """
          --- a/\(relative)
          +++ b/\(relative)
          @@ -1 +1,2 @@
           // \(subject.name)
          +// A line.

          """
        let location = ToolCallLocationChips.Location(path: subject.path, line: nil, identifier: "place-location")
        return AnyView(DiffView(patch: patch).environment(\.diffFileLocations, [location]))
      },
      subject: { path, _ in
        Subject(identifier: DiffView.fileChipIdentifier(for: relativePatchPath(of: path)), path: path)
      }),
    PathPlace(
      name: "source-file", showsFolders: false,
      narrowColumnWidth: chatColumnWidth,
      rowHeight: cardRowHeight,
      view: { subject in
        let source = CitationSource(
          id: "file", title: subject.name, url: URL(filePath: subject.path), snippet: "")
        return AnyView(SourcesView(payload: CitationPayload(sources: [source], markers: [])))
      },
      subject: { path, _ in Subject(identifier: SourcesView.pathIdentifier(index: 1), path: path) }),
    PathPlace(
      name: "terminal-working-directory", showsFolders: true, showsFiles: false,
      narrowColumnWidth: chatColumnWidth,
      rowHeight: cardRowHeight,
      view: { subject in
        let session = SessionModel.preview(transcript: [
          .update(
            .terminalUpdate(
              TerminalUpdate(
                terminalId: TerminalId(rawValue: "place-terminal"), command: .value("swift test"),
                cwd: .value(AbsolutePath(rawValue: subject.path)))))
        ])
        guard let entry = PreviewFixtures.firstEntry(in: session, as: TerminalEntry.self) else { return AnyView(EmptyView()) }
        return AnyView(TerminalView(entry: entry))
      },
      subject: { path, _ in Subject(identifier: TerminalView.cwdIdentifier, path: path) }),
    PathPlace(
      name: "permission-command-folder", showsFolders: true, showsFiles: false,
      spokenIdentifiers: [PermissionView.subjectIdentifier],
      narrowColumnWidth: chatColumnWidth,
      rowHeight: cardRowHeight,
      showsNameWhenNarrow: true,
      view: { subject in
        let session = SessionModel.preview(pendingPermissions: [
          RequestPermissionRequest(
            options: [PermissionOption(kind: .allowOnce, name: "Allow", optionId: PermissionOptionId(rawValue: "allow"))],
            sessionId: SessionModel.previewSessionId, title: "Run swift test?",
            subject: .command(CommandPermissionSubject(command: "swift test", cwd: AbsolutePath(rawValue: subject.path))))
        ])
        guard let request = session.pendingPermissions.first else { return AnyView(EmptyView()) }
        return AnyView(PermissionView(request: request, session: session))
      },
      subject: { path, _ in Subject(identifier: PermissionView.commandFolderIdentifier, path: path) }),
    PathPlace(
      name: "permission-tool-call-location", showsFolders: false,
      narrowColumnWidth: chatColumnWidth,
      rowHeight: cardRowHeight,
      view: { subject in
        let call = ToolCallUpdate(
          toolCallId: ToolCallId(rawValue: "place-call"), kind: .value(.edit),
          locations: .value([ToolCallLocation(path: AbsolutePath(rawValue: subject.path))]),
          title: .value("Edit the file"))
        let session = SessionModel.preview(
          transcript: [.update(.toolCallUpdate(call))],
          pendingPermissions: [
            RequestPermissionRequest(
              options: [PermissionOption(kind: .allowOnce, name: "Allow", optionId: PermissionOptionId(rawValue: "allow"))],
              sessionId: SessionModel.previewSessionId, title: "Edit the file?",
              subject: .toolCall(ToolCallPermissionSubject(toolCall: call)))
          ])
        guard let pending = session.pendingPermissions.first else { return AnyView(EmptyView()) }
        return AnyView(PermissionView(request: pending, session: session))
      },
      subject: { path, _ in
        Subject(
          identifier: ToolCallView.locationIdentifier(
            for: TranscriptEntry.ID.wire(.toolCall(ToolCallId(rawValue: "place-call"))).rowKey, index: 0),
          path: path)
      }),
    PathPlace(
      name: "session-inspector-working-directory", showsFolders: true, showsFiles: false,
      narrowColumnWidth: PathPlaceFixtures.inspectorColumnWidth,
      rowHeight: inspectorRowHeight,
      view: { subject in PathPlaceFixtures.inspector(of: PathPlaceFixtures.session(in: subject.path)) },
      subject: { path, _ in
        Subject(
          identifier: PathPlaceFixtures.inspectorChipIdentifier(
            of: PathPlaceFixtures.session(in: path), group: "session", field: "working-directory"),
          path: PathPlaceFixtures.folderValue(path))
      }),
    PathPlace(
      name: "terminal-inspector-working-directory", showsFolders: true, showsFiles: false,
      narrowColumnWidth: PathPlaceFixtures.inspectorColumnWidth,
      rowHeight: inspectorRowHeight,
      view: { subject in
        PathPlaceFixtures.terminal(in: subject.path).map { PathPlaceFixtures.inspector(of: $0) } ?? AnyView(EmptyView())
      },
      subject: { path, _ in
        let identifier = PathPlaceFixtures.terminal(in: path).map {
          PathPlaceFixtures.inspectorChipIdentifier(of: $0, group: "terminal", field: "working-directory")
        }
        return Subject(identifier: identifier ?? "place-terminal-inspector", path: PathPlaceFixtures.folderValue(path))
      }),
    PathPlace(
      name: "tool-call-inspector-locations", showsFolders: false,
      narrowColumnWidth: PathPlaceFixtures.inspectorColumnWidth,
      rowHeight: inspectorRowHeight,
      view: { subject in
        PathPlaceFixtures.toolCall(at: subject.path).map { PathPlaceFixtures.inspector(of: $0) } ?? AnyView(EmptyView())
      },
      subject: { path, _ in
        let identifier = PathPlaceFixtures.toolCall(at: path).map {
          PathPlaceFixtures.inspectorChipIdentifier(of: $0, group: "tool-call", field: "locations")
        }
        return Subject(identifier: identifier ?? "place-tool-call-inspector", path: path)
      }),
    PathPlace(
      name: "session-list-row", showsFolders: true, showsFiles: false,
      narrowColumnWidth: chatColumnWidth,
      rowHeight: cardRowHeight,
      prepare: { try await PathPlaceFixtures.prepareSessionList(folder: $0) },
      view: { _ in PathPlaceFixtures.sessionList },
      subject: { path, _ in
        Subject(
          identifier: SessionListView.folderIdentifier(for: SessionId(rawValue: PathPlaceFixtures.listedSessionID)),
          path: path)
      }),
    PathPlace(
      name: "session-trash-row", showsFolders: true, showsFiles: false,
      narrowColumnWidth: chatColumnWidth,
      rowHeight: cardRowHeight,
      deviation: """
        The Trash row shows the folder chip (EditorKit `TrashListItem.folder`), but the chip is no element of its \
        own: `TrashListRow` combines its children and gives the chip no identifier, so no test reads its value.
        """,
      prepare: { try await PathPlaceFixtures.prepareSessionTrash(folder: $0) },
      view: { _ in PathPlaceFixtures.sessionTrash },
      subject: { path, _ in
        Subject(
          identifier: AccessibilityIdentifier.make(
            prefix: SessionTrashItem.rowIdentifierPrefix, value: PathPlaceFixtures.trashedSessionID),
          path: path)
      }),
    PathPlace(
      name: "status-line-directory", showsFolders: true, showsFiles: false,
      narrowColumnWidth: chatColumnWidth,
      rowHeight: cardRowHeight,
      showsNameWhenNarrow: true,
      view: { subject in PathPlaceFixtures.directoryHeader(folder: subject.path) },
      subject: { path, _ in Subject(identifier: StatusLineView.identifier(for: .directory), path: path) }),
  ]

  /// The path of a file relative to the root of its repository, as a patch
  /// writes it: the last three parts of the path.
  ///
  /// - Parameter path: The absolute path.
  /// - Returns: The relative path.
  nonisolated static func relativePatchPath(of path: String) -> String {
    path.split(separator: "/").suffix(3).joined(separator: "/")
  }
}
