import AppKit
import Observation
import OSLog
import SwiftUI

/// The service that runs an attachment verb on files (AVK-11).
///
/// An ``AgentAttachmentCommand`` reads its files, the attachment of its
/// scope or every selected file (card ^zsr2pbf), and gives them to the
/// service of the scope with the run on several files. By default each
/// attachment scope uses its own ``AttachmentPresenter``, which calls the
/// workspace, the share picker, the save panel, the pasteboard and the Quick
/// Look panel of the system. The verb
/// Inspect does not come to the service: it runs at the scope (D191). A test gives a recording service with
/// ``SwiftUI/EnvironmentValues/attachmentFileService``, so that no system UI
/// opens.
protocol AttachmentFileService: AnyObject {
  /// Runs `verb` on one file: the action on a single file.
  ///
  /// - Parameters:
  ///   - verb: The verb to run.
  ///   - attachment: The file.
  /// - Returns: `true` when the service started the action.
  func run(_ verb: AgentAttachmentVerb, on attachment: Attachment) -> Bool

  /// Runs `verb` on each of `attachments`, in order. The default runs the
  /// action on a single file for each file.
  ///
  /// - Parameters:
  ///   - verb: The verb to run.
  ///   - attachments: The files of the command, in order.
  /// - Returns: `true` when the service started the action on each file.
  func run(_ verb: AgentAttachmentVerb, on attachments: [Attachment]) -> Bool
}

extension AttachmentFileService {
  func run(_ verb: AgentAttachmentVerb, on attachments: [Attachment]) -> Bool {
    attachments.map { run(verb, on: $0) }.allSatisfy(\.self)
  }
}

extension EnvironmentValues {
  /// The service that the attachment scopes in this view give to their
  /// commands, or `nil` for the ``AttachmentPresenter`` of each scope.
  @Entry var attachmentFileService: (any AttachmentFileService)? = nil
}

/// The system service of one attachment scope.
///
/// Open and Reveal in Finder call `NSWorkspace`. Share shows the share
/// picker of the system at ``anchor``, the view of the scope. Save writes the
/// files that the scope gives to `fileExporter`. Copy writes the file URLs to
/// ``pasteboard``, the pasteboard of the environment of the scope. Quick Look
/// shows the files in ``quickLookPanel``: a Quick Look of other files while
/// the panel shows replaces its files, and a Quick Look of the same files
/// closes it, as Command-Y does in the Finder. The panel of the files of the
/// scope closes when the scope goes away (``scopeDidGoAway()``).
///
/// A run on several files (card ^zsr2pbf) opens each file, reveals all of
/// them in one Finder window, shares all of them with one picker, saves all
/// of them in one folder panel (card ^twkd2yt), copies all of their URLs and
/// shows all of them in the Quick Look panel.
///
/// An Open or a Share that cannot start sets ``failure``, and the scope shows
/// it to the person in an alert (card ^twkd2yt). It also goes to the log.
@MainActor @Observable
final class AttachmentPresenter: AttachmentFileService {
  /// The files that the file exporter saves, in order, or none when the
  /// exporter is closed. One file shows a save panel, and several files
  /// show one folder panel.
  var exportedAttachments: [Attachment] = []

  /// The Open or the Share that could not start, which the alert of the
  /// scope shows, or `nil` when the alert is closed.
  var failure: AttachmentFailure?

  /// The view that the share picker shows at, or `nil` before the scope
  /// mounts.
  @ObservationIgnored weak var anchor: NSView?

  /// The pasteboard that Copy writes the file URLs to: the pasteboard of
  /// the environment of the scope (`\.pasteboard`), which the mount of the
  /// scope writes before it registers the commands.
  @ObservationIgnored var pasteboard: any Pasteboard = NSPasteboard.general

  /// The files of the last Quick Look of this presenter, or none.
  @ObservationIgnored private var quickLookURLs: [URL] = []

  /// The Quick Look panel that Quick Look shows the files in.
  @ObservationIgnored var quickLookPanel: any QuickLookPanel = SystemQuickLookPanel.shared

  /// Opens a URL in its default application, and tells if it did. A test
  /// gives an opener that opens no file.
  @ObservationIgnored var opener: @MainActor (URL) -> Bool = { NSWorkspace.shared.open($0) }

