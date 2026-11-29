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

  /// The text of a step of a plan: its status, then its content.
  ///
  /// - Parameters:
  ///   - entry: The step.
  ///   - locale: The locale of the text.
  /// - Returns: The text, such as `In progress: Write the tests`.
  static func step(_ entry: PlanEntry, locale: Locale = .autoupdatingCurrent) -> String {
    let status = EditorStatus(entry.status).summary
    return String(
      localized: "inspection.plan-step", defaultValue: "\(status): \(entry.content)", bundle: .module,
      locale: locale, comment: "A step of a plan in the inspector: its status, then its text.")
  }

  /// The text of the steps of a plan: the `plan-steps` template over the
  /// ``step(_:locale:)`` text of each step.
  ///
  /// - Parameters:
  ///   - entries: The steps, in plan order.
  ///   - templates: The templates of the text.
  ///   - locale: The locale of the text.
  /// - Returns: The text, one step on each line, or an empty text for a plan
  ///   with no step.
  static func steps(
    of entries: [PlanEntry], templates: TextTemplates = .bundled, locale: Locale = .autoupdatingCurrent
  ) -> String {
    templates.render(.planSteps, model: ["steps": entries.map { step($0, locale: locale) }])
  }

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
}
