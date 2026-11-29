import EditorCommands
import FoundationModelsACP
import FoundationModelsACPClient
import Testing

@testable import AgentViewKit

/// The item scope of each row kind of a thread (card ^0yxzqa6).
///
/// Each row of a thread has an item scope, as the message and the tool call
/// rows have. Thus a host selects a thought, a plan, a terminal, a
/// compaction and an error from the focused path of the window, with no
/// scope of its own. The tests read the segment of the item scope of each
/// entry (``FoundationModelsACPClient/TranscriptEntry/itemScopeSegment``),
/// which the row adds to the path of the thread, with no view.
@MainActor @Suite struct TranscriptItemScopeTests {
  /// The path of the scope of a thread.
  static let threadPath = FocusPath.root(FocusSegment(kind: AgentScopeKind.thread, id: "sess_1"))

  /// One entry of each row kind, in the order of
  /// `TranscriptStaticRowTests.itemOfEachKind()`.
  private static func entryOfEachKind() throws -> [TranscriptEntry] {
    Array(SessionModel.preview(transcript: try TranscriptStaticRowTests.itemOfEachKind()).transcript)
  }

  /// The entries of each row kind that is not a message or a tool call.
  private static func entriesWithNewScopes() throws -> [TranscriptEntry] {
    try entryOfEachKind().filter { entry in
      switch entry {
      case .userMessage, .agentMessage, .toolCall: false
      case .thought, .terminal, .plan, .unknown, .error, .compaction, .sessionMessage: true
      }
    }
  }

  /// A production change that fails this test: a row kind has no item
  /// scope, or the scope of a kind has the kind of another row.
  @Test func theItemScopeOfEachRowHasTheKindOfItsRow() throws {
    let kinds = try Self.entryOfEachKind().map(\.itemScopeSegment.kind)

    #expect(
      kinds == [
        AgentScopeKind.message, AgentScopeKind.message, AgentScopeKind.thought, AgentScopeKind.toolCall,
        AgentScopeKind.plan, AgentScopeKind.terminal, AgentScopeKind.error, AgentScopeKind.compaction,
        AgentScopeKind.sessionMessage, AgentScopeKind.unknownUpdate,
      ])
  }

  /// A production change that fails this test: two rows of one kind have
  /// one scope id, so the host cannot tell which row has the focus.
  @Test func theItemScopeOfEachRowThatIsNotAMessageOrAToolCallIsItsRowKey() throws {
    let entries = try Self.entriesWithNewScopes()

    #expect(entries.map(\.itemScopeSegment.id) == entries.map(\.rowKey))
  }

  /// A production change that fails this test: a new kind is not an item
  /// kind, so a host that reads the item of the focused path finds no
  /// thought, plan, terminal, compaction or error.
  @Test func aHostFindsTheItemOfEachRowInTheFocusedPath() throws {
    let segments = try Self.entryOfEachKind().map(\.itemScopeSegment)

    let found = segments.map { AgentScopeKind.item(in: Self.threadPath.appending($0)) }

    #expect(found == segments)
  }

  /// A production change that fails this test: a new kind is not an item
  /// kind, so the context menu of a thought shows Copy Message.
  @Test func theContextMenuOfARowThatIsNotAMessageShowsNoMessageVerb() throws {
    let paths = try Self.entriesWithNewScopes().map { Self.threadPath.appending($0.itemScopeSegment) }

    #expect(!paths.contains { AgentCommandVerb.copyMessage.isVisible(at: $0) })
  }

  /// A production change that fails this test: the focus in the scope of a
  /// thought does not hold the row real, so the focused row shows its
  /// static form while the rows move.
  @Test func theFocusInTheItemScopeOfEachRowHoldsTheRow() throws {
    let entries = try Self.entryOfEachKind()

    let holds = entries.map { entry in
      TranscriptRowHolds.hasFocus(
        itemScope: entry.itemScopeSegment, focusedPath: Self.threadPath.appending(entry.itemScopeSegment))
    }

    #expect(holds == Array(repeating: true, count: entries.count))
  }
}
