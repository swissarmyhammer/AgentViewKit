#if DEBUG
  import AgentViewKitTestSupport
  import AppKit
  import EditorCommands
  import EditorCommandsUI
  import EditorSwiftUI
  import EditorTestSupport
  import FoundationModelsACP
  import FoundationModelsACPClient
  import SwiftUI
  import Testing

  @testable import AgentViewKit

  /// Whose context menu a path chip shows (``PathChipContextMenu``): a chip
  /// inside a row, a header or a tab with a context menu of its own gives its
  /// surface to that menu, and a chip that stands alone shows the file menu.
  ///
  /// Each test hit-tests the center of a chip (`HostedViewHarness.contextMenu(at:)`)
  /// and reads the titles of the menu that SwiftUI builds. No test reads a pixel.
  @Suite(.serialized, .hostedSerially) @MainActor struct PathChipContextMenuPointerHostedTests {
    /// The title of the command of the container in the tests that mount their own.
    static let containerCommand = "Row command"

    /// The titles of the file menu of a chip that stands alone.
    static let fileMenuTitles = ["Open", "Reveal in Finder", "Quick Look"]

    /// The titles of the menu that a right click at the center of the element
    /// with `identifier` shows.
    ///
    /// - Parameters:
    ///   - identifier: The accessibility identifier of the chip.
    ///   - harness: The mounted view.
    /// - Returns: The titles of the items, or `nil` for no menu.
    static func menuTitles(
      atCenterOf identifier: String, in harness: HostedViewHarness<some View>
    ) throws -> [String]? {
      let frame = try #require(harness.frame(identifier: identifier))
      let point = harness.window.convertPoint(fromScreen: NSPoint(x: frame.midX, y: frame.midY))
      return try harness.contextMenu(at: point)?.items.map(\.title)
    }

    /// Expects that `titles` show no item of the file menu of the chip.
    static func expectNoFileMenu(
      _ titles: [String]?, sourceLocation: SourceLocation = #_sourceLocation
    ) {
      let titles = titles ?? []
      #expect(
        fileMenuTitles.allSatisfy { !titles.contains($0) }, "\(titles)", sourceLocation: sourceLocation)
    }

    /// A right click on the folder chip of a session row shows the menu of
    /// the row, with no file menu.
    @Test func aRightClickOnTheFolderChipOfASessionRowShowsTheMenuOfTheRow() async throws {
      defer { PathPlaceFixtures.closeAll() }
      try await PathPlaceFixtures.prepareSessionList(folder: "/tmp")
      let harness = HostedViewHarness(size: CGSize(width: 640, height: 240)) {
        PathPlaceFixtures.sessionList
          .contextMenu { Button(Self.containerCommand) {} }
          .transaction { $0.disablesAnimations = true }
      }
      defer { harness.close() }
      harness.render()

      let titles = try Self.menuTitles(
        atCenterOf: SessionListView.folderIdentifier(for: SessionId(rawValue: PathPlaceFixtures.listedSessionID)),
        in: harness)

      Self.expectNoFileMenu(titles)
      #expect(titles == [Self.containerCommand])
    }

    /// A right click on the directory chip of the status line, in the top bar
    /// of a thread, shows the menu of the host path.
    @Test func aRightClickOnTheDirectoryChipOfTheThreadHeaderShowsTheMenuOfTheHost() throws {
      let harness = HostedViewHarness(size: ThreadHeaderContextMenuHostedTests.size) {
        AgentThreadView(
          session: .preview(cwd: AbsolutePath(rawValue: "/tmp")), connection: ThreadHeaderContextMenuHostedTests.connection,
          sessionTitle: "Review", headerContextMenuPath: ThreadHeaderContextMenuHostedTests.hostPath
        )
        .statusLine(Self.directoryDefinition)
        .commandSystem(ThreadHeaderContextMenuHostedTests.makeSystem(log: CommandRunLog()))
        .transaction { $0.disablesAnimations = true }
      }
      defer { harness.close() }
      harness.render()

      let titles = try Self.menuTitles(atCenterOf: StatusLineView.identifier(for: .directory), in: harness)

      Self.expectNoFileMenu(titles)
      #expect(titles == ThreadHeaderContextMenuHostedTests.menuTitles)
    }

    /// A chip that stands alone shows the file menu.
    @Test func aChipThatStandsAloneShowsTheFileMenu() throws {
      let harness = HostedViewHarness(size: CGSize(width: 320, height: 80)) {
        AgentPathChip(path: "/tmp", isFolder: true, identifier: "alone").padding()
          .commandSystem(CommandSystem())
      }
      defer { harness.close() }
      harness.render()

      let titles = try #require(try Self.menuTitles(atCenterOf: "alone", in: harness))

      for title in Self.fileMenuTitles { #expect(titles.contains(title), "\(titles)") }
    }

    /// The placement decides: the same chip, set to the menu of its
    /// container, gives the surface to the menu of the container.
    @Test func aChipSetToTheMenuOfItsContainerShowsTheMenuOfTheContainer() throws {
      let harness = HostedViewHarness(size: CGSize(width: 320, height: 80)) {
        AgentPathChip(path: "/tmp", isFolder: true, identifier: "inside").padding()
          .pathChipContextMenu(.container)
          .contextMenu { Button(Self.containerCommand) {} }
          .commandSystem(CommandSystem())
      }
      defer { harness.close() }
      harness.render()

      let titles = try Self.menuTitles(atCenterOf: "inside", in: harness)

      #expect(titles == [Self.containerCommand])
    }

    @Test func aScopeWithNoContextMenuStillRegistersItsCommands() throws {
      let system = CommandSystem()
      let harness = HostedViewHarness(size: CGSize(width: 320, height: 80)) {
        AgentPathChip(path: "/tmp", isFolder: true, identifier: "inside").padding()
          .pathChipContextMenu(.container)
          .commandSystem(system)
      }
      defer { harness.close() }
      harness.render()

      let attachment = AgentViewKit.Attachment(url: URL(filePath: "/tmp", directoryHint: .isDirectory))
      let ids = AttachmentScopeLookup.contextMenuIDs(in: system, at: attachment.id)

      #expect(!ids.isEmpty)
    }

    /// The format `$directory` alone, for a status line that shows the folder chip.
    static var directoryDefinition: StatusLineDefinition {
      var definition = StatusLines.defaultDefinition
      if let format = try? StatusLineFormat(parsing: "$directory") { definition.format = format }
      return definition
    }
  }
#endif
