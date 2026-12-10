import AppKit
import Quartz

/// The Quick Look panel that Quick Look of an attachment shows
/// (``AgentAttachmentVerb/quickLookAttachment``, card ^twkd2yt).
///
/// The ``AttachmentPresenter`` of a scope shows its files in the panel, and
/// closes the panel on the next Quick Look, as Command-Y does in the Finder.
/// A test gives a panel that records the files and opens no window.
@MainActor
protocol QuickLookPanel: AnyObject {
  /// Whether the panel shows files now.
  var isShown: Bool { get }

  /// Shows `urls` in the panel.
  ///
  /// - Parameter urls: The files to show, in order.
  func show(_ urls: [URL])

  /// Closes the panel.
  func close()
}

/// The shared `QLPreviewPanel` of the system, with the files of the last
/// Quick Look as its items.
@MainActor
final class SystemQuickLookPanel: NSObject, QuickLookPanel, @preconcurrency QLPreviewPanelDataSource {
  /// The one panel of the process: the system has one Quick Look panel.
  static let shared = SystemQuickLookPanel()

  /// The files that the panel shows, in order.
  private var urls: [URL] = []

  /// Makes the panel with no files.
  override private init() {}

  var isShown: Bool {
    QLPreviewPanel.sharedPreviewPanelExists() && QLPreviewPanel.shared().isVisible
  }

  func show(_ urls: [URL]) {
    self.urls = urls
    guard let panel = QLPreviewPanel.shared() else { return }
    panel.dataSource = self
    panel.reloadData()
    panel.makeKeyAndOrderFront(nil)
  }

  func close() {
    guard QLPreviewPanel.sharedPreviewPanelExists() else { return }
    QLPreviewPanel.shared().orderOut(nil)
  }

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
