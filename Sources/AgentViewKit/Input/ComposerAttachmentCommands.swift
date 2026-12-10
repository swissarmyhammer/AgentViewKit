import AppKit
import EditorCommands
import SwiftUI
import UniformTypeIdentifiers

// The attachment commands of the composer (cards ^hntajd7 and ^rzf0y6k),
// at the scope of the editor of the composer, with the other commands of
// the composer (``ComposerCommandRegistration``):
//
// | Command | Id | Key | Available |
// | --- | --- | --- | --- |
// | Attach Files… | `agent.attachFiles` | none yet | always |
// | Paste as Attachment | `agent.pasteAttachment` | Command-V | while the pasteboard holds a file URL or an image |
//
// Attach Files… is in the File menu, as in Mail. It shows an open panel
// with multiple selection and the button title Attach (HIG File management),
// and adds the chosen files to the attachments of the composer.
//
// Paste as Attachment adds the files and the images of the pasteboard. A
// file URL comes before the image data of the same item, so a copied image
// file stays a file, as for a drop. While the pasteboard holds only text,
// the command is not available, and Command-V goes on to the paste of the
// editor.

extension CommandID {
  /// `agent.attachFiles`: Attach Files…. It shows an open panel and adds the
  /// chosen files to the attachments of the composer.
  static let attachFiles = CommandID(AgentCommandVerb.idPrefix + "attachFiles")

  /// `agent.pasteAttachment`: Paste as Attachment. It adds the files and
  /// the images of the pasteboard to the attachments of the composer.
  static let pasteAttachment = CommandID(AgentCommandVerb.idPrefix + "pasteAttachment")
}

/// The attachment list of a composer, which Attach Files… and Paste as
/// Attachment add to, and the system objects that they read.
struct ComposerAttachments {
  /// The pasteboard that Paste as Attachment reads.
  let pasteboard: NSPasteboard

  /// Asks the person for files, such as with an open panel. It returns the
  /// chosen files, or no file when the person cancels.
  let chooseFiles: @MainActor () -> [URL]

  /// Adds dropped or pasted items to the attachments. It returns whether
  /// the list got one or more attachments.
  let add: @MainActor ([AttachmentDrop]) -> Bool
}

/// The values and the definitions of the attachment commands of the
/// composer.
enum ComposerAttachmentCommands {
  /// The key of Paste as Attachment: Command-V, at the scope of the editor.
  static let pasteKey: KeyChord = "⌘V"

  /// The place of Attach Files… in the File menu.
  static let attachFilesMenu = MenuPlacement(path: .file, group: "agentAttachment", order: 0)

  /// The options that read only file URLs from a pasteboard.
  static let fileURLsOnly: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true]

  /// The definitions of Attach Files… and Paste as Attachment, which act on
  /// `attachments`.
  ///
  /// - Parameter attachments: The attachment list of the composer.
  /// - Returns: The definitions.
  static func definitions(for attachments: ComposerAttachments) -> [CommandDefinition] {
    [
      .kitAction(
        KitCommandPresentation(
          id: .attachFiles, title: String(localized: "Attach Files…", bundle: .module), icon: AgentSymbol.attach,
          menu: attachFilesMenu,
          // Open choice, which waits for the user's decision: ⇧⌘A as in Mail,
          // at the composer scope only. A kit key with ⌃⌘ is not free (D137 (b);
          // ⌃⌘A is Archive of KanbanViewKit).
          key: nil)
      ) { _ = attachments.add(attachments.chooseFiles().map(AttachmentDrop.file)) },
      .kitAction(
        KitCommandPresentation(
          id: .pasteAttachment, title: String(localized: "Paste as Attachment", bundle: .module),
          icon: AgentSymbol.attach, key: pasteKey),
        unavailable: .noAttachmentToPaste, isAvailable: { hasAttachment(on: attachments.pasteboard) }
      ) { _ = attachments.add(drops(on: attachments.pasteboard)) },
    ]
  }

  /// Tells if `pasteboard` holds a file URL, or an image with no text.
  ///
  /// An app that copies text (for example cells of a spreadsheet, or rich
  /// text) can also write an image of the same selection. Then the person
  /// means to paste the text, so an image with text is no attachment, and
  /// ⌘V goes on to the paste of the editor.
  ///
  /// - Parameter pasteboard: The pasteboard.
  /// - Returns: `true` when Paste as Attachment has something to add.
  static func hasAttachment(on pasteboard: NSPasteboard) -> Bool {
    if pasteboard.canReadObject(forClasses: [NSURL.self], options: fileURLsOnly) { return true }
    return imageType(on: pasteboard) != nil && pasteboard.availableType(from: [.string]) == nil
  }

  /// The items of `pasteboard` that Paste as Attachment adds: each file
  /// URL, or else the image of the pasteboard.
  ///
  /// - Parameter pasteboard: The pasteboard.
  /// - Returns: The items, in the order of the pasteboard.
  static func drops(on pasteboard: NSPasteboard) -> [AttachmentDrop] {
    let files = pasteboard.readObjects(forClasses: [NSURL.self], options: fileURLsOnly) as? [URL] ?? []
    guard files.isEmpty else { return files.map(AttachmentDrop.file) }
    guard let type = imageType(on: pasteboard), let data = pasteboard.data(forType: type) else { return [] }
    return [.image(data)]
  }

  /// The first type of `pasteboard` that is an image type.
  ///
  /// - Parameter pasteboard: The pasteboard.
  /// - Returns: The type, or `nil` when the pasteboard holds no image.
  private static func imageType(on pasteboard: NSPasteboard) -> NSPasteboard.PasteboardType? {
    pasteboard.types?.first { type in UTType(type.rawValue)?.conforms(to: .image) == true }
  }

  /// Shows an open panel with multiple selection and the button title
  /// Attach, and returns the chosen files.
  ///
  /// - Returns: The chosen files, or no file when the person cancels.
  static func chooseFilesInOpenPanel() -> [URL] {
    let panel = NSOpenPanel()
    panel.allowsMultipleSelection = true
    panel.canChooseFiles = true
    panel.canChooseDirectories = false
    panel.prompt = String(localized: "Attach", bundle: .module)
    return panel.runModal() == .OK ? panel.urls : []
  }
}

/// How Attach Files… asks the person for files.
struct ComposerFileChooser {
  /// The chooser that shows an open panel with multiple selection and the
  /// button title Attach (``ComposerAttachmentCommands/chooseFilesInOpenPanel()``).
  static let openPanel = ComposerFileChooser(choose: ComposerAttachmentCommands.chooseFilesInOpenPanel)

  /// Asks for files. It returns the chosen files, or no file when the
  /// person cancels.
  let choose: @MainActor () -> [URL]
}

extension EnvironmentValues {
  /// How Attach Files… asks the person for files: an open panel
  /// (``ComposerFileChooser/openPanel``). A test gives a chooser that
  /// returns fixed files, so that no modal panel shows.
  @Entry var composerFileChooser = ComposerFileChooser.openPanel
}

nonisolated extension Availability {
  /// The availability of Paste as Attachment while the pasteboard holds no
  /// file, and no image without text.
  static var noAttachmentToPaste: Availability {
    .unavailable(reason: String(localized: "The Clipboard has no file or image.", bundle: .module))
  }
}
