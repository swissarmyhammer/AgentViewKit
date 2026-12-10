import AgentViewKitTestSupport
import AppKit
import EditorCommands
import EditorCommandsUI
import EditorTestSupport
import FoundationModelsACP
import SwiftUI
import Testing

@testable import AgentViewKit

/// Hosted tests of the keys of the radio group of a single-choice field,
/// through the key router of the window (`.commandKeyRouting()`): Down Arrow
/// is Select Next Choice and Up Arrow is Select Previous Choice, at the scope
/// of the group in the scope of the card.
///
/// The form is a sign-in card of a connection
/// (``RequestCardFieldKeysHostedTests/showSignIn(schema:)``) with one
/// optional single-choice field `color`. Each test lands the focus on the
/// group, sends the keys, sends the form with Send Answer, and reads the
/// answer that the agent got.
@Suite(.serialized, .hostedSerially) @MainActor struct ElicitationChoiceKeysHostedTests {
  /// The name of the single-choice field.
  static let field = "color"

  /// The JSON text of the schema of a form with one optional single-choice
  /// field ``field`` with three options.
  static let schema =
    #"{"type": "object", "properties": {"\#(field)": {"type": "string", "title": "Color", "enum": ["red", "green", "blue"]}}}"#

  /// Shows the form, and lands the focus on the radio group of ``field``.
  ///
  /// - Returns: The sign-in card and the harness that shows the deck.
  /// - Throws: An issue when no card shows, or EditorKit does not land the
  ///   focus on the group.
  static func showFocusedGroup() async throws -> (
    RequestCardFieldKeysHostedTests.SignIn, HostedViewHarness<some View>
  ) {
    let (signIn, harness) = try await RequestCardFieldKeysHostedTests.showSignIn(schema: schema)
    let group = ConnectionCommandScopeHostedTests.cardPath(of: signIn.pending)
      .appending(AgentScopeKind.elicitationChoices(field))
    try #require(signIn.system.geometry.requestFocus(at: group))
    harness.render()
    return (signIn, harness)
  }

  /// Sends the form with Send Answer, and gives the answer of ``field``
  /// that the agent got.
  ///
  /// - Parameter signIn: The sign-in card.
  /// - Returns: The answer, or `nil` when the content has none.
  /// - Throws: The error of the login.
  static func sentAnswer(of signIn: RequestCardFieldKeysHostedTests.SignIn) async throws -> JSONValue? {
    #expect(RequestCardFieldKeysHostedTests.perform(.submitElicitation, on: signIn))
    let result = try await RequestCardFieldKeysHostedTests.result(of: signIn)
    return result?["content"]?[field]
  }

  /// A production change that fails this test: the Down Arrow in the group
  /// is no key of Select Next Choice, or the group has no scope of its own.
  @Test func theDownArrowSelectsTheNextOption() async throws {
    let (signIn, harness) = try await Self.showFocusedGroup()
    defer { signIn.session.close() }
    defer { harness.close() }

    try harness.sendKey(.downArrow)
    try harness.sendKey(.downArrow)

    #expect(try await Self.sentAnswer(of: signIn) == .string("green"))
  }

  /// A production change that fails this test: the Up Arrow in the group is
  /// no key of Select Previous Choice.
  @Test func theUpArrowSelectsThePreviousOption() async throws {
    let (signIn, harness) = try await Self.showFocusedGroup()
    defer { signIn.session.close() }
    defer { harness.close() }

    try harness.sendKey(.upArrow)
    try harness.sendKey(.upArrow)

    #expect(try await Self.sentAnswer(of: signIn) == .string("green"))
  }
}
