import AppKit
import EditorCommands
import EditorCommandsUI
import EditorTestSupport
import Foundation
import Testing

@testable import AgentViewKit

/// Tests for the panels of the system service of an attachment scope over
/// several files (``AttachmentPresenter``, card ^zsr2pbf), and for the
/// failure that it shows to the person (card ^twkd2yt).
///
/// Save writes the state that the scope gives to its file exporter, so a
/// test reads that state and opens no panel. Open goes to the opener of the
/// presenter, which a test replaces, so no test opens a file with the
/// workspace. Reveal in Finder calls the system, and no test runs it. A
/// Share with no view in a window opens no picker.
@Suite @MainActor struct AttachmentPresenterTests {
  /// A Quick Look panel that records the files it shows, and opens no
  /// window.
  final class RecordingQuickLookPanel: QuickLookPanel {
    /// The URLs that the panel shows, or `nil` while it is closed.
    var shownURLs: [URL]?

    func show(_ urls: [URL], in window: NSWindow?) {
      shownURLs = urls
    }

    func close() {
      shownURLs = nil
    }
  }

  /// The attachment of the kit. FoundationModelsACP has a type of the same
  /// name.
  typealias Attachment = AgentViewKit.Attachment

  /// Three files, in transcript order.
  static let files = ["first.txt", "second.txt", "third.txt"].map {
    Attachment(url: URL(filePath: "/tmp/avk-presenter/\($0)"))
  }

  /// Makes a presenter whose opener opens no file.
  ///
  /// - Returns: The presenter.
  static func presenterThatOpensNothing() -> AttachmentPresenter {
    let presenter = AttachmentPresenter()
    presenter.opener = { _ in false }
    return presenter
  }

  // MARK: - Save

  /// A production change that fails this test: a save of several files
  /// shows one save panel for each file, in place of one folder panel.
  @Test func theSaveOfSeveralFilesExportsAllFilesInOnePanel() {
    let presenter = AttachmentPresenter()

    _ = presenter.run(.saveAttachment, on: Self.files)

    #expect(presenter.exportedAttachments == Self.files)
  }

  /// A production change that fails this test: the close of the panel keeps
  /// the files of the save, so the panel shows again.
  @Test func theCloseOfThePanelEndsTheSave() {
    let presenter = AttachmentPresenter()
    _ = presenter.run(.saveAttachment, on: Self.files)

    presenter.exportDidClose()

    #expect(presenter.exportedAttachments.isEmpty)
  }

  // MARK: - Copy

  /// A production change that fails this test: the mount of a scope does
  /// not give the pasteboard of the environment to the presenter, so Copy
  /// of a chip writes to the general pasteboard.
  @Test func theMountGivesThePasteboardOfTheEnvironmentToThePresenter() async {
    await NSPasteboard.withIsolatedAsync { pasteboard in
      let presenter = AttachmentPresenter()
      let segment = AgentScopeKind.attachment(Self.files[0].id)
      let registration = AgentAttachmentMount.Registration(
        system: CommandSystem(), path: .root(segment), service: presenter, pasteboard: pasteboard,
        groupsOff: [], select: nil, selection: nil)
      AgentAttachmentMount.write(registration, to: AgentAttachmentTarget(), presenter: presenter)

      _ = presenter.run(.copyAttachment, on: [Self.files[0]])

      #expect(pasteboard.readObjects(forClasses: [NSURL.self]) as? [URL] == [Self.files[0].url])
    }
  }

  /// A production change that fails this test: Copy of an attachment writes
  /// a text, so a paste in the Finder gives no file.
  @Test func copyWritesTheFileURLsToThePasteboard() async {
    await NSPasteboard.withIsolatedAsync { pasteboard in
      let presenter = AttachmentPresenter()
      presenter.pasteboard = pasteboard

      _ = presenter.run(.copyAttachment, on: Self.files)

      #expect(pasteboard.readObjects(forClasses: [NSURL.self]) as? [URL] == Self.files.map(\.url))
    }
  }

  // MARK: - Quick Look

  /// A production change that fails this test: Quick Look does not show the
  /// files of the command in the Quick Look panel.
  @Test func quickLookShowsTheFilesInThePanel() {
    let presenter = AttachmentPresenter()
    let panel = RecordingQuickLookPanel()
    presenter.quickLookPanel = panel

    _ = presenter.run(.quickLookAttachment, on: Self.files)

    #expect(panel.shownURLs == Self.files.map(\.url))
  }

  /// A production change that fails this test: a Quick Look of other files
  /// while the panel shows closes the panel, in place of showing them.
  @Test func aQuickLookOfOtherFilesWhileThePanelShowsShowsThem() {
    let presenter = AttachmentPresenter()
    let panel = RecordingQuickLookPanel()
    presenter.quickLookPanel = panel
    _ = presenter.run(.quickLookAttachment, on: [Self.files[0]])

    _ = presenter.run(.quickLookAttachment, on: [Self.files[1]])

    #expect(panel.shownURLs == [Self.files[1].url])
  }

