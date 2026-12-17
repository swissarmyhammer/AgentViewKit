import AppKit
import EditorCommands
import EditorCommandsUI
import EditorSwiftUI
import OSLog
import SwiftUI

/// The focus scope of one attachment, with its commands (AVK-11, D108).
///
/// The modifier adds the segment `agentAttachment:<id>` to the path of the
/// enclosing scope, or starts a root path when there is none. It gives the
/// ``Attachment`` as the subject of that segment, and registers one
/// ``AgentAttachmentVerb`` command for each verb at that path. It is an item
/// scope (``AgentItemScope``): it has the EditorKit context menu of its path,
/// a jump label, and the area of the view for the `nav.*` commands.
///
/// When no ancestor installs a system with `.commandSystem(_:)`, the scope
/// uses a private system, as ``AgentCommandScope`` does. Thus the buttons and
/// the context menu of an attachment work also in the inspector of a host,
/// outside each thread scope.
///
/// The commands run on the service of
/// ``SwiftUI/EnvironmentValues/attachmentFileService``, or on the
/// ``AttachmentPresenter`` of the scope when the environment has none. The
/// scope applies the file exporter of its presenter. The command Inspect
/// writes the files to the inspector selection of the environment (D191),
/// for a view that selects its file.
///
/// A scope inside a scope for the same attachment, for example the chip of
/// an ``AttachmentView``, does not make a second scope.
///
/// The scope of a file view that selects its file for the inspector
/// (``InspectorSelectable``) gets the select action of the view, and then
/// also registers the ``AgentFileSelectionVerb`` commands, which the
/// Command-click and the Shift-click of the view run (card ^se9sxxe). Such a
/// scope also gives the selected files to the context of its commands while
/// its file is selected, so each attachment command on a selected file acts
/// on every selected file, in transcript order, and a command on a file
/// that is not selected acts on that file alone (card ^zsr2pbf,
/// ``AttachmentCommandFiles``).
///
/// Each block of an ``AttachmentInspector`` is the scope of its own file,
/// and it selects no file, so each attachment command of a block acts on
/// the file of that block alone.
struct AgentAttachmentScope: ViewModifier {
  /// The attachment of the scope.
  let attachment: Attachment

  /// How the view of the attachment shows the focus of the scope.
  let focusLook: AgentItemFocusLook

  /// The action that changes the file selection for a press on the file
  /// view, or `nil` for a view that selects no file.
  let select: ((AttachmentSelectionChange) -> Void)?

  /// Whether the scope attaches the context menu of the attachment commands.
  /// `false` for a view inside a container with its own context menu.
  let attachesContextMenu: Bool

  @Environment(\.commandSystem) private var ambientSystem
  @Environment(\.commandScopePath) private var parentPath
  @Environment(\.agentAttachmentScopeSegment) private var enclosingSegment
  @Environment(\.attachmentFileService) private var hostService
  @Environment(\.pasteboard) private var pasteboard
  @Environment(\.agentCommandGroupsOff) private var groupsOff
  @Environment(\.attachmentSelect) private var fileSelection

  /// The target of this scope.
  @State private var target = AgentAttachmentTarget()

  /// The system service of this scope.
  @State private var presenter = AttachmentPresenter()

  /// The system that the scope uses when no ancestor installs one.
  @State private var standaloneSystem = CommandSystem()

  func body(content: Content) -> some View {
    let segment = AgentScopeKind.attachment(attachment.id)
    if enclosingSegment == segment {
      content
    } else {
      let system = ambientSystem ?? standaloneSystem
      let registration = AgentAttachmentMount.Registration(
        system: system, path: parentPath?.appending(segment) ?? .root(segment),
        service: hostService ?? presenter, pasteboard: pasteboard, groupsOff: groupsOff, select: select,
        selection: commandFiles,
        inspect: inspect)
      content
        .environment(\.agentAttachmentScopeSegment, segment)
        .background(AgentAttachmentMount(target: target, presenter: presenter, registration: registration))
        .modifier(AttachmentPresentation(presenter: presenter))
        // The Quick Look panel shows the files of the scope only while the
        // scope shows them.
        .onDisappear { presenter.scopeDidGoAway() }
        .agentItemScope(
          segment, subject: attachment, focusLook: focusLook, attachesContextMenu: attachesContextMenu)
        .environment(\.agentCommandSystem, system)
        .commandSystem(system)
    }
  }

