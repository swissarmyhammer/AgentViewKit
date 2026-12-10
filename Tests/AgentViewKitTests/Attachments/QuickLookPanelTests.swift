import AppKit
import Testing

@testable import AgentViewKit

/// Tests for the controller of the Quick Look panel of the system
/// (``SystemQuickLookPanel``, card ^twkd2yt).
///
/// The panel finds its controller in the responder chain of the key window.
/// The tests read the chain and the data source with plain responders, and
/// open no panel and no window.
@Suite @MainActor struct QuickLookPanelTests {
  /// Two files of the tests.
  static let urls = [URL(filePath: "/tmp/avk-quick-look/a.txt"), URL(filePath: "/tmp/avk-quick-look/b.txt")]

  /// A production change that fails this test: the controller is not in the
  /// responder chain of the window, so the panel finds no data source.
  @Test func theInstallPutsTheControllerRightAfterTheResponder() {
    let window = NSResponder()
    let after = NSResponder()
    window.nextResponder = after
    let controller = SystemQuickLookPanel()

    controller.install(after: window)

    #expect(window.nextResponder === controller && controller.nextResponder === after)
  }

  /// A production change that fails this test: a second install puts the
  /// controller in the chain again, which makes a loop of the chain.
  @Test func aSecondInstallLeavesTheChain() {
    let window = NSResponder()
    let after = NSResponder()
    window.nextResponder = after
    let controller = SystemQuickLookPanel()
    controller.install(after: window)

    controller.install(after: window)

    #expect(controller.nextResponder === after)
  }

  /// A production change that fails this test: the controller does not
  /// take the control of the panel.
  @Test func theControllerAcceptsTheControlOfThePanel() {
    #expect(SystemQuickLookPanel().acceptsPreviewPanelControl(nil))
  }

  /// A production change that fails this test: the data source does not
  /// give the files of the Quick Look.
  @Test func theDataSourceGivesTheFiles() {
    let controller = SystemQuickLookPanel()
    controller.load(Self.urls)

    #expect(controller.numberOfPreviewItems(in: nil) == Self.urls.count)
  }

  /// A production change that fails this test: the end of the control keeps
  /// the files, so the next control shows them again.
  @Test func theEndOfTheControlClearsTheFiles() {
    let controller = SystemQuickLookPanel()
    controller.load(Self.urls)

    controller.endPreviewPanelControl(nil)

    #expect(controller.urls.isEmpty)
  }
}
