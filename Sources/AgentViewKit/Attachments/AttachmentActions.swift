import EditorInspector
import EditorStyle
import EditorSwiftUI
import SwiftUI
import UniformTypeIdentifiers

/// The file actions of the inspector and of an artifact (plan.md §3.6):
/// Open, Reveal in Finder, Share and Save.
///
/// The row has no button for Inspect: the row is in the inspector, or on an
/// artifact, and Inspect is in the context menu, the File menu and the
/// palette (D191).
///
/// Each button is the EditorKit command button (`EditorToolbarButton`) of an
/// ``AgentAttachmentVerb`` of the nearest attachment scope
/// (``SwiftUI/View/agentAttachmentScope(_:)``, AVK-11): its title, its symbol,
/// its enabled state and its tooltip come from the registry at the path of
/// the scope, and a press runs the command there. Thus a button, the context
/// menu of the attachment and the command palette run the same command on
/// the same files (``AgentAttachmentCommand/attachments``). In a block of
/// an ``AttachmentInspector``, that is the file of the block alone. A button
/// is disabled when its verb cannot run on each file of the command. With the
/// group ``AgentCommandGroup/attachment`` off, the view shows no button.
struct AttachmentActions: View {
  /// The accessibility identifiers of each action, in display order.
  ///
  /// - Parameter prefix: The start of each identifier.
  /// - Returns: The identifiers.
  static func identifiers(prefix: String) -> [String] {
    AgentAttachmentVerb.buttonVerbs.map { $0.identifier(prefix: prefix) }
  }

  /// The start of the accessibility identifier of each action.
  let identifierPrefix: String

  @Environment(\.agentCommandGroupsOff) private var groupsOff

  var body: some View {
    if !groupsOff.contains(.attachment) {
      InspectorActionRow {
        ForEach(AgentAttachmentVerb.buttonVerbs, id: \.self) { verb in
          EditorToolbarButton(command: verb.id)
            .accessibilityIdentifier(verb.identifier(prefix: identifierPrefix))
        }
      }
    }
  }
}

nonisolated extension AgentAttachmentVerb {
  /// The verbs of the buttons of the action row, in order: Open, Reveal in
  /// Finder, Share… and Save…. Quick Look, Inspect and Copy have no button:
  /// their keys, the menus and the context menu run them.
  static var buttonVerbs: [AgentAttachmentVerb] {
    allCases.filter { ![.quickLookAttachment, .inspectAttachment, .copyAttachment].contains($0) }
  }

  /// The accessibility identifier of the button of the verb, such as
  /// `inspector-open`.
  ///
  /// - Parameter prefix: The start of the identifier.
  /// - Returns: The identifier.
  func identifier(prefix: String) -> String {
    "\(prefix)-\(identifierSuffix)"
  }

  /// The end of the accessibility identifier of the button of the verb.
  private var identifierSuffix: String {
    switch self {
    case .openAttachment: "open"
    case .revealAttachment: "reveal"
    case .quickLookAttachment: "quick-look"
    case .copyAttachment: "copy"
    case .shareAttachment: "share"
    case .saveAttachment: "save"
    case .inspectAttachment: "inspect"
    }
  }
}

/// A document that writes a copy of a file, for the file exporter.
nonisolated struct AttachmentDocument: ExportOnlyDocument {
  /// The exporter does not read documents, so any data type is readable.
  static let readableContentTypes: [UTType] = [.data]

  /// The file to copy.
  let url: URL

  /// Makes a document for a file.
  ///
  /// - Parameter url: The file to copy.
  init(url: URL) {
    self.url = url
  }

  /// Reads the file into a file wrapper for the write.
  ///
  /// - Parameter configuration: The write configuration.
  /// - Returns: A file wrapper with the contents of the file.
  /// - Throws: The error of the read.
  func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
    try makeWrapper()
  }

  /// Reads the file into a file wrapper whose preferred name is the name of
  /// the file. A save of several files writes each file in the chosen folder
  /// under this name (`fileExporter(documents:)` gives a document no other
  /// name).
  ///
  /// - Returns: A file wrapper with the contents and the name of the file.
  /// - Throws: The error of the read.
  func makeWrapper() throws -> FileWrapper {
    let wrapper = try FileWrapper(url: url, options: .immediate)
    wrapper.preferredFilename = url.lastPathComponent
    return wrapper
  }
}

// MARK: - Previews

/// The actions of one file of the previews, in the attachment scope of the
/// file.
///
/// The scope runs each press through the recording service of the previews,
/// so that a press in the canvas opens no application, no Finder window and
/// no panel.
private struct AttachmentActionsPreview: View {
  /// The file of the actions.
  let attachment: Attachment

  /// The start of the accessibility identifier of each action.
  let identifierPrefix: String

  var body: some View {
    AttachmentActions(identifierPrefix: identifierPrefix)
      .agentAttachmentScope(attachment)
      .environment(\.attachmentFileService, PreviewFixtures.attachmentFileService)
      .padding()
  }
}

#Preview("A local file: each action is available") {
  AttachmentActionsPreview(attachment: PreviewFixtures.localFileAttachment, identifierPrefix: "preview-local")
}

#Preview("A web page: only Open and Share are available") {
  AttachmentActionsPreview(attachment: PreviewFixtures.webAttachment, identifierPrefix: "preview-web")
}

#Preview("A missing file: no action is available") {
  AttachmentActionsPreview(attachment: PreviewFixtures.sourceFileAttachment, identifierPrefix: "preview-missing")
}
