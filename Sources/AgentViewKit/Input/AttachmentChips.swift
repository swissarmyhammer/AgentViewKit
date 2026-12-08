import AppKit
import CoreTransferable
import EditorCommandsUI
import EditorStyle
import EditorSwiftUI
import EditorTheme
import FoundationModelsACPClient
import ImageIO
import SwiftUI
import UniformTypeIdentifiers
import os

/// The row of the files that the composer attaches to the next prompt
/// (plan.md §9 D).
///
/// The row shows one ``AttachmentChip`` for each attachment, with a remove
/// button that drops the attachment from the binding. Under a window root
/// `.commandScope` of EditorKit, the remove is one entry on the window undo
/// stack, with the typing of the composer: ⌘Z puts the attachment back at
/// its old position, and ⇧⌘Z takes it out again. While the row is disabled,
/// ⌘Z and ⇧⌘Z do not change the list. In a ``PromptInputView``, the entries
/// stay while the composer stays. A row outside a composer keeps its entries
/// while the row stays.
///
/// The row reads the prompt capabilities of the agent from the connection
/// model of the environment (``SwiftUI/EnvironmentValues/connectionModel``)
/// each time it draws, and keeps no copy of them. A chip of an attachment
/// that the agent does not accept, such as an image when the agent does not
/// advertise `image`, shows a "not accepted" mark. The prompt does not carry
/// that attachment. With no connection model, the row reads no capability, so
/// each image chip shows the mark.
///
/// ``PromptInputView`` shows the row above its editor while the attachment
/// list is not empty. The composer also accepts a dropped file, a dropped
/// image, and a pasted image. See
/// ``SwiftUI/View/attachmentDropDestination(_:)``.
public struct AttachmentChips: View {
  /// The start of the accessibility identifier of each chip.
  public static let chipIdentifierPrefix = "attachment-chip-"

  /// The start of the accessibility identifier of each remove button.
  public static let removeIdentifierPrefix = "attachment-remove-"

  /// The start of the accessibility identifier of each "not accepted" mark.
  public static let notAcceptedIdentifierPrefix = "attachment-not-accepted-"

  /// The corners of a remove button: a borderless button, whose focus ring
  /// is a small rounded rectangle around its icon.
  static let removeButtonCorners = AgentControlCorners.surface(.small)

  /// The file name, without the extension, of a dropped or pasted image.
  static let imageFileStem = "Image"

  /// The log of the row and of its drop and paste destination.
  fileprivate static let logger = Logger(subsystem: "AgentViewKit", category: "AttachmentChips")

  /// The attachments, in the order to show.
  @Binding var attachments: [Attachment]

  @Environment(\.editorStyle) private var editorStyle
  @Environment(\.editorTheme) private var editorTheme
  @Environment(\.connectionModel) private var connection
  @Environment(\.undoStack) private var undoStack
  @Environment(\.attachmentRemovalUndo) private var composerUndo
  @Environment(\.isEnabled) private var isEnabled

  /// The undo of the remove buttons while the row is not in a composer.
  @State private var ownUndo = AttachmentRemovalUndo()

  /// Makes the row.
  ///
  /// - Parameter attachments: The attachments, in the order to show. A remove
  ///   button removes its attachment from this list, and the window undo
  ///   stack puts it back into this list.
  public init(attachments: Binding<[Attachment]>) {
    _attachments = attachments
  }

  /// The errors of ``writeImage(_:in:)`` and of the load of a pasted image.
  public enum ImageError: Error, Equatable {
    /// The data is not in an image format that ImageIO can read.
    case unknownFormat
    /// The load of a pasted image gave neither data nor an error.
    case noImageData
  }

  /// The accessibility identifier of the chip of an attachment.
  ///
  /// - Parameter id: The identifier of the attachment.
  /// - Returns: The identifier, such as `attachment-chip-file:///a.txt`.
  public static func chipIdentifier(for id: AttachmentID) -> String {
    AccessibilityIdentifier.make(prefix: chipIdentifierPrefix, value: id.rawValue)
  }

  /// The accessibility identifier of the remove button of an attachment.
  ///
  /// - Parameter id: The identifier of the attachment.
  /// - Returns: The identifier, such as `attachment-remove-file:///a.txt`.
  public static func removeIdentifier(for id: AttachmentID) -> String {
    AccessibilityIdentifier.make(prefix: removeIdentifierPrefix, value: id.rawValue)
  }

  /// The accessibility identifier of the "not accepted" mark of an
  /// attachment.
  ///
  /// - Parameter id: The identifier of the attachment.
  /// - Returns: The identifier, such as
  ///   `attachment-not-accepted-file:///a.png`.
  public static func notAcceptedIdentifier(for id: AttachmentID) -> String {
    AccessibilityIdentifier.make(prefix: notAcceptedIdentifierPrefix, value: id.rawValue)
  }

