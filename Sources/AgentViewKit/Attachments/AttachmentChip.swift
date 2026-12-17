import EditorStyle
import EditorSwiftUI
import SwiftUI

/// The chip of an attached file: the one path chip of the kit
/// (``AgentPathChip``, ^n40rcvd).
///
/// The composer row of attached files and the file of a block that failed to
/// write show this chip, and no place shows a file in another look. It has the
/// icon of the file kind, the name and the folder; with less room it drops the
/// folder, then the name, and keeps the icon alone. The whole path is its
/// tooltip and its accessibility value. A press selects the file in the
/// inspector of the environment, and the chip is the scope of its file (a drag
/// source, the context menu and the commands of ``AgentAttachmentVerb``).
///
/// The size of the file is not on the chip: the inspector of the file shows it.
///
/// ``AttachmentView`` shows the face of the chip (``AttachmentFace``) in its
/// own scope, so the file has one scope there.
public struct AttachmentChip: View {
  /// The attached file.
  let attachment: Attachment

  /// The accessibility identifier of the chip, or `nil`.
  let identifier: String?

  /// Makes the chip of a file.
  ///
  /// - Parameters:
  ///   - attachment: The attached file.
  ///   - identifier: The accessibility identifier of the chip, or `nil`.
  public init(_ attachment: Attachment, identifier: String? = nil) {
    self.attachment = attachment
    self.identifier = identifier
  }

  /// The size of a file as text, such as `16 bytes`.
  ///
  /// - Parameter size: The size in bytes, or `nil`.
  /// - Returns: The formatted size, or `nil` when the size is not known.
  public static func sizeText(_ size: Int?) -> String? {
    size.map { Int64($0).formatted(.byteCount(style: .file)) }
  }

  public var body: some View {
    AgentPathChip(path: attachment.url.path(percentEncoded: false), isFolder: false, identifier: identifier)
  }
}

/// The face of the chip of a file inside an ``AttachmentView``: the path chip
/// with no scope of its own, because the view is the scope of its file. It
/// reports the corners of the chip (``AttachmentSurfaceCornersKey``), so the
/// selectable surface of the view has the shape of the chip.
struct AttachmentFace: View {
  /// The attached file.
  let attachment: Attachment

  var body: some View {
    PathChip(
      attachment.url.path(percentEncoded: false), isFolder: false,
      icon: FileTypeIcon.icon(path: attachment.url.path(percentEncoded: false), isFolder: false, kind: .document)
    )
    .preference(key: AttachmentSurfaceCornersKey.self, value: .capsule)
  }
}

#Preview("Attachment chip") {
  HStack {
    ForEach(PreviewFixtures.attachments) { attachment in
      AttachmentChip(attachment)
    }
  }
}