  /// A production change that fails this test: the panel of the files of a
  /// scope stays when the scope goes away.
  @Test func theScopeGoingAwayClosesThePanelOfItsFiles() {
    let presenter = AttachmentPresenter()
    let panel = RecordingQuickLookPanel()
    presenter.quickLookPanel = panel
    _ = presenter.run(.quickLookAttachment, on: Self.files)

    presenter.scopeDidGoAway()

    #expect(panel.shownURLs == nil)
  }

  /// A production change that fails this test: a scope that goes away
  /// closes the panel of the files of another scope.
  @Test func theScopeGoingAwayLeavesThePanelOfOtherFiles() {
    let presenter = AttachmentPresenter()
    let panel = RecordingQuickLookPanel()
    presenter.quickLookPanel = panel
    _ = presenter.run(.quickLookAttachment, on: [Self.files[0]])
    panel.shownURLs = [Self.files[2].url]

    presenter.scopeDidGoAway()

    #expect(panel.shownURLs == [Self.files[2].url])
  }

  /// A production change that fails this test: a second Quick Look of the
  /// same files does not close the panel, as the second Command-Y does in
  /// the Finder.
  @Test func aSecondQuickLookOfTheSameFilesClosesThePanel() {
    let presenter = AttachmentPresenter()
    let panel = RecordingQuickLookPanel()
    presenter.quickLookPanel = panel
    _ = presenter.run(.quickLookAttachment, on: Self.files)

    _ = presenter.run(.quickLookAttachment, on: Self.files)

    #expect(panel.shownURLs == nil)
  }

  // MARK: - Failures

  /// A production change that fails this test: a failed Open only goes to
  /// the log, and the person sees nothing.
  @Test func aFailedOpenShowsAFailure() {
    let presenter = Self.presenterThatOpensNothing()

    _ = presenter.run(.openAttachment, on: [Self.files[0]])

    #expect(presenter.failure == .open([Self.files[0]]))
  }

  /// A production change that fails this test: an Open of several files
  /// keeps only the last failure, so the person learns of one file only.
  @Test func severalFailedOpensShowAllTheFailedFiles() {
    let presenter = Self.presenterThatOpensNothing()

    _ = presenter.run(.openAttachment, on: Self.files)

    #expect(presenter.failure == .open(Self.files))
  }

  /// A production change that fails this test: the alert of several failed
  /// Opens names one file, or gives no count.
  @Test func theAlertOfSeveralFailedOpensCountsTheFiles() {
    let failure = AttachmentFailure.open(Self.files)

    #expect(failure.title == "The \(Self.files.count) files could not be opened.")
  }

  /// A production change that fails this test: a Share whose picker cannot
  /// show only goes to the log, and the person sees nothing.
  @Test func aShareWithNoViewShowsAFailure() {
    let presenter = AttachmentPresenter()
    presenter.fallbackShareAnchor = { nil }

    _ = presenter.run(.shareAttachment, on: Self.files)

    #expect(presenter.failure == .share(Self.files))
  }

  /// A production change that fails this test: a Share while the view of the
  /// scope is in no window fails, though the key window could show the
  /// picker, so the alert shows at a view that is in no window too.
  @Test func aShareWithNoWindowAtTheScopeShowsThePickerAtTheKeyWindow() {
    let presenter = AttachmentPresenter()
    let keyWindowView = NSView()
    presenter.fallbackShareAnchor = { keyWindowView }
    var shown: [(urls: [URL], view: NSView)] = []
    presenter.showSharePicker = { urls, view in shown.append((urls, view)) }

    let started = presenter.run(.shareAttachment, on: Self.files)

    #expect(started && presenter.failure == nil && shown.map(\.view) == [keyWindowView])
  }

  /// A production change that fails this test: the failure stays after the
  /// person dismisses its alert, so the alert shows again.
  @Test func theDismissOfTheAlertRemovesTheFailure() {
    let presenter = Self.presenterThatOpensNothing()
    _ = presenter.run(.openAttachment, on: [Self.files[0]])

    presenter.dismissFailure()

    #expect(presenter.failure == nil)
  }

  /// A production change that fails this test: the alert of a failed Open
  /// does not name the file, so the person cannot tell which file failed.
  @Test func theAlertOfAFailedOpenNamesTheFile() {
    let failure = AttachmentFailure.open([Self.files[0]])

    #expect(failure.title == "The file “first.txt” could not be opened.")
  }

  /// A production change that fails this test: the alert of a failed Share
  /// of several files names one file only.
  @Test func theAlertOfAFailedShareOfSeveralFilesCountsTheFiles() {
    let failure = AttachmentFailure.share(Self.files)

    #expect(failure.title == "The 3 files could not be shared.")
  }
}
