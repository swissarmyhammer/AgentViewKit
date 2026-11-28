import AgentViewKitTestSupport
import AppKit
import EditorTestSupport
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// The thought level field of the composer accessory (TestudoApp D218, card
/// ^qa6mwba).
///
/// Each test lays out a ``DefaultPromptAccessory`` over a preview session in
/// a window that is never ordered in (``ControlProbe``), and reads the field
/// through the accessibility tree. The request sender of the session records
/// each request. No test shows a window or takes the focus.
@MainActor @Suite struct ThoughtLevelAccessoryTests {
  /// The accessory row of `session`.
  ///
  /// - Parameter session: The session model of the environment.
  /// - Returns: The view.
  static func accessory(of session: SessionModel) -> some View {
    DefaultPromptAccessory().environment(\.sessionModel, session)
  }

  /// Reads the thought level field of the accessory of `session`.
  ///
  /// - Parameters:
  ///   - session: The session model of the environment.
  ///   - read: The read of the field.
  /// - Returns: What `read` returns, or `nil` when no single field shows.
  static func readField<Value>(of session: SessionModel, _ read: (NSObject) -> Value) async -> Value? {
    await ControlProbe.read(ThoughtLevelPicker.pickerIdentifier, in: accessory(of: session), read)
  }

  /// A preview session with the thought level option of
  /// ``ConfigOptionCommandsTests``, and the sender of its requests.
  ///
  /// - Returns: The session and the sender.
  static func thoughtSession() -> (SessionModel, PreviewSessionRequestSender) {
    let sender = PreviewSessionRequestSender()
    let session = SessionModel.preview(
      configOptions: [ConfigOptionCommandsTests.thoughtOption()], requestSender: sender)
    return (session, sender)
  }

  /// A production change that fails this test: the accessory shows no
  /// thought level field for a session with the option.
  @Test func theAccessoryShowsOneThoughtLevelFieldWithTheOption() async {
    let (session, _) = Self.thoughtSession()

    let shown = await Self.readField(of: session) { _ in true }

    #expect(shown == true)
  }

  /// A production change that fails this test: the accessory shows a field
  /// for a session with no thought level option.
  @Test func theAccessoryShowsNoThoughtLevelFieldWithNoOption() async {
    let session = SessionModel.preview(requestSender: PreviewSessionRequestSender())

    let shown = await Self.readField(of: session) { _ in true }

    #expect(shown == nil)
  }

  /// A production change that fails this test: the field keeps its field
  /// after a `config_option_update` removes the option.
  @Test func anUpdateWithNoThoughtLevelOptionRemovesTheField() async throws {
    let (session, _) = Self.thoughtSession()
    try #require(await Self.readField(of: session) { _ in true } == true)

    session.apply(ConfigOptionCommandsTests.update([]))
    let shown = await Self.readField(of: session) { _ in true }

    #expect(shown == nil)
  }

  /// A production change that fails this test: the field shows a value that
  /// is not the current value of the option.
  @Test func theFieldShowsTheCurrentValue() async {
    let (session, _) = Self.thoughtSession()

    let value = await Self.readField(of: session, accessibilityValue(of:))

    #expect(value == "Medium")
  }

  /// A production change that fails this test: a choice in the field sends
  /// no request, or sends another option or value.
  @Test func aChoiceInTheFieldSendsSetConfigOptionWithThatValue() async throws {
    let (session, sender) = Self.thoughtSession()

    let ran = await Self.readField(of: session) { performAccessibilityCustomAction(named: "High", on: $0) }
    try #require(ran == true)
    await ObservationWait.until { !sender.sent.isEmpty }

    #expect(
      sender.sent == [
        .setConfigOption(
          SetSessionConfigOptionRequest(
            configId: ConfigOptionCommandsTests.thoughtID, sessionId: session.sessionId,
            value: .id(ConfigOptionCommandsTests.chosenValue)))
      ])
  }
}
