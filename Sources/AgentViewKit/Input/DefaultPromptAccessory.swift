import EditorCommandsUI
import EditorStyle
import EditorSwiftUI
import FoundationModelsACPClient
import SwiftUI

/// The default accessory row of ``PromptInputView`` (plan.md §9 D).
///
/// The row shows the ``PermissionModePicker`` of the session model of the
/// environment (``SwiftUI/EnvironmentValues/sessionModel``) when the session
/// is not read-only, the items of the status bar of the composer, the
/// ``SpeechInputButton``, and the submit button. The status bar is the
/// ``StatusLineDefinition`` of
/// ``SwiftUI/EnvironmentValues/statusBarDefinition``
/// (``SwiftUI/View/statusBar(_:)``): each module of the rendered bar is one
/// glass item after the mode picker. By default the bar shows the gauge and
/// the percentage of the use of the context window. Before the first `usage`
/// update, the gauge is empty and has no percentage beside it. With no item,
/// the bar shows nothing.
/// The row shows no reasoning effort control: the value commands of the
/// thread scope (``ConfigValueCommand``) set the `thought_level` option from
/// the menus and the context menu, so the row does not take the space
/// (card ^2n371zc). The submit button shows at
/// all times, so that the user can send a second prompt while the agent works.
/// While the user can cancel the work of the session, a Stop button shows
/// beside it.
///
/// No action of the row is prominent. The submit button and the Stop button
/// each use the `.glass` style, while the agent runs and at other times: a
/// prominent style gives the accent tint, and the accent is only for the
/// selection and the focus (the user decision of 2026-10-24, card ^k06v4gt).
///
/// While the agent does not run, a ``SuggestionsView`` above the row shows the
/// prompts of
/// ``SwiftUI/EnvironmentValues/promptSuggestions``. A host that has a list of
/// tools puts a ``ToolToggles`` in its own accessory row.
///
/// Each slot is hidden when its data is absent: the suggestions when the
/// list is empty, the mode picker when the session reports no such option, and the mic when
/// ``SwiftUI/EnvironmentValues/speechTranscriber`` is `nil`.
///
/// Between the status bar items and the buttons at the end of the row, the
/// row shows the state of the agent as one line (``StateBanner/Form/line``):
/// the line takes the free width of the row, and a long title truncates at
/// its end, so the buttons keep their place (the user, 2026-12-04). The row
/// reports with ``ComposerStateLineShownKey`` that it shows the state, so a
/// thread shows no state bar above the composer. The Show Error button of the
/// line runs ``SwiftUI/EnvironmentValues/composerShowsTranscriptItem``.
///
/// The row reads the session model from
/// ``SwiftUI/EnvironmentValues/sessionModel`` and the submit action from
/// ``SwiftUI/EnvironmentValues/promptSubmitAction``. The submit button keeps
/// the enable rule of that action. The Stop button shows while the one cancel
/// rule of the kit, ``AgentCommandTarget/canCancel(_:)``, is true: while the
/// agent runs, and while the session is idle with a pending request. It runs
/// Stop (``AgentCommandVerb/cancel``) through the stop action of the
/// composer (``SwiftUI/EnvironmentValues/promptStopAction``), which sends
/// `session/cancel` with `SessionModel.cancel(meta:)` (plan.md §3.2 "Other
/// requests"). While the host turns the group of Stop off, the button stops
/// nothing. The
/// attachment chips come in their own task. This row has no control for them
/// yet.
public struct DefaultPromptAccessory: View {
  /// The accessibility identifier of the submit button.
  public static let submitIdentifier = "prompt-submit"

  /// The accessibility identifier of the Stop button.
  public static let stopIdentifier = "prompt-stop"

  /// The accessibility identifier of the progress mark that shows in place
  /// of the submit button while the submit hook of the host runs.
  public static let submitProgressIdentifier = "prompt-submit-progress"

  /// The height of each item of the row: the height of a circle action
  /// button (``SwiftUI/View/circleAction(identifier:)``). The mode picker,
  /// each item of the status bar and the send progress take it with
  /// ``SwiftUI/View/composerRowItem()``, so the row is one even line (the
  /// user, 2026-12-02).
  static let rowItemHeight: CGFloat = 22

  @Environment(\.sessionModel) private var session
  @Environment(\.promptSubmitAction) private var submit
  @Environment(\.promptSubmitInProgress) private var isSubmitting
  @Environment(\.promptSuggestions) private var suggestions
  @Environment(\.editorStyle) private var editorStyle
  @Environment(\.composerShowsTranscriptItem) private var showItem

  /// The stop action of the composer: Stop (``AgentCommandVerb/cancel``).
  @Environment(\.promptStopAction) private var stop

  /// Makes the accessory row.
  public init() {}

  /// Whether the agent runs: the `agentState` of the session model is
  /// `running`.
  private var isRunning: Bool {
    session?.isRunning == true
  }

  /// Whether the user can cancel the work of the session now: the one cancel
  /// rule of the kit, ``AgentCommandTarget/canCancel(_:)``.
  private var canCancel: Bool {
    session.map(AgentCommandTarget.canCancel) ?? false
  }

