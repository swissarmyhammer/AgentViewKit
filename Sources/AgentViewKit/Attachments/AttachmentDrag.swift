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
enum AttachmentDrag {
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
  /// (``AttachmentDrag``).
  ///
  /// - Parameter attachment: The file of the view.
  /// - Returns: A view whose drag gives the file.
  func attachmentDragSource(_ attachment: Attachment) -> some View {
    onDrag { AttachmentDrag.itemProvider(for: attachment) }
  }
}
