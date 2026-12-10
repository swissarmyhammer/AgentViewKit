@testable import AgentViewKit
import AgentViewKitTestSupport
import EditorCommands
import EditorCommandsUI
import EditorInspectorTestSupport
import EditorTestSupport
import FoundationModelsACP
import SwiftUI
import Testing

/// Hosted tests of the editing of the input of an ``ElicitationDateField``:
/// EditorKit's `DateField`, in an ``ElicitationView`` in the scope of its
/// card, under a root command scope, in the `en_US` locale and in UTC.
///
/// Each edit writes the date that the whole text names, so the form is
/// complete as soon as the typed date is, and one Return (or Command-Return)
/// runs Submit Answer of the card, as in a one-line text field and in a Mac
/// dialog (card ^jsjt7y8).
@Suite(.serialized, .hostedSerially) @MainActor struct ElicitationDateFieldEditingHostedTests {
  /// The control identifier of the `day` field.
  static let control = ElicitationFieldView.controlIdentifier(for: "day")

  /// The params of a request with the one required `date` field `day`.
  static var requiredDayParams: String {
    ElicitationViewHostedTests.makeFormParams(
      properties: ["day": #"{"type": "string", "title": "Day", "format": "date"}"#], required: ["day"])
  }

  /// A production change that fails this test: the date field writes its
  /// answer only at a commit, so Submit Answer is not available at the first
  /// Return, and the field keeps that Return as its Commit Edit.
  @Test(arguments: SingleLineFieldChecks.submitModifiers)
  func returnWritesTheTypedDateAndSubmitsTheForm(modifiers: SwiftUI.EventModifiers) async throws {
    let system = CommandSystem()
    let form = try await ElicitationViewHostedTests.mount(Self.requiredDayParams) { form in
      SingleLineFieldChecks.scoped(
        form.commandScope(segment: AgentScopeKind.elicitation(form.request.id))
          .environment(\.locale, ElicitationFieldViewsHostedTests.dateLocale).environment(\.timeZone, .gmt),
        in: system)
    }
    defer { form.close() }

    try form.harness.inspectorDriver.replace(with: ElicitationFieldViewsHostedTests.dayText, in: Self.control)
    try form.harness.sendKey(.return, modifiers: modifiers)

    let accepted = try JSONValue(
      json: #"{"action": "accept", "content": {"day": "\#(ElicitationFieldViewsHostedTests.dayAnswer)"}}"#)
    #expect(try await form.result() == accepted)
  }
}
