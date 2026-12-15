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
/// is Select Next Option and Up Arrow is Select Previous Option, at the scope
/// of the group in the scope of the card.
///
/// The form is a sign-in card of a connection
/// (``RequestCardFieldKeysHostedTests/showSignIn(schema:)``) with one
/// optional single-choice field `color`. Each test lands the focus on the
/// group, sends the keys, sends the form with Send Answer, and reads the
/// answer that the agent got.
///
/// A person reaches the group with a focus move of the kit (`nav.drillIn`;
/// the Tab key skips radio buttons, as AppKit does without Full Keyboard
/// Access). A click on a radio button selects it, and on macOS does
/// not move the keyboard focus to the control, so the click tests prove that
/// the focus stays where the person was typing.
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
  /// is no key of Select Next Option, or the group has no scope of its own.
  @Test func theDownArrowSelectsTheNextOption() async throws {
    let (signIn, harness) = try await Self.showFocusedGroup()
    defer { signIn.session.close() }
    defer { harness.close() }

    try harness.sendKey(.downArrow)
    try harness.sendKey(.downArrow)

    #expect(try await Self.sentAnswer(of: signIn) == .string("green"))
  }

  /// A production change that fails this test: the Up Arrow in the group is
  /// no key of Select Previous Option.
  @Test func theUpArrowSelectsThePreviousOption() async throws {
    let (signIn, harness) = try await Self.showFocusedGroup()
    defer { signIn.session.close() }
    defer { harness.close() }

    try harness.sendKey(.upArrow)
    try harness.sendKey(.upArrow)

    #expect(try await Self.sentAnswer(of: signIn) == .string("green"))
  }

  // MARK: - Reaching the group

  /// The command that moves the focus from the card into its first child.
  static let drillIn = CommandID("nav.drillIn")

  /// The scope path of the radio group of ``field`` in the card of `signIn`.
  static func groupPath(of signIn: RequestCardFieldKeysHostedTests.SignIn) -> FocusPath {
    ConnectionCommandScopeHostedTests.cardPath(of: signIn.pending)
      .appending(AgentScopeKind.elicitationChoices(field))
  }

  /// Shows the form, and lands the focus on the card, as a jump does.
  static func showFocusedCard() async throws -> (
    RequestCardFieldKeysHostedTests.SignIn, HostedViewHarness<some View>
  ) {
    let (signIn, harness) = try await RequestCardFieldKeysHostedTests.showSignIn(schema: schema)
    try RequestCardFieldKeysHostedTests.land(on: signIn, in: harness)
    return (signIn, harness)
  }

  /// A production change that fails this test: the radio group is no scope
  /// that the focus move of the kit can enter from the card.
  @Test func aFocusMoveIntoTheCardReachesTheGroup() async throws {
    let (signIn, harness) = try await Self.showFocusedCard()
    defer { signIn.session.close() }
    defer { harness.close() }

    #expect(RequestCardFieldKeysHostedTests.perform(Self.drillIn, on: signIn))
    harness.render()

    #expect(signIn.system.geometry.focusedPath(in: harness.window) == Self.groupPath(of: signIn))
  }

  /// A production change that fails this test: the group that a focus move
  /// reached takes no arrow key.
  @Test func theDownArrowAfterAFocusMoveSelectsTheNextOption() async throws {
    let (signIn, harness) = try await Self.showFocusedCard()
    defer { signIn.session.close() }
    defer { harness.close() }
    try #require(RequestCardFieldKeysHostedTests.perform(Self.drillIn, on: signIn))
    harness.render()

    try harness.sendKey(.downArrow)
    try harness.sendKey(.downArrow)

    #expect(try await Self.sentAnswer(of: signIn) == .string("green"))
  }

  // MARK: - Space and Return

  /// A production change that fails this test: Space in a group with no
  /// selected option does not run Press, which selects the first option.
  @Test func spaceInAGroupWithNoSelectionSelectsTheFirstOption() async throws {
    let (signIn, harness) = try await Self.showFocusedGroup()
    defer { signIn.session.close() }
    defer { harness.close() }

    try harness.sendKey(.space)

    #expect(try await Self.sentAnswer(of: signIn) == .string("red"))
  }

  /// A production change that fails this test: Space moves the selection of
  /// a group that has a selected option.
  @Test func spaceInAGroupKeepsTheSelectedOption() async throws {
    let (signIn, harness) = try await Self.showFocusedGroup()
    defer { signIn.session.close() }
    defer { harness.close() }
    try harness.sendKey(.downArrow)
    try harness.sendKey(.downArrow)

    try harness.sendKey(.space)

    #expect(try await Self.sentAnswer(of: signIn) == .string("green"))
  }

  /// A production change that fails this test: Return in the group is no
  /// default action of the card, so it does not send the answer with the
  /// selected option.
  @Test func returnInAGroupSendsTheSelectedOption() async throws {
    let (signIn, harness) = try await Self.showFocusedGroup()
    defer { signIn.session.close() }
    defer { harness.close() }
    try harness.sendKey(.downArrow)
    try harness.sendKey(.downArrow)

    try harness.sendKey(.return)

    let result = try await RequestCardFieldKeysHostedTests.result(of: signIn)
    #expect(result?["content"]?[Self.field] == .string("green"))
  }

  // MARK: - A click

  /// The JSON text of the schema of a form with the one-line field `name`
  /// and the single-choice field ``field``.
  static let textAndChoiceSchema =
    #"{"type": "object", "properties": {"name": {"type": "string", "title": "Name", "maxLength": 40}, "\#(field)": {"type": "string", "title": "Color", "enum": ["red", "green", "blue"]}}}"#

  /// The distance of a click from the top and the leading edge of the group,
  /// in points: inside the radio button of the first option.
  static let firstRadioInset: CGFloat = 9

  /// Clicks the radio button of the first option, `red`.
  static func clickFirstRadio(in harness: HostedViewHarness<some View>) async throws {
    let identifier = ElicitationSingleChoiceField.radioGroupIdentifier(for: field)
    try await harness.sendClick(resolvingWindowPoint: {
      let frame = try #require(harness.frame(identifier: identifier))
      return harness.window.convertPoint(
        fromScreen: NSPoint(x: frame.minX + firstRadioInset, y: frame.maxY - firstRadioInset))
    })
  }

  /// A production change that fails this test: a click on a radio button
  /// moves the keyboard focus out of the text field where the person types.
  @Test func aClickOnARadioButtonKeepsTheFocusInTheTextField() async throws {
    let (signIn, harness) = try await RequestCardFieldKeysHostedTests.showSignIn(
      schema: Self.textAndChoiceSchema)
    defer { signIn.session.close() }
    defer { harness.close() }
    let textView = try RequestCardFieldKeysHostedTests.type(into: "name", in: harness)

    try await Self.clickFirstRadio(in: harness)

    #expect(harness.window.firstResponder === textView)
  }

  /// A production change that fails this test: a click on a radio button
  /// does not select its option.
  @Test func aClickOnARadioButtonSelectsItsOption() async throws {
    let (signIn, harness) = try await RequestCardFieldKeysHostedTests.showSignIn(
      schema: Self.textAndChoiceSchema)
    defer { signIn.session.close() }
    defer { harness.close() }
    _ = try RequestCardFieldKeysHostedTests.type(into: "name", in: harness)

    try await Self.clickFirstRadio(in: harness)

    #expect(try await Self.sentAnswer(of: signIn) == .string("red"))
  }
}
