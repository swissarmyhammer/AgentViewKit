import EditorCommands
import EditorSwiftUI
import Foundation

// The commands of the buttons of the items of a thread (card ^y9b0k3f).
// Each item adds its commands at its own scope (``OwnScopeCommandView``):
//
// | Command | Id | Scope | Available |
// | --- | --- | --- | --- |
// | Show Reasoning / Hide Reasoning | `agent.toggleReasoning` | the thought row | always |
// | Use Suggestion | `agent.useSuggestion` | the suggestion chip | always |
// | Retry Message | `agent.retryMessage` | the agent message | while the thread can retry |
// | Edit Message | `agent.editMessage` | the user message | while the thread can edit |
//
// The Copy button of a message runs Copy Message (`agent.copyMessage`) of
// the thread scope, with the message of its scope.

extension CommandID {
  /// `agent.toggleReasoning`: Show Reasoning, or Hide Reasoning while the
  /// block is open. It opens or closes the reasoning block of its scope.
  static let toggleReasoning = CommandID(AgentCommandVerb.idPrefix + "toggleReasoning")

  /// `agent.useSuggestion`: Use Suggestion. It puts the suggestion of its
  /// chip in the composer.
  static let useSuggestion = CommandID(AgentCommandVerb.idPrefix + "useSuggestion")

  /// `agent.retryMessage`: Retry Message. It sends the last user message
  /// before the agent message of its scope again.
  static let retryMessage = CommandID(AgentCommandVerb.idPrefix + "retryMessage")

  /// `agent.editMessage`: Edit Message. It puts the text of the user
  /// message of its scope in the composer.
  static let editMessage = CommandID(AgentCommandVerb.idPrefix + "editMessage")
}

/// The places of the item button commands in the context menu of their
/// item. A lower value comes first.
private enum ItemButtonCommandPlacement {
  /// The context menu group of the actions on the item, the group of Copy
  /// Message.
  static let itemGroup = 0

  /// The order of Show Reasoning and Hide Reasoning: the first row.
  static let first: Double = 0

  /// The order of Retry Message and Edit Message: after Copy Message, Copy
  /// Code Block and Fork from Here.
  static let afterFork: Double = 3
}

extension CommandDefinition {
  /// The definition of Show Reasoning / Hide Reasoning
  /// (`agent.toggleReasoning`).
  ///
  /// The title and the symbol follow the state of the block when the
  /// definition is made, so the item adds a new definition when the state
  /// changes.
  ///
  /// - Parameters:
  ///   - isExpanded: Tells if the block is open.
  ///   - toggle: Opens or closes the block.
  /// - Returns: The definition, with a row in the context menu of the
  ///   thought.
  static func toggleReasoning(
    isExpanded: @escaping @MainActor () -> Bool, _ toggle: @escaping @MainActor () -> Void
  ) -> CommandDefinition {
    let expanded = isExpanded()
    let title =
      expanded
      ? String(localized: "Hide Reasoning", bundle: .module) : String(localized: "Show Reasoning", bundle: .module)
    return .kitAction(
      KitCommandPresentation(
        id: .toggleReasoning, title: title,
        icon: expanded ? ReasoningHeader.expandedSymbol : EditorSymbol.action(.disclosure).systemImage,
        contextMenu: ContextMenuPlacement(
          group: ItemButtonCommandPlacement.itemGroup, order: ItemButtonCommandPlacement.first)),
      toggle)
  }

  /// The definition of Use Suggestion (`agent.useSuggestion`) for one chip.
  ///
  /// - Parameters:
  ///   - suggestion: The suggested prompt of the chip. It is the caption of
  ///     the button of the command.
  ///   - use: Puts the suggestion in the composer.
  /// - Returns: The definition.
  static func useSuggestion(
    _ suggestion: String, _ use: @escaping @MainActor (String) -> Void
  ) -> CommandDefinition {
    .kitAction(
      KitCommandPresentation(
        id: .useSuggestion, title: String(localized: "Use Suggestion", bundle: .module), buttonTitle: suggestion,
        icon: SuggestionsView.chipSymbol)
    ) { use(suggestion) }
  }

  /// The definition of Retry Message (`agent.retryMessage`).
  ///
  /// - Parameters:
  ///   - isAvailable: Tells if the thread can send the message again.
  ///   - retry: Sends the last user message before the agent message again.
  /// - Returns: The definition, with the button title Retry and a row in the
  ///   context menu of the message.
  static func retryMessage(
    isAvailable: @escaping @MainActor () -> Bool, _ retry: @escaping @MainActor () -> Void
  ) -> CommandDefinition {
    .kitAction(
      KitCommandPresentation(
        id: .retryMessage, title: String(localized: "Retry Message", bundle: .module),
        buttonTitle: MessageActions.Action.retry.title, icon: MessageActions.Action.retry.systemImage,
        contextMenu: ContextMenuPlacement(
          group: ItemButtonCommandPlacement.itemGroup, order: ItemButtonCommandPlacement.afterFork)),
      unavailable: .messageCannotChange, isAvailable: isAvailable, retry)
  }

  /// The definition of Edit Message (`agent.editMessage`).
  ///
  /// - Parameters:
  ///   - isAvailable: Tells if the thread has a composer for the text.
  ///   - edit: Puts the text of the user message in the composer.
  /// - Returns: The definition, with the button title Edit and a row in the
  ///   context menu of the message.
  static func editMessage(
    isAvailable: @escaping @MainActor () -> Bool, _ edit: @escaping @MainActor () -> Void
  ) -> CommandDefinition {
    .kitAction(
      KitCommandPresentation(
        id: .editMessage, title: String(localized: "Edit Message", bundle: .module),
        buttonTitle: MessageActions.Action.edit.title, icon: MessageActions.Action.edit.systemImage,
        contextMenu: ContextMenuPlacement(
          group: ItemButtonCommandPlacement.itemGroup, order: ItemButtonCommandPlacement.afterFork)),
      unavailable: .messageCannotChange, isAvailable: isAvailable, edit)
  }
}

nonisolated extension Availability {
  /// The availability of Retry Message and Edit Message while the thread
  /// has no session or no composer for the message.
  static var messageCannotChange: Availability {
    .unavailable(reason: String(localized: "The thread cannot change this message now.", bundle: .module))
  }
}
