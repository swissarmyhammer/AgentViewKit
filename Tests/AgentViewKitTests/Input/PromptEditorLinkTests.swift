import Testing

@testable import AgentViewKit

/// The connection of an editor to the link of its composer
/// (``PromptEditorLink``, card ^czkyymx): an editor that goes away
/// disconnects, so the commands of the composer do not read a dead editor.
@MainActor struct PromptEditorLinkTests {
  /// An owner of a connection: an object whose identity names one editor.
  final class Editor {}

  /// Connects `owner` to `link`, with an editor whose text is `text`.
  ///
  /// - Parameters:
  ///   - link: The link.
  ///   - owner: The editor that connects.
  ///   - text: The text of the editor.
  static func connect(_ link: PromptEditorLink, owner: Editor, text: String) {
    link.connect(owner: ObjectIdentifier(owner), text: { text }, push: {}, pull: {})
  }

  @Test func anEditorThatDisconnectsLeavesNoText() {
    let link = PromptEditorLink()
    let editor = Editor()
    Self.connect(link, owner: editor, text: "draft")
    link.disconnect(owner: ObjectIdentifier(editor))
    #expect(link.plainText == nil)
  }

  @Test func anOldEditorThatDisconnectsKeepsTheNewEditor() {
    let link = PromptEditorLink()
    let old = Editor()
    let new = Editor()
    Self.connect(link, owner: old, text: "old")
    Self.connect(link, owner: new, text: "new")
    link.disconnect(owner: ObjectIdentifier(old))
    #expect(link.plainText == "new")
  }
}
