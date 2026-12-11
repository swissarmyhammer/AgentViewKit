import EditorSwiftUI
import Foundation
import FoundationModelsACP
import FoundationModelsACPClient

/// The text that the inspector rows of the client models show for a value
/// that has no text of its own.
enum InspectionText {
  /// The text of a message: its text blocks for the user, as the thread
  /// shows them, with a blank line between two blocks:
  /// `ThreadExporter.markdown(for:)`, which Copy gives.
  ///
  /// - Parameter content: The content blocks of the message.
  /// - Returns: The text, or an empty text when the message has no text.
  static func text(of content: [FoundationModelsACP.ContentBlock]) -> String {
    ThreadExporter.markdown(for: content)
  }

  /// The text of a step of a plan: its status and its priority, then its
  /// content.
  ///
  /// - Parameters:
  ///   - entry: The step.
  ///   - locale: The locale of the text.
  /// - Returns: The text, such as `In progress, High priority: Write the
  ///   tests`.
  static func step(_ entry: PlanEntry, locale: Locale = .autoupdatingCurrent) -> String {
    let status = EditorStatus(entry.status).summary
    let priority = TaskListView.priorityLabel(entry.priority)
    return String(
      localized: "inspection.plan-step", defaultValue: "\(status), \(priority): \(entry.content)", bundle: .module,
      locale: locale, comment: "A step of a plan in the inspector: its status, its priority, then its text.")
  }

  /// The rows of the steps of a plan: the ``step(_:locale:)`` text of each
  /// step, one row for each step.
  ///
  /// - Parameters:
  ///   - entries: The steps, in plan order.
  ///   - locale: The locale of the text.
  /// - Returns: The texts, in plan order, or no text for a plan with no step.
  static func steps(of entries: [PlanEntry], locale: Locale = .autoupdatingCurrent) -> [String] {
    entries.map { step($0, locale: locale) }
  }

  /// The readable name of a tool kind, such as `Execute` for `execute`.
  ///
  /// The inspector shows it, and the permission card shows it through
  /// `PermissionView.kindName(_:)`, which gives no name for a kind that the
  /// kit does not know.
  ///
  /// - Parameters:
  ///   - kind: The ACP kind of a tool.
  ///   - locale: The locale of the name.
  /// - Returns: The name in the String Catalog, or the wire value of a kind
  ///   that the kit does not know.
  static func kind(_ kind: ToolKind, locale: Locale = .autoupdatingCurrent) -> String {
    switch kind {
    case .read: String(localized: "tool-kind.read", defaultValue: "Read", bundle: .module, locale: locale, comment: toolKindComment)
    case .edit: String(localized: "tool-kind.edit", defaultValue: "Edit", bundle: .module, locale: locale, comment: toolKindComment)
    case .delete:
      String(localized: "tool-kind.delete", defaultValue: "Delete", bundle: .module, locale: locale, comment: toolKindComment)
    case .move: String(localized: "tool-kind.move", defaultValue: "Move", bundle: .module, locale: locale, comment: toolKindComment)
    case .search:
      String(localized: "tool-kind.search", defaultValue: "Search", bundle: .module, locale: locale, comment: toolKindComment)
    case .execute:
      String(localized: "tool-kind.execute", defaultValue: "Execute", bundle: .module, locale: locale, comment: toolKindComment)
    case .think: String(localized: "tool-kind.think", defaultValue: "Think", bundle: .module, locale: locale, comment: toolKindComment)
    case .fetch: String(localized: "tool-kind.fetch", defaultValue: "Fetch", bundle: .module, locale: locale, comment: toolKindComment)
    case .switchMode:
      String(
        localized: "tool-kind.switch-mode", defaultValue: "Switch Mode", bundle: .module, locale: locale,
        comment: toolKindComment)
    case .other: String(localized: "tool-kind.other", defaultValue: "Other", bundle: .module, locale: locale, comment: toolKindComment)
    case .unknown(let wireValue): wireValue
    }
  }

  /// The comment of the name of each tool kind in the String Catalog: the
  /// inspector and the permission card show the name.
  private static let toolKindComment: StaticString =
    "The kind of a tool call in the inspector and on the permission card."

  /// The progress of a plan: the number of its completed steps of the
  /// number of all its steps.
  ///
  /// - Parameters:
  ///   - entries: The steps of the plan.
  ///   - locale: The locale of the text.
  /// - Returns: The text, such as `1 of 3`.
  static func progress(of entries: [PlanEntry], locale: Locale = .autoupdatingCurrent) -> String {
    let completed = entries.count { $0.status == .completed }
    let total = entries.count
    return String(
      localized: "inspection.plan-progress", defaultValue: "\(completed) of \(total)", bundle: .module,
      locale: locale, comment: "The progress of a plan in the inspector: its completed steps of all its steps.")
  }

  /// The sender of a message, from its `_meta.sah.message` object: the
  /// title of the session that sent it, else the name of its agent, else
  /// the id of its session, else the word for the user when the user sent
  /// it through a UI.
  ///
  /// - Parameter message: The `_meta.sah.message` object of the message
  ///   (``SessionMessageView/sender(in:)``), or `nil`.
  /// - Returns: The sender, or `nil` when the message has no such object, or
  ///   the object names no sender.
  static func sender(of message: SAH.SessionMessage?) -> String? {
    guard let sender = message?.sender else { return nil }
    if let name = sender.title ?? sender.agent ?? sender.sessionId?.rawValue { return name }
    return sender.kind == .user ? String(localized: "User", bundle: .module) : nil
  }

  /// The text of the Background row of a tool call: "Yes" for a background
  /// run. The row is a text and not a switch, because the inspector shows
  /// no read-only switch.
  ///
  /// - Parameters:
  ///   - run: The completion token of the background run of the call
  ///     (`ToolCallEntry.backgroundRun`), or `nil` when the call is not a
  ///     background run.
  ///   - locale: The locale of the text.
  /// - Returns: The text, or `nil` when the call is not a background run, so
  ///   the row does not show.
  static func background(of run: String?, locale: Locale = .autoupdatingCurrent) -> String? {
    run.map { _ in
      String(
        localized: "inspection.background-run", defaultValue: "Yes", bundle: .module, locale: locale,
        comment: "The value of the Background row of a tool call in the inspector, for a background run.")
    }
  }
}
