@testable import AgentViewKit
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

  /// The view of the place that shows the path of `subject`.
  let view: @MainActor (Subject) -> AnyView

  /// How the place names the path of a file or a folder, for a long path.
  let subject: @MainActor (_ path: String, _ isFolder: Bool) -> Subject

  var id: String { name }
}

extension PathPlace {
  /// The width of a column in which no name of ``longFile`` fits, in points.
  nonisolated static let narrowWidth: CGFloat = 72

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
      view: { subject in AnyView(AttachmentView(Attachment(url: URL(filePath: subject.path)))) },
      subject: { path, _ in
        // A type with no other renderer shows the chip.
        let data = path.replacingOccurrences(of: ".swift", with: ".bin")
        return Subject(identifier: AttachmentView.identifier(for: .chip), path: data)
      }),
    PathPlace(
      name: "attachment-inspector-title", showsFolders: false,
      view: { subject in AnyView(AttachmentInspector(Attachment(url: URL(filePath: subject.path)))) },
      subject: { path, _ in
        let id = Attachment(url: URL(filePath: path))
        return Subject(identifier: AttachmentInspector.nameIdentifier(of: id), path: path)
      }),
    PathPlace(
      name: "code-block-file", showsFolders: false,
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
      view: { subject in
        let source = CitationSource(
          id: "file", title: subject.name, url: URL(filePath: subject.path), snippet: "")
        return AnyView(SourcesView(payload: CitationPayload(sources: [source], markers: [])))
      },
      subject: { path, _ in Subject(identifier: SourcesView.pathIdentifier(index: 1), path: path) }),
    PathPlace(
      name: "terminal-working-directory", showsFolders: true, showsFiles: false,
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
