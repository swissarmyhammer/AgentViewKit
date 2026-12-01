import AgentViewKitTestSupport
import EditorTestSupport
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// The status bar of the composer draws the context gauge of its default
/// preset before the first `usage` update (the user, 2026-12-01: "on by
/// default").
///
/// Each test reads the accessibility tree of the bar in a window that is
/// never ordered in (``ControlProbe``), so no test shows a window or takes
/// the focus.
@MainActor @Suite struct StatusBarGaugeViewTests {
  /// The accessibility identifier of the context item of the bar.
  static let contextIdentifier = StatusBarItems.identifier(for: .context)

  /// A production change that fails this test: the bar shows no context
  /// item for a session with no `usage` update, so the empty gauge does not
  /// show.
  ///
  /// An item of the bar is a container element with no button trait, so
  /// SwiftUI puts the value of its gauge in the value description, and
  /// VoiceOver reads it there.
  @Test func aSessionWithNoUsageShowsTheEmptyGaugeItem() async {
    let bar = StatusBarItems(session: SessionModel.preview())

    let value = await ControlProbe.read(Self.contextIdentifier, in: bar) {
      accessibilityString(StatusLineModuleAccessibilityTests.valueDescriptionSelector, of: $0)
    }

    #expect(value == "0% of context used")
  }
}
