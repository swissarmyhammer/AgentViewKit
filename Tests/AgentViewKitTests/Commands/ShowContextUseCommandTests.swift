import AgentViewKitTestSupport
import EditorCommands
import EditorCommandsTestSupport
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// Tests for Show Context Use (Testudo D228, D108): the verb that opens the
/// popover of the context gauge of the status bar.
///
/// The command tests run the verb through the EditorKit headless harness.
/// The view test reads the gauge item in a window that is never ordered in
/// (``ControlProbe``). No test shows a window or takes the focus.
@MainActor struct ShowContextUseCommandTests {
  /// The verb of the tests.
  static let verb = AgentCommandVerb.showContextUse

  /// A preview session whose agent reported the use of 45% of a window of
  /// 200,000 tokens.
  static func sessionWithUsage() -> SessionModel {
    .preview(transcript: [.update(.usageUpdate(UsageUpdate(size: 200_000, used: 90_000)))])
  }

  /// Makes a fixture of the thread scope of `session`, with a gauge item of
  /// the status bar when `hasGauge` is `true`.
  ///
  /// - Parameters:
  ///   - session: The session model of the scope.
  ///   - hasGauge: Whether a gauge item of the status bar is shown.
  /// - Returns: The fixture.
  static func makeFixture(session: SessionModel, hasGauge: Bool = true) -> AgentCommandsTests.Fixture {
    AgentCommandsTests.makeFixture(session: session) { target in
      if hasGauge {
        target.contextUse.addAnchor(ContextGaugeAnchor())
      }
    }
  }

  /// A production change that fails this test: the verb has another id or
  /// title, so the palette and the keybindings editor do not show it.
  @Test func theVerbIsShowContextUse() {
    #expect(Self.verb.id == "agent.showContextUse")
    #expect(Self.verb.title == "Show Context Use")
  }

  /// A production change that fails this test: the palette of a focused
  /// thread scope does not list the verb.
  @Test func theVerbIsInThePaletteOfAFocusedThread() {
    let fixture = Self.makeFixture(session: Self.sessionWithUsage())

    #expect(fixture.system.registry.eligible(path: fixture.path).contains { $0.id == Self.verb.id })
  }

  /// A production change that fails this test: the verb is available while
  /// no gauge item shows, so a run opens no popover.
  @Test func theVerbWithNoGaugeIsNotAvailable() {
    let fixture = Self.makeFixture(session: Self.sessionWithUsage(), hasGauge: false)

    #expect(UnavailableReasonTests.reason(of: Self.verb, in: fixture) == "The context gauge is not shown.")
  }

  /// A production change that fails this test: the verb is not available
  /// before the first `usage` update. The gauge is on by default, so its
  /// popover opens also then, and shows that no tokens are used (Testudo,
  /// 2026-12-02).
  @Test func theVerbWithNoUsageOpensThePopover() {
    let fixture = Self.makeFixture(session: .preview())

    #expect(fixture.system.perform(Self.verb.id))

    #expect(fixture.target.contextUse.isPresented)
  }

  /// A production change that fails this test: a run of the verb does not
  /// open the popover.
  @Test func aRunOpensThePopover() {
    let fixture = Self.makeFixture(session: Self.sessionWithUsage())

    #expect(fixture.system.perform(Self.verb.id))

    #expect(fixture.target.contextUse.isPresented)
  }

  /// A production change that fails this test: a second run of the verb
  /// does not close the popover.
  @Test func aSecondRunClosesThePopover() throws {
    let fixture = Self.makeFixture(session: Self.sessionWithUsage())
    try #require(fixture.system.perform(Self.verb.id))

    #expect(fixture.system.perform(Self.verb.id))

    #expect(!fixture.target.contextUse.isPresented)
  }

  /// A production change that fails this test: the popover stays open when
  /// the last gauge item goes, so it opens again when a gauge comes back.
  @Test func theLastGaugeThatGoesClosesThePopover() {
    let presenter = ContextUsePresenter()
    let anchor = ContextGaugeAnchor()
    presenter.addAnchor(anchor)
    presenter.toggle()

    presenter.removeAnchor(anchor)

    #expect(!presenter.isPresented)
  }

  /// A production change that fails this test: two gauge items of one
  /// session both show the popover.
  @Test func onlyTheFirstGaugeShowsThePopover() {
    let presenter = ContextUsePresenter()
    let first = ContextGaugeAnchor()
    let second = ContextGaugeAnchor()
    presenter.addAnchor(first)
    presenter.addAnchor(second)

    presenter.toggle()

    #expect([first, second].map(presenter.isPresented(at:)) == [true, false])
  }

  /// A production change that fails this test: the context item of the
  /// status bar in a thread scope does not give its gauge to the target,
  /// so the verb is never available. Each bar preset has its own form of the
  /// item, the capsule and the round one.
  @Test(arguments: ["default", "minimal"]) func theContextItemGivesItsGaugeToTheTarget(preset: String) async throws {
    let target = AgentCommandTarget()
    let bar = StatusBarItems(session: Self.sessionWithUsage())
      .environment(\.agentCommandTarget, target)
      .environment(\.statusBarDefinition, try #require(StatusBars.named(preset)))

    let hasAnchor = await ControlProbe.host(bar) { _ in target.contextUse.hasAnchor }

    #expect(hasAnchor)
  }
}
