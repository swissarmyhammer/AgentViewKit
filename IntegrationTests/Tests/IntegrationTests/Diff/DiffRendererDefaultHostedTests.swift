#if DEBUG
  @testable import AgentViewKit
  import AgentViewKitTestSupport
  import EditorDiff
  import EditorInspectorTestSupport
  import EditorSwiftUI
  import EditorTestSupport
  import Foundation
  import SwiftUI
  import Testing

  /// Tests for the EditorKit preview that ``DiffView`` shows when the host
  /// installs no renderer (plan.md §4.1, decision 12): a `PreviewField` of
  /// the selected file, read with EditorKit's `InspectorDriver` by
  /// ``DiffView/previewIdentifier``.
  @Suite(.serialized, .hostedSerially) @MainActor struct DiffRendererDefaultHostedTests {
    /// A size that shows the file chips and the renderer.
    static let size = CGSize(width: 720, height: 900)

    /// The path of the first file of the fixture patch.
    static let firstPath = "Sources/App.swift"

    /// A patch with two files.
    static let patch = """
      diff --git a/Sources/App.swift b/Sources/App.swift
      --- a/Sources/App.swift
      +++ b/Sources/App.swift
      @@ -1,2 +1,2 @@
       import SwiftUI
      -let name = "old"
      +let name = "new"
      diff --git a/README.md b/README.md
      --- a/README.md
      +++ b/README.md
      @@ -1 +1 @@
      -# Old
      +# New

      """

    /// A patch that the EditorKit parser does not accept: the hunk header
    /// on line 3 has no line ranges.
    static let unreadablePatch = """
      --- a/App.swift
      +++ b/App.swift
      @@ nothing @@
      +line

      """

    /// The failure that the preview of ``unreadablePatch`` shows.
    static let unreadableMessage = "Cannot read the patch at line 3"

    /// Makes a harness that shows `view`, after one render pass.
    ///
    /// - Parameter view: The view to show.
    /// - Returns: The harness.
    static func mount(_ view: some View) -> HostedViewHarness<some View> {
      DiffHarness.mount(view, size: size)
    }

    // MARK: - Default renderer

    @Test func withNoOverrideTheEditorKitRendererShows() {
      let harness = Self.mount(DiffView(patch: Self.patch))
      defer { harness.close() }

      #expect(!views(withAccessibilityIdentifier: EditorDiffIdentifier.root, in: harness.hostingView).isEmpty)
      #expect(harness.inspectorDriver.previewFailure(of: DiffView.previewIdentifier) == nil)
    }

    @Test func thePreviewShowsTheFirstFileOfThePatch() {
      let harness = Self.mount(DiffView(patch: Self.patch))
      defer { harness.close() }

      #expect(harness.rowValue(DiffView.previewIdentifier) == Self.firstPath)
    }

    @Test func theDiffIsOneUnifiedColumn() {
      let harness = DiffHarness.mountDiff(patch: Self.patch, size: Self.size)
      defer { harness.close() }

      #expect(!views(withAccessibilityIdentifier: EditorDiffIdentifier.root, in: harness.hostingView).isEmpty)
      #expect(views(withAccessibilityIdentifier: EditorDiffIdentifier.oldColumn, in: harness.hostingView).isEmpty)
      #expect(views(withAccessibilityIdentifier: EditorDiffIdentifier.newColumn, in: harness.hostingView).isEmpty)
    }

    @Test func anOverrideReplacesTheEditorKitRenderer() {
      let harness = Self.mount(
        DiffView(patch: Self.patch)
          .diffRenderer { _, _ in Text("Custom").accessibilityIdentifier("custom-renderer") })
      defer { harness.close() }

      #expect(harness.element(identifier: "custom-renderer") != nil)
      #expect(views(withAccessibilityIdentifier: EditorDiffIdentifier.root, in: harness.hostingView).isEmpty)
    }

    @Test func anUnreadablePatchShowsTheLineOfTheParseError() async {
      let log = PreviewLoadLog()
      let harness = Self.mount(DiffView(patch: Self.unreadablePatch).environment(\.previewLoadLog, log))
      defer { harness.close() }
      let driver = harness.inspectorDriver

      // The preview of a patch that EditorKit cannot read is a load under the
      // patch text that throws. The log of the preview records the end of
      // that load, and the row shows the failure after the update of it.
      await harness.renderAfter { log.end(of: Self.unreadablePatch) != nil }

      #expect(driver.previewFailure(of: DiffView.previewIdentifier) == Self.unreadableMessage)
      #expect(views(withAccessibilityIdentifier: EditorDiffIdentifier.root, in: harness.hostingView).isEmpty)
    }
  }
#endif
