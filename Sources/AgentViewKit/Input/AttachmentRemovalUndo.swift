import EditorCommands
import EditorCommandsUI
import Foundation
import SwiftUI

/// The undo of the remove buttons of one attachment list (the decision of
/// the user, 2026-12-07).
///
/// A remove pushes one entry on the window undo stack of EditorKit
/// (`\.undoStack`). The editor of the composer (``EditorKitPromptEditor``)
/// puts its typing on the same stack. Thus the window has one history: ⌘Z
/// undoes the newest text edit or remove, and ⇧⌘Z redoes them in the order of
/// the changes. The Edit menu shows "Undo Remove Attachment", as Mail does for
/// an attachment that the user removes from a draft.
///
/// The undo puts the attachment back at its old position. When the list is
/// shorter than that position, the undo puts the attachment at the end. The
/// redo takes the attachment out again. An undo or a redo that cannot apply,
/// because a change outside the stack put the file back or took it out,
/// throws. The stack then takes the entry off, so ⌘Z never stops at an undo
/// that changes nothing (EditorKit WindowUndo.md, "An entry that cannot run
/// goes away").
///
/// Each list has its own object, and each entry has the undo source of its
/// object and of its file (``source(for:)``). Thus the object takes the
/// entries of a file off the stack (``forget(_:)``), and the entries of the
/// other lists of the window stay:
///
/// - After a send or a consume, for each file that the prompt took. Thus an
///   undo after a send never puts back an attachment that the prompt sent.
/// - After a drop or a paste, for each file that the drop or the paste added.
///   The undo of such an entry cannot add a file that the list holds.
///
/// When the object goes away, its entries leave the stack on the next pass of
/// the main run loop, as the entries of an EditorKit editor leave when its
/// model goes away. ``PromptInputView`` keeps its object in its state, so the
/// entries stay while the composer stays.
///
/// While ``isRefusing`` is `true`, the stack refuses the entries: ⌘Z and ⇧⌘Z
/// change no list, and the entries keep their place. The composer refuses
/// while it is disabled, while it waits for the submit hook, and while its
/// session is closed.
///
/// With no window undo stack, a remove takes the attachment out and pushes no
/// entry.
final class AttachmentRemovalUndo {
  /// The errors of an undo or a redo that cannot apply.
  enum UndoError: Error, Equatable {
    /// The list holds the file again, so an undo cannot put it back.
    case fileInList(URL)
    /// The list does not hold the file, so a redo cannot take it out.
    case fileNotInList(URL)
  }

  /// The start of the undo source of each entry of each object.
  private static let sourcePrefix = "AgentViewKit.attachmentRemoval."

  /// The title of each entry. The Edit menu shows "Undo Remove Attachment"
  /// and "Redo Remove Attachment".
  static var title: String {
    String(localized: "Remove Attachment", bundle: .module)
  }

  /// The start of the undo source of each entry of this object. The file URL
  /// of the attachment follows it.
  private let ownPrefix = sourcePrefix + UUID().uuidString + ":"

  /// The window undo stack of the newest push, or `nil` before the first
  /// push.
  private weak var stack: WindowUndoStack?

  /// Whether the stack refuses the entries of this object for now.
  var isRefusing = false

  /// Makes the object of one attachment list.
  init() {}

  /// Takes the entries of this object off the stack on the next pass of the
  /// main run loop, outside the SwiftUI update that releases the object.
  isolated deinit {
    guard let stack else { return }
    let prefix = ownPrefix
    RunLoop.main.perform {
      MainActor.assumeIsolated {
        _ = stack.removeAll { $0.source.rawValue.hasPrefix(prefix) }
      }
    }
  }

  /// The undo source of the entries of this object for the attachments of a
  /// file.
  ///
  /// - Parameter url: The file of the attachment.
  /// - Returns: The source, such as
  ///   `AgentViewKit.attachmentRemoval.<object>:file:///a.txt`.
  func source(for url: URL) -> UndoSourceID {
    UndoSourceID(ownPrefix + url.absoluteString)
  }