  /// Tells if the row shows the ``PermissionModePicker`` of `session`.
  ///
  /// A read-only session (`SessionModel.isReadOnly`) refuses a change of an
  /// option, so the row of its composer
  /// (``SwiftUI/View/threadComposer(placeholder:onSubmit:)``) shows no
  /// picker.
  ///
  /// - Parameter session: The session model of the environment.
  /// - Returns: `false` when the session is read-only.
  static func showsModePicker(for session: SessionModel) -> Bool {
    !session.isReadOnly
  }

  public var body: some View {
    VStack(alignment: .leading, spacing: editorStyle.spacing.s) {
      if !isRunning {
        SuggestionsView(suggestions: suggestions)
      }
      HStack(spacing: editorStyle.spacing.s) {
        if let session, Self.showsModePicker(for: session) {
          PermissionModePicker(session: session)
            .labelsHidden()
            .fixedSize()
            .composerRowItem()
        }
        if let session {
          // The status bar of the composer: each module is one glass item
          // (Testudo ^1c29x01, D228).
          StatusBarItems(session: session)
        }
        // The free width of the row. The state line of the agent stands on
        // it, so a long title truncates and does not move the buttons.
        Color.clear
          .frame(minWidth: editorStyle.spacing.s, maxWidth: .infinity)
          .composerRowItem()
          .overlay(alignment: .leading) {
            if let session {
              StateBanner(session: session, form: .line, onShowError: showItem.map { action in { action.perform($0) } })
            }
          }
        SpeechInputButton()
        if canCancel {
          stopButton
        }
        if isSubmitting {
          // The submit hook of the host runs (`onComposerSubmit`): the send
          // is in progress.
          EditorProgressView(label: String(localized: "Sending", bundle: .module))
            .controlSize(.small)
            .composerRowItem()
            .accessibilityIdentifier(Self.submitProgressIdentifier)
        } else {
          submitButton
        }
      }
      // Each button of the accessory is its own glass in the container of
      // the floating controls, not a button on another glass, so it keeps
      // the glass style.
      .editorButtonSurface(.content)
      .preference(key: ComposerStateLineShownKey.self, value: session != nil)
    }
  }

  /// The button that submits the prompt.
  private var submitButton: some View {
    circleActionButton(
      title: String(localized: "Send", bundle: .module), symbol: AgentSymbol.send, identifier: Self.submitIdentifier
    ) {
      submit()
    }
    .disabled(!submit.isEnabled)
  }

  /// The button that cancels the work of the session.
  private var stopButton: some View {
    circleActionButton(
      title: String(localized: "Stop", bundle: .module), symbol: AgentSymbol.stop, identifier: Self.stopIdentifier
    ) {
      stop()
    }
  }

  /// A round button of the accessory: an EditorKit `EditorButton` in the
  /// action look, made round by ``SwiftUI/View/circleAction(identifier:)``.
  ///
  /// - Parameters:
  ///   - title: The localized title of the button.
  ///   - symbol: The SF Symbol of the button.
  ///   - identifier: The accessibility identifier of the button, also the id
  ///     of its focus scope.
  ///   - action: What a press does.
  /// - Returns: The button.
  private func circleActionButton(
    title: String, symbol: String, identifier: String, action: @escaping @MainActor () -> Void
  ) -> some View {
    EditorButton(title, systemImage: symbol, look: .action, action: action)
      .circleAction(identifier: identifier)
  }
}

/// Tells the views around a composer that its accessory row shows the state
/// line of the agent (``DefaultPromptAccessory``), so a thread shows no state
/// bar above the composer. The value is `true` when a row shows the line.
struct ComposerStateLineShownKey: PreferenceKey {
  static let defaultValue = false

  static func reduce(value: inout Bool, nextValue: () -> Bool) {
    value = value || nextValue()
  }
}

extension EnvironmentValues {
  /// The action of the Show Error button of the state line of the accessory
  /// row of the composer: it shows a transcript entry, or `nil` for no
  /// button. An ``AgentThreadView`` gives its composer the action that moves
  /// its list to the entry.
  @Entry var composerShowsTranscriptItem: ComposerShowItemAction? = nil
}

/// The action that shows a transcript entry, for the Show Error button of
/// the state line of the accessory row of the composer.
struct ComposerShowItemAction {
  /// Shows the entry with an identity.
  let perform: @MainActor (TranscriptEntry.ID) -> Void
}

extension View {
  /// Gives this item of the accessory row of the composer the height of
  /// the row (``DefaultPromptAccessory/rowItemHeight``).
  ///
  /// - Returns: The view with the height of the row.
  func composerRowItem() -> some View {
    frame(height: DefaultPromptAccessory.rowItemHeight)
  }
}

#Preview("Prompt accessory") {
  @Previewable @State var text = AttributedString()
  DefaultPromptAccessory()
    .environment(\.sessionModel, .previewSample)
    .environment(\.promptText, $text)
    .environment(\.promptSubmitAction, PromptSubmitAction(isEnabled: true) {})
    .environment(\.promptSuggestions, PreviewFixtures.suggestions)
}
