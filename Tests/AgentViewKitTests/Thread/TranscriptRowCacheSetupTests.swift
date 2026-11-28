import EditorTheme
import Foundation
import Testing

@testable import AgentViewKit

/// The values of the environment of the rows that set the height cache of a
/// thread (``TranscriptRowCacheSetup``, card ^9ync5h3). A change of one value
/// makes a new cache.
@MainActor @Suite struct TranscriptRowCacheSetupTests {
  /// One identity, which stands for a store or a session.
  nonisolated static let first = ObjectIdentifier(NSObject.self)

  /// A second identity.
  nonisolated static let second = ObjectIdentifier(NSString.self)

  /// An image folder.
  nonisolated static let folder = URL(filePath: "/tmp/project", directoryHint: .isDirectory)

  /// A setup with the system faces, the first store, the first session, the
  /// default look, no footer and no image folder.
  nonisolated static let base = TranscriptRowCacheSetup(
    faces: [.system], expandedBlocks: first, session: first,
    hasDefaultLook: true, messageFooter: nil, imageFolder: nil)

  /// The setups that differ from ``base`` in one value each: the faces, the
  /// store, the session, the look, the footer of each kind and the image
  /// folder.
  nonisolated static let changed: [TranscriptRowCacheSetup] = [
    TranscriptRowCacheSetup(
      faces: [.monospaced], expandedBlocks: base.expandedBlocks, session: base.session,
      hasDefaultLook: base.hasDefaultLook, messageFooter: base.messageFooter, imageFolder: base.imageFolder),
    TranscriptRowCacheSetup(
      faces: base.faces, expandedBlocks: second, session: base.session,
      hasDefaultLook: base.hasDefaultLook, messageFooter: base.messageFooter, imageFolder: base.imageFolder),
    TranscriptRowCacheSetup(
      faces: base.faces, expandedBlocks: base.expandedBlocks, session: second,
      hasDefaultLook: base.hasDefaultLook, messageFooter: base.messageFooter, imageFolder: base.imageFolder),
    TranscriptRowCacheSetup(
      faces: base.faces, expandedBlocks: base.expandedBlocks, session: base.session, hasDefaultLook: false,
      messageFooter: base.messageFooter, imageFolder: base.imageFolder),
    TranscriptRowCacheSetup(
      faces: base.faces, expandedBlocks: base.expandedBlocks, session: base.session,
      hasDefaultLook: base.hasDefaultLook, messageFooter: .messageActions, imageFolder: base.imageFolder),
    footerSetup(.custom),
    TranscriptRowCacheSetup(
      faces: base.faces, expandedBlocks: base.expandedBlocks, session: base.session,
      hasDefaultLook: base.hasDefaultLook, messageFooter: base.messageFooter, imageFolder: folder),
  ]

  /// A production change that fails this test: the comparison ignores one
  /// value, so a change of that value keeps the old cache.
  @Test(arguments: changed) func aChangeOfOneValueGivesAnotherSetup(setup: TranscriptRowCacheSetup) {
    #expect(setup != Self.base)
  }

  /// The setup of ``base`` with the footer of `kind`.
  ///
  /// - Parameter kind: The kind of the footer, or `nil` for no footer.
  /// - Returns: The setup.
  nonisolated static func footerSetup(_ kind: MessageFooterKind?) -> TranscriptRowCacheSetup {
    TranscriptRowCacheSetup(
      faces: base.faces, expandedBlocks: base.expandedBlocks, session: base.session,
      hasDefaultLook: base.hasDefaultLook, messageFooter: kind, imageFolder: base.imageFolder)
  }

  /// A production change that fails this test: the comparison maps two
  /// kinds of footer to the same value, so a change from a footer of
  /// ``MessageActions`` to a custom footer, or the reverse, keeps the old
  /// cache.
  @Test func eachKindOfFooterGivesAnotherSetup() {
    #expect(Self.footerSetup(.custom) != Self.footerSetup(.messageActions))
  }

  /// A production change that fails this test: two setups with the same
  /// values differ, so each evaluation of the rows makes a new cache.
  @Test func theSameValuesGiveTheSameSetup() {
    let copy = TranscriptRowCacheSetup(
      faces: Self.base.faces, expandedBlocks: Self.base.expandedBlocks, session: Self.base.session,
      hasDefaultLook: Self.base.hasDefaultLook, messageFooter: Self.base.messageFooter,
      imageFolder: Self.base.imageFolder)

    #expect(copy == Self.base)
  }
}
