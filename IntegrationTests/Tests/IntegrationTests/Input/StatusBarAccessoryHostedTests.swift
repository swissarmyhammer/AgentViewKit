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

    /// The text of the context item of the default bar for the usage.
    static let contextText = "24%"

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
    /// status bar when the host sets none, or the item has another text.
    @Test func theDefaultBarShowsTheContextPercentageAsAnItem() {
      let harness = Self.mount(Self.makeSession(hasUsage: true))
      defer { harness.close() }

      #expect(harness.element(identifier: Self.contextIdentifier)?.label == Self.contextText)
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

    /// A production change that fails this test: the bar shows an empty item
    /// before the agent reports the use of the context window.
    @Test func aBarWithNoValueShowsNoItem() {
      let harness = Self.mount(Self.makeSession(hasUsage: false))
      defer { harness.close() }

      #expect(harness.element(identifier: Self.contextIdentifier) == nil)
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
