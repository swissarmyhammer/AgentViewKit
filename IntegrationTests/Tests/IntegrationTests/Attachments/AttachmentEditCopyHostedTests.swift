import AgentViewKitTestSupport
import AppKit
import EditorCommands
import EditorCommandsUI
import EditorTestSupport
import Foundation
import SwiftUI
import Testing

@testable import AgentViewKit

/// A text view that counts the runs of its own Copy.
@MainActor private final class CopyCountingTextView: NSTextView {
  /// The number of runs of ``copy(_:)``.
  private(set) var copies = 0

  override func copy(_ sender: Any?) {
    copies += 1
  }
}

/// Hosted tests of the real Edit > Copy route over an attachment chip (card
/// ^t4kehkz, item 3): the action `copy:` that the Edit menu sends along the
/// responder chain of the key window, as AppKit sends it when a person
/// chooses the row or presses Command-C.
///
/// The window must be key, because the application sends `copy:` to its key
/// window only. So the tests take the key focus (`NSWindow.takeKeyFocus()`)
/// and run under `.hostedSerially`, on a Mac where a window can be key.
/// The chip test mounts the thread under `.commandKeyRouting()`, which puts the
/// window responder of EditorKit in the chain, as the host does.
/// ``AttachmentSelectionCommandsHostedTests`` supplies the thread view, the
/// chips and the recording hook of the host.
///
/// Edit > Copy can write the general pasteboard of the Mac, which each test
/// of each run shares. So each test holds it for its body (EditorKit
/// `PasteboardGuard`), and the guard puts back what it held.
@Suite(.serialized, .hostedSerially) @MainActor struct AttachmentEditCopyHostedTests {
  /// Sends the action of Edit > Copy to the key window, as the system sends
  /// it, after the harness window took the key focus.
  ///
  /// - Parameter harness: The harness of the mounted view.
  /// - Returns: Whether a responder took the action.
  /// - Throws: An issue when the window is not key.
  func chooseEditCopy(in harness: HostedViewHarness<some View>) throws -> Bool {
    harness.window.takeKeyFocus()
    try #require(harness.window.isKeyWindow)
    return NSApp.sendAction(EditMenuAction.copy.selector, to: nil, from: nil)
  }

  /// A production change that fails this test: Edit > Copy with the focus on
  /// a chip does not run Copy of the file of the chip through the responder
  /// chain.
  @Test func editCopyWithTheFocusOnAChipCopiesItsFile() async throws {
    try await PasteboardGuard.holding { _ in
      let bed = try await AttachmentSelectionCommandsHostedTests()
      defer { bed.close() }
      let harness = bed.mount { $0.agentAttachmentInspector(.host(Bindable(bed.state).selection)).commandKeyRouting() }
      defer { harness.close() }
      let path = try bed.path(of: 2)
      try #require(await waitForLiveBeacons([path], in: bed.system))
      try #require(bed.system.geometry.requestFocus(at: path))
      harness.render()

      try #require(try chooseEditCopy(in: harness))

      #expect(bed.service.calls == AttachmentFixtures.calls(of: .copyAttachment, on: [bed.files[2]]))
    }
  }

  /// A production change that fails this test: Edit > Copy with the focus in
  /// a text view runs Copy of a chip, and the text view does not keep its
  /// own Copy.
  @Test func editCopyWithTheFocusInATextViewKeepsTheCopyOfTheTextView() async throws {
    try await PasteboardGuard.holding { _ in
      let bed = try await AttachmentSelectionCommandsHostedTests()
      defer { bed.close() }
      let harness = bed.mount()
      defer { harness.close() }
      let textView = CopyCountingTextView()
      harness.hostingView.addSubview(textView)
      try #require(harness.window.makeFirstResponder(textView))

      try #require(try chooseEditCopy(in: harness))

      #expect(textView.copies == 1)
    }
  }

  /// A production change that fails this test: Edit > Copy with the focus in
  /// a text view also runs Copy of a chip.
  @Test func editCopyWithTheFocusInATextViewCopiesNoFile() async throws {
    try await PasteboardGuard.holding { _ in
      let bed = try await AttachmentSelectionCommandsHostedTests()
      defer { bed.close() }
      let harness = bed.mount()
      defer { harness.close() }
      let textView = CopyCountingTextView()
      harness.hostingView.addSubview(textView)
      try #require(harness.window.makeFirstResponder(textView))

      try #require(try chooseEditCopy(in: harness))

      #expect(bed.service.calls.isEmpty)
    }
  }
}
