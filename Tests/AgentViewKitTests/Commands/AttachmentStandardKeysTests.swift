@testable import AgentViewKit
import AgentViewKitTestSupport
import EditorCommands
import EditorCommandsUI
import Foundation
import FoundationModelsACPClient
import Testing

/// Tests for the standard Mac keys of the attachment verbs (decision of the
/// user, 2026-12-07): Open is Command-O and Command-Down Arrow, Reveal in
/// Finder is Shift-Command-R, Save is Shift-Command-S, Inspect is Command-I,
/// and Share has no key.
///
/// Each test registers the commands with ``AgentAttachmentRegistration`` in a
/// registry with no window (``AgentAttachmentCommandsTests/makeFixture(for:groupsOff:)``).
/// A text input has the focus through the seam of the target, which gives the
/// path of the scope of that text input.
@MainActor struct AttachmentStandardKeysTests {
  /// The keys of each verb with a key, the key of the menu first.
  static let keys: [(verb: AgentAttachmentVerb, chords: [KeyChord])] = [
    (.openAttachment, ["⌘O", "⌘↓"]),
    (.revealAttachment, ["⇧⌘R"]),
    (.saveAttachment, ["⇧⌘S"]),
    (.inspectAttachment, ["⌘I"]),
  ]

  /// Makes a fixture of a local file in `directory`.
  ///
  /// - Parameter directory: The folder of the file.
  /// - Returns: The fixture.
  static func makeFixture(in directory: TemporaryFolder) throws -> AgentAttachmentCommandsTests.Fixture {
    AgentAttachmentCommandsTests.makeFixture(for: try AttachmentFixtures.attachment(named: "blob.bin", in: directory))
  }

  /// The resolution of `chord` at the attachment scope of `fixture`.
  ///
  /// - Parameters:
  ///   - chord: The chord.
  ///   - fixture: The fixture.
  /// - Returns: The resolution.
  static func resolve(_ chord: KeyChord, in fixture: AgentAttachmentCommandsTests.Fixture) -> KeymapResolution {
    fixture.registry.resolveKey(chord.asSequence, mode: .cua, at: fixture.path)
  }

  /// A production change that fails this test: a verb has another key, or
  /// its menu shows no key.
  @Test func eachVerbWithAKeyHasTheStandardMacKey() {
    for (verb, chords) in Self.keys {
      #expect(verb.key == chords.first, "\(verb)")
    }
  }

  /// A production change that fails this test: Share gets a key.
  @Test func shareHasNoKey() {
    #expect(AgentAttachmentVerb.shareAttachment.key == nil)
  }

  /// A production change that fails this test: a key of a verb does not
  /// resolve to the verb in the attachment scope.
  @Test func eachKeyResolvesToItsVerbInTheAttachmentScope() throws {
    let directory = try TemporaryFolder(prefix: TestFolderPrefix.agentViewKit)
    defer { directory.remove() }
    let fixture = try Self.makeFixture(in: directory)

    for (verb, chords) in Self.keys {
      for chord in chords {
        #expect(Self.resolve(chord, in: fixture) == .command(verb.id, scope: fixture.path), "\(chord)")
      }
    }
  }

  /// A production change that fails this test: Command-Down Arrow does not
  /// run Open on the file.
  @Test func commandDownArrowOpensTheFile() throws {
    let directory = try TemporaryFolder(prefix: TestFolderPrefix.agentViewKit)
    defer { directory.remove() }
    let fixture = try Self.makeFixture(in: directory)

    _ = fixture.registry.performKey(StandardChords.open.asSequence, mode: .cua, at: fixture.path)

    #expect(fixture.service.calls.map(\.verb) == [.openAttachment])
  }

  /// A production change that fails this test: a key of an attachment verb
  /// runs while a text input in the attachment scope has the focus.
  @Test func eachKeyWithATextInputInTheScopeIsNotTaken() throws {
    let directory = try TemporaryFolder(prefix: TestFolderPrefix.agentViewKit)
    defer { directory.remove() }
    let fixture = try Self.makeFixture(in: directory)
    fixture.target.textInputPath = { fixture.path }

    for (_, chords) in Self.keys {
      for chord in chords {
        #expect(Self.resolve(chord, in: fixture) == .unbound, "\(chord)")
      }
    }
  }

  /// A production change that fails this test: a text input outside the
  /// attachment scope, such as the composer, stops the buttons and the
  /// context menu of the attachment.
  @Test func eachVerbWithATextInputOutsideTheScopeIsAvailable() throws {
    let directory = try TemporaryFolder(prefix: TestFolderPrefix.agentViewKit)
    defer { directory.remove() }
    let fixture = try Self.makeFixture(in: directory)
    fixture.target.textInputPath = { AgentAttachmentCommandsTests.threadPath }

    let items = fixture.registry.contextMenuMirror(at: fixture.path)

    #expect(items.allSatisfy { $0.isEnabled })
  }

  // MARK: - Quick Look

  /// A production change that fails this test: Command-Y, the Quick Look key
  /// of the Finder, does not run Quick Look on the file through the role
  /// `std.quickLook` (card ^twkd2yt).
  @Test func commandYRunsQuickLookOnTheFile() throws {
    let directory = try TemporaryFolder(prefix: TestFolderPrefix.agentViewKit)
    defer { directory.remove() }
    let fixture = try Self.makeFixture(in: directory)

    _ = fixture.registry.performKey(StandardChords.quickLook.asSequence, mode: .cua, at: fixture.path)

    #expect(fixture.service.calls.map(\.verb) == [.quickLookAttachment])
  }

  /// A production change that fails this test: Space runs Quick Look on an
  /// attachment, and no longer runs Press (decision of the user, 2026-12-10:
  /// Quick Look is Command-Y, not Space).
  @Test func spaceIsNotAQuickLookKey() throws {
    let directory = try TemporaryFolder(prefix: TestFolderPrefix.agentViewKit)
    defer { directory.remove() }
    let fixture = try Self.makeFixture(in: directory)

    #expect(Self.resolve(.space, in: fixture) == .unbound)
  }

  /// A production change that fails this test: Command-Y runs Quick Look
  /// while a text input in the attachment scope has the focus.
  @Test func commandYWithATextInputInTheScopeIsNotTaken() throws {
    let directory = try TemporaryFolder(prefix: TestFolderPrefix.agentViewKit)
    defer { directory.remove() }
    let fixture = try Self.makeFixture(in: directory)
    fixture.target.textInputPath = { fixture.path }

    _ = fixture.registry.performKey(StandardChords.quickLook.asSequence, mode: .cua, at: fixture.path)

    #expect(fixture.service.calls.isEmpty)
  }

  /// A production change that fails this test: the group of the attachment
  /// verbs is off, and Command-Down Arrow still opens the file.
  @Test func aGroupThatIsOffBindsNoSecondKey() throws {
    let directory = try TemporaryFolder(prefix: TestFolderPrefix.agentViewKit)
    defer { directory.remove() }
    let fixture = AgentAttachmentCommandsTests.makeFixture(
      for: try AttachmentFixtures.attachment(named: "blob.bin", in: directory), groupsOff: [.attachment])

    #expect(Self.resolve(StandardChords.open, in: fixture) == .unbound)
  }
}