  /// The view that the share picker shows at when the view of the scope is in
  /// no window (the row of the file scrolled out of sight): the content view
  /// of the key window. A test gives a view of its own.
  @ObservationIgnored var fallbackShareAnchor: @MainActor () -> NSView? = { NSApp.keyWindow?.contentView }

  /// Shows the share picker for files at a view. A test gives a picker that
  /// shows nothing.
  @ObservationIgnored var showSharePicker: @MainActor ([URL], NSView) -> Void = { urls, view in
    NSSharingServicePicker(items: urls).show(relativeTo: view.bounds, of: view, preferredEdge: .minY)
  }

  /// The log of the actions that fail.
  @ObservationIgnored private let logger = Logger(subsystem: "AgentViewKit", category: "AttachmentPresenter")

  /// Makes a presenter with no open panel.
  init() {}

  func run(_ verb: AgentAttachmentVerb, on attachment: Attachment) -> Bool {
    run(verb, on: [attachment])
  }

  func run(_ verb: AgentAttachmentVerb, on attachments: [Attachment]) -> Bool {
    guard !attachments.isEmpty else { return false }
    switch verb {
    case .openAttachment:
      return open(attachments)
    case .revealAttachment:
      NSWorkspace.shared.activateFileViewerSelecting(attachments.map(\.url))
      return true
    case .quickLookAttachment:
      toggleQuickLook(attachments)
      return true
    case .shareAttachment:
      return share(attachments)
    case .saveAttachment:
      exportedAttachments = attachments
      return true
    case .copyAttachment:
      pasteboard.copyURLs(attachments.map(\.url))
      return true
    case .inspectAttachment:
      // Inspect runs at the scope, on the inspector selection, not on the
      // service (D191).
      return false
    }
  }

  /// Ends the save: the file exporter closed.
  func exportDidClose() {
    exportedAttachments = []
  }

  /// Closes the alert of the failure.
  func dismissFailure() {
    failure = nil
  }

  /// Shows the files in the Quick Look panel, or closes the panel when it
  /// shows these files already. A panel that shows other files shows these
  /// files in their place.
  ///
  /// - Parameter attachments: The files, in order.
  private func toggleQuickLook(_ attachments: [Attachment]) {
    let urls = attachments.map(\.url)
    if quickLookPanel.shownURLs == urls {
      quickLookPanel.close()
    } else {
      quickLookURLs = urls
      quickLookPanel.show(urls, in: anchor?.window)
    }
  }

  /// Closes the Quick Look panel when it shows the files of the last Quick
  /// Look of this presenter: the scope of the files went away. A panel that
  /// shows the files of another scope stays.
  func scopeDidGoAway() {
    guard !quickLookURLs.isEmpty, quickLookPanel.shownURLs == quickLookURLs else { return }
    quickLookPanel.close()
  }

  /// Opens each file in its default application. Each file that does not
  /// open goes to the log, and all of them together set ``failure``, so the
  /// alert names each file or counts them.
  ///
  /// - Parameter attachments: The attachments to open, in order.
  /// - Returns: `true` when the workspace opened each file.
  private func open(_ attachments: [Attachment]) -> Bool {
    let failed = attachments.filter { attachment in
      let opened = opener(attachment.url)
      if !opened { logger.error("The workspace did not open \(attachment.url, privacy: .private).") }
      return !opened
    }
    guard !failed.isEmpty else { return true }
    failure = .open(failed)
    return false
  }

  /// Shows the share picker of the system for the files, at the view of the
  /// scope, or at the content view of the key window while the view of the
  /// scope is in no window: the alert of a failure shows at the same view, so
  /// it could not show when the person needs it. Only an app with no window
  /// to show at sets ``failure``.
  ///
  /// - Parameter attachments: The attachments to share, in order.
  /// - Returns: `true` when the picker opened. `false` when no window can
  ///   show it.
  private func share(_ attachments: [Attachment]) -> Bool {
    let urls = attachments.map(\.url)
    let ownView = anchor.flatMap { $0.window == nil ? nil : $0 }
    guard let view = ownView ?? fallbackShareAnchor() else {
      logger.error("The share picker has no window for \(urls, privacy: .private).")
      failure = .share(attachments)
      return false
    }
    showSharePicker(urls, view)
    return true
  }
}
