@testable import AgentViewKit
import AgentViewKitTestSupport
import AppKit
import EditorCommands
import EditorTestSupport
import Foundation
import Testing

/// Tests for Attach Files… (`agent.attachFiles`) and Paste as Attachment
/// (`agent.pasteAttachment`) at the scope of the composer (cards ^hntajd7
/// and ^rzf0y6k).
///
/// Each test registers the commands of the composer with an attachment list
/// that records what the commands add, a pasteboard of its own, and an open
/// panel that gives fixed files. No test shows a window or waits.
@MainActor struct ComposerAttachmentCommandsTests {
  /// The attachment list of a test: it records each add.
  final class AddedDrops {
    /// The drops of each add, in order.
    var drops: [AttachmentDrop] = []
  }

  /// The objects of one test.
  struct Fixture {
    /// The registry with the thread scope and the composer scope.
    var registry: CommandRegistry
    /// The path of the composer scope.
    let composer: FocusPath
    /// The pasteboard that Paste as Attachment reads.
    let pasteboard: NSPasteboard
    /// What the commands added.
    let added: AddedDrops
  }

  /// A file that the tests attach. The commands do not read it.
  static let file = URL(filePath: "/tmp/ComposerAttachmentCommandsTests/notes.txt")

  /// A second file that the tests attach.
  static let secondFile = URL(filePath: "/tmp/ComposerAttachmentCommandsTests/plan.md")

  /// The text that a test puts on the pasteboard.
  static let text = "Some text"

  /// Makes the composer of ``ComposerCommandRegistrationTests`` with the
  /// attachment commands, a new pasteboard and an open panel that gives
  /// `chosen`.
  ///
  /// - Parameter chosen: The files that the open panel gives.
  /// - Returns: The fixture.
  static func makeFixture(chosen: [URL] = []) -> Fixture {
    var base = ComposerCommandRegistrationTests.makeFixture(state: ComposerCommandRegistrationTests.idle)
    let pasteboard = NSPasteboard.withUniqueName()
    let added = AddedDrops()
    let attachments = ComposerAttachments(
      pasteboard: pasteboard, chooseFiles: { chosen },
      add: { drops in
        added.drops += drops
        return !drops.isEmpty
      })
    ComposerCommandRegistration.register(
      base.target, at: base.composer, into: &base.registry, attachments: attachments)
    return Fixture(registry: base.registry, composer: base.composer, pasteboard: pasteboard, added: added)
  }

  // MARK: - Paste as Attachment

  @Test func pasteAsAttachmentAddsAFileOfThePasteboard() {
    let fixture = Self.makeFixture()
    fixture.pasteboard.writeObjects([Self.file as NSURL])

    _ = fixture.registry.perform(.pasteAttachment, at: fixture.composer)

    #expect(fixture.added.drops == [.file(Self.file)])
  }

  @Test func pasteAsAttachmentAddsAnImageOfThePasteboard() throws {
    let fixture = Self.makeFixture()
    let image = try TestImage.makePNGData()
    fixture.pasteboard.setData(image, forType: .png)

    _ = fixture.registry.perform(.pasteAttachment, at: fixture.composer)

    #expect(fixture.added.drops == [.image(image)])
  }

  /// A production change that fails this test: Paste as Attachment takes
  /// ⌘V from the editor while the pasteboard holds only text.
  @Test func pasteAsAttachmentIsNotAvailableWithOnlyTextOnThePasteboard() throws {
    let fixture = Self.makeFixture()
    fixture.pasteboard.setString(Self.text, forType: .string)

    let availability = try CommandTestSupport.availability(
      of: .pasteAttachment, at: fixture.composer, in: fixture.registry)

    #expect(!availability.isAvailable)
  }

  /// A production change that fails this test: Paste as Attachment takes
  /// ⌘V while the pasteboard holds text together with an image of the
  /// same selection, so the person gets a picture in place of the text.
  @Test func pasteAsAttachmentIsNotAvailableWithTextAndAnImageOnThePasteboard() throws {
    let fixture = Self.makeFixture()
    fixture.pasteboard.declareTypes([.string, .png], owner: nil)
    fixture.pasteboard.setString(Self.text, forType: .string)
    fixture.pasteboard.setData(try TestImage.makePNGData(), forType: .png)

    let availability = try CommandTestSupport.availability(
      of: .pasteAttachment, at: fixture.composer, in: fixture.registry)

    #expect(!availability.isAvailable)
  }

  @Test func commandVIsPasteAsAttachmentWhileThePasteboardHoldsAFile() {
    let fixture = Self.makeFixture()
    fixture.pasteboard.writeObjects([Self.file as NSURL])

    #expect(
      fixture.registry.resolveKey(ComposerAttachmentCommands.pasteKey.asSequence, mode: .cua, at: fixture.composer)
        == .command(.pasteAttachment, scope: fixture.composer))
  }

  /// With only text on the pasteboard, ⌘V goes on to the paste of the
  /// editor: the composer scope does not take it.
  @Test func commandVGoesOnWithOnlyTextOnThePasteboard() {
    let fixture = Self.makeFixture()
    fixture.pasteboard.setString(Self.text, forType: .string)

    #expect(
      fixture.registry.resolveKey(ComposerAttachmentCommands.pasteKey.asSequence, mode: .cua, at: fixture.composer)
        != .command(.pasteAttachment, scope: fixture.composer))
  }

  // MARK: - Attach Files…

  @Test func attachFilesAddsTheFilesOfTheOpenPanel() {
    let fixture = Self.makeFixture(chosen: [Self.file, Self.secondFile])

    _ = fixture.registry.perform(.attachFiles, at: fixture.composer)

    #expect(fixture.added.drops == [.file(Self.file), .file(Self.secondFile)])
  }

  @Test func attachFilesWithNoChoiceAddsNothing() {
    let fixture = Self.makeFixture(chosen: [])

    _ = fixture.registry.perform(.attachFiles, at: fixture.composer)

    #expect(fixture.added.drops.isEmpty)
  }

  /// Attach Files… has no default key: the key is the choice of the user
  /// (D137 (b)). A production change that fails this test: a default key
  /// comes back before that decision.
  @Test func attachFilesHasNoDefaultKey() throws {
    let fixture = Self.makeFixture()

    let definition = try #require(fixture.registry.definition(for: .attachFiles, at: fixture.composer))
    #expect(definition.keys.isEmpty)
  }

  /// A production change that fails this test: the composer registers the
  /// attachment commands while the host turns the group `compose` off.
  @Test(arguments: [CommandID.attachFiles, .pasteAttachment])
  func anAttachmentCommandIsNotAtTheComposerScopeWhileTheComposeGroupIsOff(_ id: CommandID) {
    var base = ComposerCommandRegistrationTests.makeFixture(state: ComposerCommandRegistrationTests.idle)
    let attachments = ComposerAttachments(pasteboard: .withUniqueName(), chooseFiles: { [] }, add: { _ in true })

    ComposerCommandRegistration.register(
      base.target, at: base.composer, into: &base.registry, groupsOff: [.compose], attachments: attachments)

    #expect(base.registry.definition(for: id, at: base.composer) == nil)
  }
}
