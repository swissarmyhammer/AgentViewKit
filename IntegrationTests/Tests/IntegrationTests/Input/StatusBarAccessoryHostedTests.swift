#if DEBUG
  @testable import AgentViewKit
  import EditorTestSupport
  import FoundationModelsACP
  import FoundationModelsACPClient
  import SwiftUI
  import Testing

  /// Tests of the status bar of the composer in ``DefaultPromptAccessory``
  /// (Testudo ^1c29x01, D228).
  ///
  /// Each module of the rendered bar is one glass item of the accessory row,
  /// between the ``PermissionModePicker`` and the Send button. The bar is on
  /// by default: the host sets no `.statusBar(_:)`. Each test mounts the
  /// composer over a preview session model, does one layout pass, and reads
  /// the accessibility tree of the window. No test waits, polls or has a
  /// time limit.
  @Suite(.serialized, .hostedSerially) @MainActor struct StatusBarAccessoryHostedTests {
    /// The size of a window that shows the full composer.
    static let size = CGSize(width: 480, height: 200)

    /// The size of the context window of the usage, in tokens.
    static let contextSize = 200_000

    /// The tokens of the context window that the usage uses: 24 %.
    static let contextUsed = 48_000

    /// What VoiceOver reads of the gauge of the context item of the default
    /// bar for the usage.
    static let contextValue = "24% of context used"

    /// What VoiceOver reads of the empty gauge of the context item of the
    /// default bar before the first `usage` update: no percentage, because
    /// "0%" was wrong on a forked session (D228, 6ab6705c).
    static let emptyContextValue = "No context use yet"

    /// The accessibility identifier of the context item of the bar.
    static let contextIdentifier = StatusBarItems.identifier(for: .context)

    /// A preview session with a `mode` option, and with a usage report when
    /// `hasUsage` is `true`.
    ///
    /// - Parameter hasUsage: Whether the agent reported the use of the
    ///   context window.
    /// - Returns: The session model.
    static func makeSession(hasUsage: Bool) -> SessionModel {
      let usage = UsageUpdate(size: contextSize, used: contextUsed)
      return SessionModel.preview(
        transcript: hasUsage ? [.update(.usageUpdate(usage))] : [],
        configOptions: PreviewFixtures.configOptions)
    }

    /// Shows a composer over a session model, and lays it out one time.
    ///
    /// - Parameter model: The session model of the environment.
    /// - Returns: The harness.
    static func mount(_ model: SessionModel) -> HostedViewHarness<some View> {
      let harness = HostedViewHarness(size: size) {
        PromptInputHost(model: PromptInputHostedTestModel())
          .environment(\.sessionModel, model)
          .transaction { $0.disablesAnimations = true }
      }
      harness.render()
      return harness
    }

    /// A production change that fails this test: the accessory row shows no
    /// status bar when the host sets none, or the item has no gauge of the
    /// usage. An item is a text element with the value of its gauge, so
    /// XCUITest and VoiceOver read the value (Testudo UI run, D228).
    @Test func theDefaultBarShowsTheContextGaugeAsAnItem() {
      let harness = Self.mount(Self.makeSession(hasUsage: true))
      defer { harness.close() }

      #expect(harness.element(identifier: Self.contextIdentifier)?.value == Self.contextValue)
    }

    /// A production change that fails this test: the item of the bar is not
    /// between the mode picker and the Send button.
    @Test func theItemIsBetweenTheModePickerAndTheSendButton() throws {
      let harness = Self.mount(Self.makeSession(hasUsage: true))
      defer { harness.close() }

      let picker = try #require(harness.frame(identifier: PermissionModePicker.pickerIdentifier))
      let item = try #require(harness.frame(identifier: Self.contextIdentifier))
      let send = try #require(harness.frame(identifier: DefaultPromptAccessory.submitIdentifier))

      #expect(picker.maxX <= item.minX && item.maxX <= send.minX)
    }

    /// A production change that fails this test: the bar shows no gauge
    /// before the agent reports the use of the context window, so the gauge
    /// is not on by default (the user, 2026-12-01).
    @Test func aSessionWithNoUsageShowsTheEmptyGauge() {
      let harness = Self.mount(Self.makeSession(hasUsage: false))
      defer { harness.close() }

      #expect(harness.element(identifier: Self.contextIdentifier)?.value == Self.emptyContextValue)
    }

    /// A production change that fails this test: the default context item is
    /// not a capsule that holds the gauge and the percentage.
    @Test func theDefaultContextItemIsWiderThanItIsTall() throws {
      let harness = Self.mount(Self.makeSession(hasUsage: true))
      defer { harness.close() }

      let item = try #require(harness.frame(identifier: Self.contextIdentifier))

      #expect(item.width > item.height * 2, "item \(item)")
    }

    /// A production change that fails this test: the context item of the
    /// `minimal` bar is not a round item, or it loses its identifier or the
    /// value of its gauge.
    @Test func theMinimalBarShowsARoundContextItem() throws {
      let definition = try #require(StatusBars.named("minimal"))
      let model = Self.makeSession(hasUsage: true)
      let harness = HostedViewHarness(size: Self.size) {
        PromptInputHost(model: PromptInputHostedTestModel())
          .environment(\.sessionModel, model)
          .statusBar(definition)
          .transaction { $0.disablesAnimations = true }
      }
      harness.render()
      defer { harness.close() }

      let item = try #require(harness.frame(identifier: Self.contextIdentifier))

      #expect(abs(item.width - item.height) < 1, "item \(item)")
      #expect(harness.element(identifier: Self.contextIdentifier)?.value == Self.contextValue)
    }

    /// A production change that fails this test: `.statusBar(_:)` does not
    /// change the bar of the composer.
    @Test func statusBarSetsTheItemsOfTheRow() throws {
      var definition = StatusBars.defaultDefinition
      definition.format = "$model"
      let model = Self.makeSession(hasUsage: true)
      let harness = HostedViewHarness(size: Self.size) {
        PromptInputHost(model: PromptInputHostedTestModel())
          .environment(\.sessionModel, model)
          .statusBar(definition)
          .transaction { $0.disablesAnimations = true }
      }
      harness.render()
      defer { harness.close() }

      #expect(harness.element(identifier: Self.contextIdentifier) == nil)
    }
  }
#endif
