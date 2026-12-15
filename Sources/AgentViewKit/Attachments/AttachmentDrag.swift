import Foundation
import SwiftUI

/// The drag of a file out of a thread (HIG Drag and drop: "As much as
/// possible, support drag and drop throughout your app"; card ^twkd2yt).
///
/// A file chip, a file of a tool call and an image of a message drag their
/// file: the item provider holds the file URL, so the Finder, Mail and each
/// other app that takes a file drop get the file. Copy of the attachment
/// (``AgentAttachmentVerb/copyAttachment``) puts the same URL on the
/// pasteboard, so a person who cannot drag has the same result.
///
/// Only an existing local file drags. A web address, and the missing file of
/// a failed chip (``BlobResourceView``), give a drop target nothing to take,
/// so such a view is no drag source.
enum AttachmentDrag {
  /// Tells if the file of `attachment` can be dragged: its URL is a file URL
  /// and the file exists.
  ///
  /// - Parameter attachment: The file of the view.
  /// - Returns: `true` for an existing local file.
  static func canDrag(_ attachment: Attachment) -> Bool {
    attachment.url.isFileURL && FileManager.default.fileExists(atPath: attachment.url.path(percentEncoded: false))
  }

  /// The item provider of the drag of `attachment`: its URL, with the name of
  /// the file as the suggested name.
  ///
  /// - Parameter attachment: The dragged file.
  /// - Returns: The item provider.
  static func itemProvider(for attachment: Attachment) -> NSItemProvider {
    let provider = NSItemProvider(object: attachment.url as NSURL)
    provider.suggestedName = attachment.name
    return provider
  }
}

extension View {
  /// Makes this view a drag source of the file of `attachment`
  /// (``AttachmentDrag``), when the file can be dragged
  /// (``AttachmentDrag/canDrag(_:)``).
  ///
  /// - Parameter attachment: The file of the view.
  /// - Returns: A view whose drag gives the file, or this view when the file
  ///   cannot be dragged.
  @ViewBuilder
  func attachmentDragSource(_ attachment: Attachment) -> some View {
    if AttachmentDrag.canDrag(attachment) {
      onDrag { AttachmentDrag.itemProvider(for: attachment) }
    } else {
      self
    }
  }
}
