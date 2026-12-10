import AppKit
import Quartz

/// The Quick Look panel that Quick Look of an attachment shows
/// (``AgentAttachmentVerb/quickLookAttachment``, card ^twkd2yt).
///
/// The ``AttachmentPresenter`` of a scope shows its files in the panel. A
/// Quick Look of other files while the panel shows replaces the files of the
/// panel, and a Quick Look of the same files closes it, as Command-Y does in
/// the Finder. The presenter closes the panel of its files when its scope
/// goes away. A test gives a panel that records the files and opens no
/// window.
@MainActor
protocol QuickLookPanel: AnyObject {
  /// The files that the panel shows now, or `nil` while it is closed.
  var shownURLs: [URL]? { get }

  /// Shows `urls` in the panel, in front of `window`, or replaces the files
  /// of the panel when it shows already.
  ///
  /// - Parameters:
  ///   - urls: The files to show, in order.
  ///   - window: The window of the attachment, whose responder chain holds
  ///     the controller of the panel, or `nil`.
  func show(_ urls: [URL], in window: NSWindow?)

  /// Closes the panel.
  func close()
}

/// The shared `QLPreviewPanel` of the system, with the files of the last
/// Quick Look as its items.
///
/// The panel takes its data source from the controller that it finds in the
/// responder chain of the key window (`QLPreviewPanelController`). This
/// object is that controller: ``show(_:in:)`` puts it in the chain of the
/// window of the attachment, after the window, and the panel then calls
/// ``beginPreviewPanelControl(_:)``, which makes it the data source, and
/// ``endPreviewPanelControl(_:)``, which clears the files.
@MainActor
final class SystemQuickLookPanel: NSResponder, QuickLookPanel, @preconcurrency QLPreviewPanelDataSource {
  /// The one panel of the process: the system has one Quick Look panel.
  static let shared = SystemQuickLookPanel()

  /// The files that the panel shows, in order, or none while this object
  /// does not control the panel.
  private(set) var urls: [URL] = []

  /// Whether the panel of the system shows now.
  private var isPanelVisible: Bool {
    QLPreviewPanel.sharedPreviewPanelExists() && QLPreviewPanel.shared().isVisible
  }

  var shownURLs: [URL]? {
    isPanelVisible && !urls.isEmpty ? urls : nil
  }

  func show(_ urls: [URL], in window: NSWindow?) {
    load(urls)
    if let window {
      install(after: window)
    }
    guard let panel = QLPreviewPanel.shared() else { return }
    if panel.isVisible {
      panel.updateController()
      panel.reloadData()
    } else {
      panel.makeKeyAndOrderFront(nil)
    }
  }

  func close() {
    guard isPanelVisible else { return }
    QLPreviewPanel.shared().orderOut(nil)
  }

  /// Puts this object in the responder chain right after `responder`, once.
  ///
  /// - Parameter responder: The responder that this object follows, the
  ///   window of the attachment.
  func install(after responder: NSResponder) {
    guard !Self.chain(from: responder).contains(where: { $0 === self }) else { return }
    nextResponder = responder.nextResponder
    responder.nextResponder = self
  }

  /// The responders after `responder`, in the order of the chain.
  ///
  /// - Parameter responder: The first responder of the walk.
  /// - Returns: The responders that follow it.
  private static func chain(from responder: NSResponder) -> [NSResponder] {
    Array(sequence(first: responder, next: \.nextResponder).dropFirst())
  }

  /// Gives the panel the files to show, the items of its data source.
  ///
  /// - Parameter urls: The files, in order.
  func load(_ urls: [URL]) {
    self.urls = urls
  }

  /// Ends the control of the panel: the panel shows no file of this object
  /// any more.
  func endControl() {
    urls = []
  }

  // MARK: - QLPreviewPanelController

  /// Tells the panel that this object controls it.
  ///
  /// The panel calls the three methods of its controller on the main
  /// thread, as AppKit calls a responder.
  ///
  /// - Parameter panel: The panel.
  /// - Returns: `true`.
  nonisolated override func acceptsPreviewPanelControl(_ panel: QLPreviewPanel?) -> Bool {
    true
  }

  /// Makes this object the data source of the panel.
  ///
  /// - Parameter panel: The panel.
  nonisolated override func beginPreviewPanelControl(_ panel: QLPreviewPanel?) {
    MainActor.assumeIsolated { panel?.dataSource = self }
  }

  /// Removes this object as the data source of the panel, and clears the
  /// files.
  ///
  /// - Parameter panel: The panel.
  nonisolated override func endPreviewPanelControl(_ panel: QLPreviewPanel?) {
    MainActor.assumeIsolated {
      panel?.dataSource = nil
      endControl()
    }
  }

  // MARK: - QLPreviewPanelDataSource

  /// The number of the files that the panel shows.
  ///
  /// - Parameter panel: The panel.
  /// - Returns: The count of the files.
  func numberOfPreviewItems(in panel: QLPreviewPanel?) -> Int {
    urls.count
  }

  /// The file at `index` of the files that the panel shows.
  ///
  /// - Parameters:
  ///   - panel: The panel.
  ///   - index: The index of the file.
  /// - Returns: The URL of the file, or `nil` for an index out of range.
  func previewPanel(_ panel: QLPreviewPanel?, previewItemAt index: Int) -> (any QLPreviewItem)? {
    urls.indices.contains(index) ? urls[index] as NSURL : nil
  }
}