  /// Removes an attachment from the list, and pushes the entry that puts it
  /// back.
  ///
  /// - Parameters:
  ///   - id: The identifier of the attachment to remove. When the list does
  ///     not hold it, the function changes nothing and pushes no entry.
  ///   - attachments: The attachment list.
  ///   - stack: The window undo stack, or `nil` for no undo.
  func remove(_ id: AttachmentID, from attachments: Binding<[Attachment]>, on stack: WindowUndoStack?) {
    guard let index = attachments.wrappedValue.firstIndex(where: { $0.id == id }) else { return }
    let attachment = attachments.wrappedValue.remove(at: index)
    guard let stack else { return }
    self.stack = stack
    stack.push(
      title: Self.title, source: source(for: attachment.url),
      undo: { try Self.restore(attachment, at: index, in: attachments) },
      redo: { try Self.take(attachment.url, from: attachments) },
      isRefused: { [weak self] in self?.isRefusing ?? false })
  }

  /// Takes the entries of this object for each file off the stack.
  ///
  /// The entries of other files, of other objects and of other sources, such
  /// as the typing of the editor, stay.
  ///
  /// - Parameter urls: The files.
  func forget(_ urls: some Sequence<URL>) {
    guard let stack else { return }
    let sources = Set(urls.map(source(for:)))
    stack.removeAll { sources.contains($0.source) }
  }

  /// Adds the attachments of dropped or pasted items to a list
  /// (``AttachmentChips/add(_:to:directory:)``), and takes the entries of the
  /// added files off the stack. The entries of the files that the list held
  /// before stay.
  ///
  /// - Parameters:
  ///   - drops: The dropped or pasted items, in order.
  ///   - attachments: The list to add to.
  ///   - directory: The directory for the image files.
  /// - Returns: Whether the function added one or more attachments.
  @discardableResult
  func add(
    _ drops: [AttachmentDrop], to attachments: inout [Attachment],
    directory: URL = FileManager.default.temporaryDirectory
  ) -> Bool {
    let urlsBefore = Set(attachments.map(\.url))
    let added = AttachmentChips.add(drops, to: &attachments, directory: directory)
    forget(attachments.map(\.url).filter { !urlsBefore.contains($0) })
    return added
  }

  /// Puts a removed attachment back into the list, at its old position or at
  /// the end of a shorter list.
  ///
  /// - Parameters:
  ///   - attachment: The removed attachment.
  ///   - index: The old position of the attachment.
  ///   - attachments: The attachment list.
  /// - Throws: ``UndoError/fileInList(_:)`` when the list holds the file
  ///   again.
  private static func restore(_ attachment: Attachment, at index: Int, in attachments: Binding<[Attachment]>)
    throws
  {
    guard !attachments.wrappedValue.contains(where: { $0.url == attachment.url }) else {
      throw UndoError.fileInList(attachment.url)
    }
    attachments.wrappedValue.insert(attachment, at: min(index, attachments.wrappedValue.count))
  }

  /// Takes the attachment of a file out of the list again.
  ///
  /// - Parameters:
  ///   - url: The file of the attachment.
  ///   - attachments: The attachment list.
  /// - Throws: ``UndoError/fileNotInList(_:)`` when the list does not hold
  ///   the file.
  private static func take(_ url: URL, from attachments: Binding<[Attachment]>) throws {
    guard attachments.wrappedValue.contains(where: { $0.url == url }) else {
      throw UndoError.fileNotInList(url)
    }
    attachments.wrappedValue.removeAll { $0.url == url }
  }
}

extension EnvironmentValues {
  /// The undo of the remove buttons of the attachment list of the composer
  /// above, or `nil` outside a composer. ``PromptInputView`` sets it, so its
  /// chip row, its drop destination and its send use one object.
  @Entry var attachmentRemovalUndo: AttachmentRemovalUndo? = nil
}