  /// Writes files to the inspector selection, for the command Inspect: for
  /// a view that selects its file, in a view with an inspector. `nil` for a
  /// view that selects no file, such as a block of an inspector.
  private var inspect: (([Attachment]) -> Void)? {
    guard select != nil, fileSelection.hasInspector else { return nil }
    return { [fileSelection] files in fileSelection.inspect(files) }
  }

  /// Reads the files that a command at the scope acts on: the selected
  /// files of a view that selects its file. `nil` for a view that selects
  /// no file, whose commands act on ``attachment`` alone.
  private var commandFiles: (() -> [Attachment])? {
    guard select != nil else { return nil }
    return { [attachment, fileSelection] in fileSelection.commandFiles(at: attachment) }
  }
}

extension View {
  /// Puts this view in the scope of `attachment`, with the attachment
  /// commands at the path of the scope.
  ///
  /// The view shows the focus of the scope by `focusLook` (EditorKit
  /// style.md, "Selection and focus"). A scope inside a scope for the same
  /// attachment makes no scope, so the look of the outer scope holds, and a
  /// selectable surface of the inner view shows the focus of the outer
  /// scope.
  ///
  /// - Parameters:
  ///   - attachment: The attachment of the scope, or `nil` for no scope, for
  ///     example an artifact with no file.
  ///   - focusLook: How the view shows the focus of the scope. The default
  ///     is the focus ring of the scope in the corners of a card, for a view
  ///     with no surface of its own.
  ///   - select: The action that changes the file selection for a press on
  ///     the view, the action of its ``InspectorSelectable``, or `nil` for a
  ///     view that selects no file. With an action, the scope registers the
  ///     ``AgentFileSelectionVerb`` commands that the view binds its
  ///     Command-click and its Shift-click to.
  ///   - attachesContextMenu: `false` to leave the context menu off the view,
  ///     for a view inside a container with its own context menu. The
  ///     commands, the drag and the focus of the scope stay. The default is
  ///     `true`.
  /// - Returns: A view in the scope of the attachment, or this view.
  @ViewBuilder
  func agentAttachmentScope(
    _ attachment: Attachment?, focusLook: AgentItemFocusLook = .ring(.large),
    select: ((AttachmentSelectionChange) -> Void)? = nil, attachesContextMenu: Bool = true
  ) -> some View {
    if let attachment {
      modifier(
        AgentAttachmentScope(
          attachment: attachment, focusLook: focusLook, select: select, attachesContextMenu: attachesContextMenu))
    } else {
      self
    }
  }
}

extension EnvironmentValues {
  /// The segment of the nearest ``AgentAttachmentScope``, or `nil`.
  @Entry var agentAttachmentScopeSegment: FocusSegment? = nil
}

// MARK: - Presentation

/// Applies the file exporter and the failure alert of an
/// ``AttachmentPresenter``.
///
/// The Save command writes the files to save. A save of one file shows the
/// save panel through the shared ``FileExportPresentation``. A save of
/// several files shows one folder panel, and the exporter writes each file
/// in the chosen folder with its own name (card ^twkd2yt). The panel clears
/// the files when it closes.
///
/// An Open or a Share that could not start shows an alert at the view of the
/// scope, with the name of the file and what the person can do (card
/// ^twkd2yt).
private struct AttachmentPresentation: ViewModifier {
  /// The presenter of the scope.
  @Bindable var presenter: AttachmentPresenter

  /// The log of a save that fails.
  private let logger = Logger(subsystem: "AgentViewKit", category: "AttachmentPresentation")

