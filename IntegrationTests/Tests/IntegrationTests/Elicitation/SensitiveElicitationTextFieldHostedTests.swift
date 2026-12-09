@testable import AgentViewKit
import AgentViewKitTestSupport
import AppKit
import EditorCommands
import EditorCommandsUI
import Foundation
import FoundationModelsACP
import SwiftUI
import Testing

/// Hosted tests of the text field of a sensitive answer: the agent sends
/// `"sensitive": true` in the `_meta` of the request, and
/// ``ElicitationTextField`` edits an EditorKit model with the `secret`
/// secrecy, in the one-line `SingleLineField` and in the multi-line
/// `EditorView`.
///
/// The text view shows a bullet for each character, so neither its text nor
/// its accessibility value holds the answer. No undo entry holds the answer,
/// so ⌘Z after Esc does not bring it back. The form sends the answer that the
/// user typed.
@Suite(.serialized, .hostedSerially) @MainActor struct SensitiveElicitationTextFieldHostedTests {
  /// The secret answer of the tests.
  static let secret = "sk-hosted-\(UUID().uuidString.prefix(8))"

  /// The control identifier of the `apiKey` field.
  static let control = ElicitationFieldView.controlIdentifier(for: "apiKey")

  /// The params of a sensitive request with the one required text field
  /// `apiKey`.
  ///
  /// - Parameter maxLength: The `maxLength` of the field: one-line at
  ///   ``ElicitationTextField/multiLineThreshold`` or less, and multi-line
  ///   with `nil`.
  /// - Returns: The JSON text of the params.
  static func params(maxLength: Int?) -> String {
    let length = maxLength.map { #", "maxLength": \#($0)"# } ?? ""
    return #"""
      {"sessionId": "\#(ScriptedSession.sessionID)", "message": "The API key of the server?", "mode": "form",
       "_meta": {"sensitive": true},
       "requestedSchema": {"type": "object", "properties": {"apiKey": {"type": "string"\#(length)}},
                           "required": ["apiKey"]}}
      """#
  }

  /// The params of the one-line field.
  static let oneLineParams = params(maxLength: 100)

  /// The params of the multi-line field.
  static let multiLineParams = params(maxLength: nil)

  /// The result of a form that sends ``secret``.
  static var accepted: JSONValue {
    get throws { try JSONValue(json: #"{"action": "accept", "content": {"apiKey": "\#(secret)"}}"#) }
  }

  /// Expects that the text view and the accessibility value of the field do
  /// not show ``secret``.
  ///
  /// - Parameters:
  ///   - textView: The text view of the field.
  ///   - harness: The harness that shows the field.
  ///   - sourceLocation: The location of the caller, for the failure report.
  static func expectTheAnswerIsNotShown(
    in textView: NSTextView, harness: HostedViewHarness<some View>,
    sourceLocation: SourceLocation = #_sourceLocation
  ) {
    #expect(!textView.string.contains(secret), sourceLocation: sourceLocation)
    #expect(harness.element(identifier: control)?.value?.contains(secret) != true, sourceLocation: sourceLocation)
  }

  @Test func theOneLineFieldShowsNoAnswerAndReturnSendsTheAnswer() async throws {
    let mounted = try await ElicitationTextFieldEditingHostedTests.mount(Self.oneLineParams)
    defer { mounted.form.close() }
    let harness = mounted.form.harness

    let textView = try SingleLineFieldChecks.type(Self.secret, intoFieldWith: Self.control, in: harness)

    Self.expectTheAnswerIsNotShown(in: textView, harness: harness)
    #expect(!textView.string.isEmpty)
    #expect(!mounted.window.stack.canUndo)
    try harness.sendKey(.return)
    #expect(try await mounted.form.result() == Self.accepted)
  }

  /// Esc (Cancel Edit) puts back the empty answer of the focus-in. No undo
  /// entry holds the typed answer, so ⌘Z does not bring it back.
  @Test func escapeThenUndoInTheOneLineFieldDoesNotBringTheAnswerBack() async throws {
    let mounted = try await ElicitationTextFieldEditingHostedTests.mount(Self.oneLineParams)
    defer { mounted.form.close() }
    let harness = mounted.form.harness
    let window = mounted.window

    let textView = try SingleLineFieldChecks.type(Self.secret, intoFieldWith: Self.control, in: harness)
    try harness.sendKey(.escape)
    #expect(!window.stack.canUndo)
    _ = window.system.registry.perform(.undo, at: window.path)
    await window.stack.waitUntilIdle()
    harness.render()

    #expect(textView.string.isEmpty)
    #expect(!window.stack.canUndo)
    #expect(harness.element(identifier: ElicitationView.submitIdentifier)?.isEnabled == false)
    #expect(mounted.form.session.model.pendingElicitations.count == 1)
  }

  @Test func theMultiLineFieldShowsNoAnswerAndSubmitSendsTheAnswer() async throws {
    let mounted = try await ElicitationTextFieldEditingHostedTests.mount(Self.multiLineParams)
    defer { mounted.form.close() }
    let harness = mounted.form.harness

    let textView = try SingleLineFieldChecks.type(Self.secret, intoFieldWith: Self.control, in: harness)

    Self.expectTheAnswerIsNotShown(in: textView, harness: harness)
    #expect(!textView.string.isEmpty)
    #expect(!mounted.window.stack.canUndo)
    try harness.perform(.press, on: ElicitationView.submitIdentifier)
    #expect(try await mounted.form.result() == Self.accepted)
  }
}