  /// Adds the attachments of dropped or pasted items to a list.
  ///
  /// A file URL becomes ``Attachment/init(url:)``. Image data goes to a new
  /// file in `directory` (see ``writeImage(_:in:)``). The function ignores a
  /// URL that is not a file URL, data that is not an image, and a file that
  /// the list already holds.
  ///
  /// - Parameters:
  ///   - drops: The dropped or pasted items, in order.
  ///   - attachments: The list to add to.
  ///   - directory: The directory for the image files.
  /// - Returns: Whether the function added one or more attachments.
  @discardableResult
  public static func add(
    _ drops: [AttachmentDrop], to attachments: inout [Attachment],
    directory: URL = FileManager.default.temporaryDirectory
  ) -> Bool {
    var added = false
    for drop in drops {
      guard let attachment = attachment(for: drop, directory: directory),
        !attachments.contains(where: { $0.id == attachment.id })
      else { continue }
      attachments.append(attachment)
      added = true
    }
    return added
  }

  /// Writes image data to a new file and returns its attachment.
  ///
  /// The file is `Image.<extension>` in a new subdirectory of `directory`,
  /// so two images never have the same file. The extension comes from the
  /// image format of the data.
  ///
  /// - Parameters:
  ///   - data: The encoded image.
  ///   - directory: The directory for the new subdirectory.
  /// - Returns: The attachment of the new file.
  /// - Throws: ``ImageError/unknownFormat`` when ImageIO cannot read the
  ///   data, or the file system error when the write fails.
  public static func writeImage(_ data: Data, in directory: URL) throws -> Attachment {
    guard let source = CGImageSourceCreateWithData(data as CFData, nil),
      let identifier = CGImageSourceGetType(source),
      let fileExtension = UTType(identifier as String)?.preferredFilenameExtension
    else { throw ImageError.unknownFormat }
    let folder = directory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let url = folder.appending(path: imageFileStem).appendingPathExtension(fileExtension)
    try data.write(to: url, options: .atomic)
    return Attachment(url: url)
  }

  /// The attachment of one dropped or pasted item.
  ///
  /// - Parameters:
  ///   - drop: The item.
  ///   - directory: The directory for an image file.
  /// - Returns: The attachment, or `nil` when the item is not a file or an
  ///   image.
  private static func attachment(for drop: AttachmentDrop, directory: URL) -> Attachment? {
    switch drop {
    case .file(let url):
      guard url.isFileURL else {
        logger.debug("A dropped URL is not a file URL. The composer does not attach it.")
        return nil
      }
      return Attachment(url: url)
    case .image(let data):
      do {
        return try writeImage(data, in: directory)
      } catch {
        logger.error("The composer cannot attach an image: \(error.localizedDescription)")
        return nil
      }
    }
  }

  public var body: some View {
    // The row reads the capabilities from the model at each draw, so a new
    // `initialize` answer or a second connection changes the marks at once.
    let capabilities = connection?.promptCapabilities
    EditorScrollView(.horizontal) {
      HStack(spacing: editorStyle.spacing.s) {
        ForEach(attachments) { attachment in
          HStack(spacing: editorStyle.spacing.xs) {
            AttachmentChip(attachment)
              .accessibilityElement(children: .combine)
              .accessibilityIdentifier(Self.chipIdentifier(for: attachment.id))
            if !PromptContent.isAccepted(attachmentAt: attachment.url, by: capabilities) {
              notAcceptedMark(for: attachment)
            }
            EditorToolbarButton(
              String(localized: "Remove \(attachment.name)", bundle: .module), systemImage: AgentSymbol.remove
            ) {
              remove(attachment.id)
            }
            .editorButtonCaptions(.hidden)
            .accessibilityIdentifier(Self.removeIdentifier(for: attachment.id))
            .agentControlScope(Self.removeIdentifier(for: attachment.id), corners: Self.removeButtonCorners)
          }
        }
      }
    }
    .scrollIndicators(.hidden)
    .onChange(of: !isEnabled, initial: true) { _, isDisabled in
      rowDisabledDidChange(isDisabled)
    }
  }

  /// Removes an attachment from the binding, as one entry of the window
  /// undo stack.
  ///
  /// - Parameter id: The identifier of the attachment to remove.
  private func remove(_ id: AttachmentID) {
    removalUndo.remove(id, from: $attachments, on: undoStack)
  }

  /// The undo of the remove buttons: the object of the composer above, or
  /// the own object of a row outside a composer.
  private var removalUndo: AttachmentRemovalUndo {
    composerUndo ?? ownUndo
  }

  /// Makes the own undo object of a row outside a composer refuse its
  /// entries while the row is disabled. A composer sets the refusal of its
  /// own object.
  ///
  /// - Parameter isDisabled: Whether the row is disabled.
  private func rowDisabledDidChange(_ isDisabled: Bool) {
    ownUndo.isRefusing = isDisabled
  }

