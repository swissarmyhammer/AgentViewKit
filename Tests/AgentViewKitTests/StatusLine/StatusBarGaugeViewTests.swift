import AgentViewKitTestSupport
import EditorTestSupport
import FoundationModelsACP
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

  /// The selector of the accessibility value of an element. XCUITest reads
  /// it as `value`.
  static let valueSelector = "accessibilityValue"

  /// A production change that fails this test: the bar shows no context
  /// item for a session with no `usage` update, so the empty gauge does not
  /// show, or the item tells a use of 0% that is not known (the user,
  /// 2026-12-03).
  ///
  /// An item of the bar is a text element with the value of its gauge, so
  /// XCUITest and VoiceOver read the value. A group element keeps no value
  /// of its own on macOS (Testudo UI run, D228).
  @Test func aSessionWithNoUsageShowsTheEmptyGaugeItem() async {
    let bar = StatusBarItems(session: SessionModel.preview())

    let value = await ControlProbe.read(Self.contextIdentifier, in: bar) {
      accessibilityString(Self.valueSelector, of: $0)
    }

    #expect(value == "No context use yet")
  }

  /// A production change that fails this test: the item of one of the two
  /// forms loses the value of its gauge, or the text beside the gauge
  /// changes what VoiceOver reads as the value.
  @Test(arguments: ["default", "minimal"]) func theItemOfEachFormGivesTheUseAsItsValue(preset: String) async throws {
    let usage = UsageUpdate(size: 200_000, used: 90_000)
    let session = SessionModel.preview(transcript: [.update(.usageUpdate(usage))])
    let bar = StatusBarItems(session: session)
      .environment(\.statusBarDefinition, try #require(StatusBars.named(preset)))

    let value = await ControlProbe.read(Self.contextIdentifier, in: bar) {
      accessibilityString(Self.valueSelector, of: $0)
    }

    #expect(value == "45% of context used")
  }
}
