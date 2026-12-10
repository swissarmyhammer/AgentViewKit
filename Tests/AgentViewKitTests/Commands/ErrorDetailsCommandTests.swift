import AgentViewKitTestSupport
import EditorCommands
import EditorCommandsUI
import FoundationModelsACPClient
import Testing

@testable import AgentViewKit

/// Tests for Show Details and Hide Details of an error row
/// (``AgentCommandVerb/toggleErrorDetails``, card ^twkd2yt).
///
/// An error row shows the plain message of the agent. The code and the data
/// are behind its disclosure. The command opens and closes that disclosure,
/// as the header of the row does. It is a command, so the context menu of
/// the row, the View menu and the palette run it. No test shows a window.
@MainActor struct ErrorDetailsCommandTests {
  /// The objects of one test.
  struct Fixture {
    /// The fixture of the thread scope.
    let commands: AgentCommandsTests.Fixture
    /// The transcript entry of the error row.
    let entry: TranscriptEntry
    /// The path of the scope of the error row.
    let path: FocusPath
  }

  /// Makes a thread scope of a session with an error row, with a store of
  /// the expanded items, and the scope of the error row in the transcript.
  ///
  /// - Returns: The fixture.
  static func makeFixture() throws -> Fixture {
    let session = SessionModel.preview(transcript: [
      .user("Why?"), .error(code: .internalError, message: "The agent stopped."),
    ])
    let entry = try #require(session.transcript.last)
    let error = try #require(errorEntry(of: entry))
    let segment = entry.itemScopeSegment
    let commands = AgentCommandsTests.makeFixture(
      session: session, items: [AgentCommandsTests.Item(segment: segment, subject: error)]
    ) { $0.expandedBlocks = ExpandedBlocksStore() }
    let path = AgentCommandsTests.itemPath(segment, inThreadAt: commands.path)
    return Fixture(commands: commands, entry: entry, path: path)
  }

  /// The error entry of a transcript entry.
  ///
  /// - Parameter entry: The transcript entry.
  /// - Returns: The error entry, or `nil` for an entry of another kind.
  static func errorEntry(of entry: TranscriptEntry) -> ErrorEntry? {
    if case .error(let error) = entry { error } else { nil }
  }

  /// The title of the row of the command at the error row.
  ///
  /// - Parameter fixture: The fixture.
  /// - Returns: The title.
  static func rowTitle(in fixture: Fixture) throws -> String {
    try #require(
      fixture.commands.system.registry.eligible(path: fixture.path).first {
        $0.id == AgentCommandVerb.toggleErrorDetails.id
      }
    ).title
  }

  /// A production change that fails this test: the command does not open
  /// the disclosure of the error row of its path.
  @Test func theCommandOpensTheDetailsOfTheErrorRow() throws {
    let fixture = try Self.makeFixture()

    #expect(fixture.commands.system.registry.perform(AgentCommandVerb.toggleErrorDetails.id, at: fixture.path))

    #expect(fixture.commands.target.expandedBlocks?.isExpanded(entry: fixture.entry) == true)
  }

  /// A production change that fails this test: a second run does not close
  /// the disclosure, so the command is no toggle.
  @Test func aSecondRunClosesTheDetails() throws {
    let fixture = try Self.makeFixture()
    _ = fixture.commands.system.registry.perform(AgentCommandVerb.toggleErrorDetails.id, at: fixture.path)

    _ = fixture.commands.system.registry.perform(AgentCommandVerb.toggleErrorDetails.id, at: fixture.path)

    #expect(fixture.commands.target.expandedBlocks?.isExpanded(entry: fixture.entry) == false)
  }

  /// A production change that fails this test: the row of the command names
  /// both states, or names Hide Details while the details are closed.
  @Test func theTitleIsShowDetailsWhileTheDetailsAreClosed() throws {
    let fixture = try Self.makeFixture()

    #expect(try Self.rowTitle(in: fixture) == "Show Details")
  }

  /// A production change that fails this test: the row of the command does
  /// not change to Hide Details while the details are open.
  @Test func theTitleIsHideDetailsWhileTheDetailsAreOpen() throws {
    let fixture = try Self.makeFixture()
    _ = fixture.commands.system.registry.perform(AgentCommandVerb.toggleErrorDetails.id, at: fixture.path)

    #expect(try Self.rowTitle(in: fixture) == "Hide Details")
  }

  /// A production change that fails this test: the command is available
  /// where no error row has the focus.
  @Test func theCommandIsNotAvailableWithNoErrorRow() throws {
    let fixture = try Self.makeFixture()

    let availability = fixture.commands.system.registry.availability(
      of: AgentCommandVerb.toggleErrorDetails.id, at: fixture.commands.path)

    #expect(availability == .unavailable(reason: "No error row is selected."))
  }

  /// A production change that fails this test: the context menu of an error
  /// row does not show the command.
  @Test func theContextMenuOfAnErrorRowShowsTheCommand() throws {
    let fixture = try Self.makeFixture()

    #expect(AgentCommandVerb.toggleErrorDetails.contextMenu != nil)
    #expect(AgentCommandVerb.toggleErrorDetails.isVisible(at: fixture.path))
  }
}