  /// The mark that tells that the agent does not accept an attachment, so
  /// the prompt does not carry it.
  ///
  /// - Parameter attachment: The attachment that the agent does not accept.
  /// - Returns: The mark.
  private func notAcceptedMark(for attachment: Attachment) -> some View {
    Label(String(localized: "Not accepted", bundle: .module), systemImage: EditorSymbol.severity(.warning).systemImage)
      .labelStyle(.iconOnly)
      .foregroundStyle(editorTheme.severityWarning)
      .help(
        String(
          localized: "The agent does not accept this kind of file. The prompt does not send it.",
          bundle: .module)
      )
      .accessibilityLabel(
        String(localized: "The agent does not accept \(attachment.name)", bundle: .module)
      )
      .accessibilityIdentifier(Self.notAcceptedIdentifier(for: attachment.id))
  }
}

/// One item that the user drops on, or pastes into, the composer.
public nonisolated enum AttachmentDrop: Transferable, Sendable, Hashable {
  /// A file, or a URL that ``AttachmentChips/add(_:to:directory:)`` ignores
  /// when it is not a file URL.
  case file(URL)

  /// Encoded image data, such as an image from a browser.
  case image(Data)

  /// A URL comes before the image data, so a dropped image file stays a
  /// file.
  public static var transferRepresentation: some TransferRepresentation {
    ProxyRepresentation(importing: { (url: URL) in AttachmentDrop.file(url) })
    DataRepresentation(importedContentType: .image) { data in AttachmentDrop.image(data) }
  }
}

extension View {
  /// Adds the files and the images that the user drops on the view or
  /// pastes into it to a list of attachments (plan.md §9 D).
  ///
  /// A dropped file becomes one attachment. A dropped or pasted image goes
  /// to a new temporary file first. ``PromptInputView`` applies this
  /// modifier to the full composer. In a composer, after a drop or a paste,
  /// the undo entries of the remove buttons of the files that the drop or the
  /// paste added leave the window undo stack, because their undo cannot add
  /// a file that the list holds.
  ///
  /// - Parameter attachments: The list to add to.
  /// - Returns: The view that accepts drops and image pastes.
  public func attachmentDropDestination(_ attachments: Binding<[Attachment]>) -> some View {
    modifier(AttachmentDropDestination(attachments: attachments))
  }
}

/// The modifier of ``SwiftUI/View/attachmentDropDestination(_:)``.
private struct AttachmentDropDestination: ViewModifier {
  /// The list to add to.
  @Binding var attachments: [Attachment]

  @Environment(\.attachmentRemovalUndo) private var removalUndo

  func body(content: Content) -> some View {
    content
      .dropDestination(for: AttachmentDrop.self) { drops, _ in
        add(drops)
      }
      .onPasteCommand(of: [.image]) { providers in
        Task { await paste(providers) }
      }
  }

  /// Adds the attachments of dropped or pasted items to the list, and takes
  /// the undo entries of the remove buttons of the added files off the
  /// window undo stack.
  ///
  /// - Parameter drops: The dropped or pasted items, in order.
  /// - Returns: Whether the list got one or more attachments.
  @discardableResult
  private func add(_ drops: [AttachmentDrop]) -> Bool {
    guard let removalUndo else { return AttachmentChips.add(drops, to: &attachments) }
    return removalUndo.add(drops, to: &attachments)
  }

  /// Adds the images of pasted items.
  ///
  /// A pasted item whose image does not load adds nothing. The paste logs
  /// the error of the load, as a drop logs an image that it cannot attach,
  /// and goes on with the other items.
  ///
  /// - Parameter providers: The providers of the pasted items.
  private func paste(_ providers: [NSItemProvider]) async {
    for provider in providers {
      do {
        let data = try await AttachmentChips.imageData(of: provider)
        add([.image(data)])
      } catch {
        AttachmentChips.logger.error("The composer cannot load a pasted image: \(error.localizedDescription)")
      }
    }
  }
}

extension AttachmentChips {
  /// Loads the image data of a pasted item.
  ///
  /// - Parameter provider: The provider of the item.
  /// - Returns: The encoded image.
  /// - Throws: The error of the load, or ``ImageError/noImageData`` when the
  ///   load gives neither data nor an error.
  static func imageData(of provider: NSItemProvider) async throws -> Data {
    try await withCheckedThrowingContinuation { continuation in
      _ = provider.loadDataRepresentation(for: .image) { data, error in
        continuation.resume(with: Result { try loadedImage(data, error: error) })
      }
    }
  }

  /// The image data of a finished load.
  ///
  /// - Parameters:
  ///   - data: The data of the load, or `nil`.
  ///   - error: The error of the load, or `nil`.
  /// - Returns: `data`.
  /// - Throws: `error`, or ``ImageError/noImageData`` when the load gives
  ///   neither data nor an error.
  nonisolated private static func loadedImage(_ data: Data?, error: (any Error)?) throws -> Data {
    if let error { throw error }
    guard let data else { throw ImageError.noImageData }
    return data
  }
}

#Preview("Attachment chips") {
  @Previewable @State var attachments = PreviewFixtures.attachments
  AttachmentChips(attachments: $attachments)
}
