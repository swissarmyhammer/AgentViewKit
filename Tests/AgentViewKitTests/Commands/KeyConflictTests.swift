import EditorCommands
import Testing

@testable import AgentViewKit

/// Tests that no two commands in one chain of scopes share a key (decision
/// of the user, 2026-12-07).
///
/// The chains are the thread, a side card in the thread, and an attachment
/// in the thread or in a side card. Escape is the one shared key: Clear
/// Search Hits and Stop of the thread, and Close of a side card, which is
/// nearer.
struct KeyConflictTests {
  /// Each key of the thread verbs.
  static var threadKeys: Set<KeyChord> {
    Set(AgentKeymap.defaultChords.values.flatMap { $0 })
  }

  /// Each key of the side card verbs.
  static var sideCardKeys: Set<KeyChord> {
    Set(SideCardVerb.allCases.flatMap { [$0.key].compactMap { $0 } + $0.secondaryKeys })
  }

  /// Each key of the attachment verbs.
  static var attachmentKeys: Set<KeyChord> {
    Set(AgentAttachmentVerb.allCases.flatMap { [$0.key].compactMap { $0 } + $0.secondaryKeys })
  }

  /// A production change that fails this test: an attachment verb and a
  /// thread verb share a key.
  @Test func noAttachmentKeyIsAThreadKey() {
    #expect(Self.attachmentKeys.isDisjoint(with: Self.threadKeys))
  }

  /// A production change that fails this test: an attachment verb and a side
  /// card verb share a key, such as Command-O on Open of the card.
  @Test func noAttachmentKeyIsASideCardKey() {
    #expect(Self.attachmentKeys.isDisjoint(with: Self.sideCardKeys))
  }

  /// A production change that fails this test: a side card verb and a
  /// thread verb share a key other than Escape.
  @Test func escapeIsTheOneKeyOfTheSideCardAndTheThread() {
    #expect(Self.sideCardKeys.intersection(Self.threadKeys) == [StandardChords.leave])
  }
}