  func body(content: Content) -> some View {
    // The body reads the files itself, so that a new value evaluates the
    // body again. A read in a binding closure is not tracked.
    let exported = presenter.exportedAttachments
    let single = exported.count == 1 ? exported.first : nil
    let failure = presenter.failure
    content
      .modifier(
        FileExportPresentation(
          document: single.map { AttachmentDocument(url: $0.url) },
          contentType: single?.type ?? .data, defaultFilename: single?.name,
          close: presenter.exportDidClose, logger: logger)
      )
      // One view holds one file exporter, so the folder panel stands on a
      // view of its own behind the content.
      .background {
        Color.clear.fileExporter(
          isPresented: Binding(get: { exported.count > 1 }, set: { if !$0 { presenter.exportDidClose() } }),
          documents: exported.count > 1 ? exported.map { AttachmentDocument(url: $0.url) } : [],
          contentType: .data,
          onCompletion: { result in
            if case .failure(let error) = result {
              logger.error("The save of \(exported.count) files failed: \(error)")
            }
          }
        )
      }
      .alert(
        failure?.title ?? "", isPresented: Binding(get: { failure != nil }, set: { if !$0 { presenter.dismissFailure() } }),
        presenting: failure
      ) { _ in
        EditorDialogAction(String(localized: "OK", bundle: .module)) { presenter.dismissFailure() }
      } message: { failure in
        Text(failure.message)
      }
  }
}

// MARK: - Mount

/// The mount of an attachment scope: the ``AgentScopeAnchor`` with the
/// write and the register steps of an attachment.
///
/// The anchor keeps the target current with the service, the selection
/// actions, the system and the path, and registers the commands at the
/// path: the file selection commands too when the registration has a select
/// action. The view of the anchor is also the place where the share picker
/// of the ``AttachmentPresenter`` shows: it is in the background of the
/// attachment, with its size.
struct AgentAttachmentMount: View {
  /// The values of the registration of a scope.
  struct Registration {
    /// The system to register in.
    let system: CommandSystem
    /// The path of the scope.
    let path: FocusPath
    /// The service that runs the verbs.
    let service: any AttachmentFileService
    /// The pasteboard of the environment, which Copy of the presenter of
    /// the scope writes to, as Copy Message does.
    let pasteboard: any Pasteboard
    /// The groups of the commands that the scope does not register.
    let groupsOff: Set<AgentCommandGroup>
    /// The select action of the file view of the scope, or `nil` when the
    /// view selects no file.
    let select: ((AttachmentSelectionChange) -> Void)?
    /// Reads the selected files that a command at the scope acts on, or
    /// `nil` when the view selects no file
    /// (``AgentAttachmentTarget/selection``).
    let selection: (() -> [Attachment])?
    /// Writes files to the inspector selection, or `nil` when no inspector
    /// gets the selection of the view (``AgentAttachmentTarget/inspect``).
    var inspect: (([Attachment]) -> Void)? = nil
  }

  /// The target to keep current.
  let target: AgentAttachmentTarget

  /// The presenter whose share picker shows at this view.
  let presenter: AttachmentPresenter

  /// The current registration of the scope.
  let registration: Registration

  /// The anchor of the scope.
  var body: some View {
    AgentScopeAnchor(
      target: target, system: registration.system, path: registration.path,
      unregister: AgentAttachmentRegistration.deregister(at:from:),
      write: { [presenter, registration] target, anchor in
        presenter.anchor = anchor
        Self.write(registration, to: target, presenter: presenter)
        target.textInputPath = TextInputFocus.editingPathReader(of: anchor) {
          [weak system = registration.system] in system
        }
      },
      register: { [groupsOff = registration.groupsOff, selects = registration.select != nil] in
        AgentAttachmentRegistration.register(
          $0, at: $1, into: &$2, groupsOff: groupsOff, selects: selects)
      })
  }

  /// Writes the values of `registration` to `target` and to the presenter
  /// of the scope.
  ///
  /// - Parameters:
  ///   - registration: The registration of the scope.
  ///   - target: The target of the attachment.
  ///   - presenter: The presenter of the scope, whose Copy writes to the
  ///     pasteboard of the registration.
  static func write(_ registration: Registration, to target: AgentAttachmentTarget, presenter: AttachmentPresenter) {
    presenter.pasteboard = registration.pasteboard
    target.service = registration.service
    target.select = registration.select
    target.selection = registration.selection
    target.inspect = registration.inspect
  }
}
