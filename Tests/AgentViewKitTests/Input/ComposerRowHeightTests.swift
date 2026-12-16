import AppKit
import EditorCommandsUI
import EditorStyle
import EditorSwiftUI
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// Every item of the accessory row of the composer has one height: the
/// height of a circle action button (the user, 2026-12-02: "we need all the
/// 'buttons' in the row below the input to be the same height").
///
/// Each test reads the fitting size of a view in an `NSHostingView` that is
/// in no window, so no test shows a window or takes the focus.
@MainActor @Suite struct ComposerRowHeightTests {
  /// The fitting size of a view of the row, on the button surface of the
  /// row.
  ///
  /// - Parameter view: The view.
  /// - Returns: The fitting size.
  static func size(of view: some View) -> CGSize {
    NSHostingView(rootView: view.editorButtonSurface(.content)).fittingSize
  }

  /// A session whose agent reported the use of 45% of the window.
  static var usageSession: SessionModel {
    .preview(transcript: [.update(.usageUpdate(UsageUpdate(size: 200_000, used: 90_000)))])
  }

  /// A production change that fails this test: the circle action button of
  /// EditorKit changes its size, and the row height does not follow it.
  @Test func theRowHeightIsTheHeightOfACircleActionButton() {
    let button = EditorButton("Send", systemImage: "arrow.up", look: .action) {}.circleAction(identifier: "send")

    #expect(Self.size(of: button).height == DefaultPromptAccessory.rowItemHeight)
  }

  /// The size of a circle of the row height.
  static let circle = CGSize(
    width: DefaultPromptAccessory.rowItemHeight, height: DefaultPromptAccessory.rowItemHeight)

  /// A production change that fails this test: the default context item is
  /// not a capsule with the gauge and the percentage, at the row height.
  @Test func theDefaultContextItemIsACapsuleOfTheRowHeight() {
    let size = Self.size(of: StatusBarItems(session: Self.usageSession))

    #expect(size.height == DefaultPromptAccessory.rowItemHeight)
    #expect(size.width > Self.circle.width * 2)
  }

  /// A production change that fails this test: the context item of the
  /// `minimal` bar is taller than the buttons of the row, or is not a circle.
  @Test func theMinimalContextItemIsACircleOfTheRowHeight() throws {
    let bar = StatusBarItems(session: Self.usageSession)
      .environment(\.statusBarDefinition, try #require(StatusBars.named("minimal")))

    #expect(Self.size(of: bar) == Self.circle)
  }

  /// A production change that fails this test: before the first `usage`
  /// update, the default context item keeps room for a text that is not
  /// there.
  @Test func theDefaultContextItemWithNoUsageIsACircle() {
    #expect(Self.size(of: StatusBarItems(session: .preview())) == Self.circle)
  }

  /// A production change that fails this test: a text item of the status
  /// bar is taller or shorter than the buttons of the row.
  @Test func aTextItemHasTheRowHeight() throws {
    var definition = StatusBars.defaultDefinition
    definition.context.format = try StatusLineFormat(parsing: "$percentage%")
    let bar = StatusBarItems(session: Self.usageSession).environment(\.statusBarDefinition, definition)

    #expect(Self.size(of: bar).height == DefaultPromptAccessory.rowItemHeight)
  }

  /// A production change that fails this test: the progress view of a send
  /// in progress is taller or shorter than the buttons of the row.
  @Test func theSendProgressHasTheRowHeight() {
    let progress = EditorProgressView(label: "Sending").controlSize(.small).composerRowItem()

    #expect(Self.size(of: progress).height == DefaultPromptAccessory.rowItemHeight)
  }
}
