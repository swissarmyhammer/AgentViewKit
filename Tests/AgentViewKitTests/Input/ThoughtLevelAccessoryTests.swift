import AgentViewKitTestSupport
import AppKit
import EditorTestSupport
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// The thought level field and the composer accessory (TestudoApp D218, card
/// ^qa6mwba; card ^2n371zc).
///
/// The accessory row shows no thought level field: the reasoning effort is
/// in the menus and in the context menu (``ConfigValueCommand``). The
/// ``ThoughtLevelPicker`` stays a view that a host can put in its own row.
///
/// Each test lays out a view over a preview session in a window that is
/// never ordered in (``ControlProbe``), and reads the field through the
/// accessibility tree. The request sender of the session records each
/// request. No test shows a window or takes the focus.
@MainActor @Suite struct ThoughtLevelAccessoryTests {
  /// The accessory row of `session`.
  ///
  /// - Parameter session: The session model of the environment.
  /// - Returns: The view.
  static func accessory(of session: SessionModel) -> some View {
    DefaultPromptAccessory().environment(\.sessionModel, session)
  }

  /// Tells if the accessory row of `session` shows one control with
  /// `identifier`.
  ///
  /// - Parameters:
  ///   - identifier: The accessibility identifier of the control.
  ///   - session: The session model of the environment.
  /// - Returns: `true` when one control shows, `nil` when no single control
  ///   shows.
  static func accessoryShows(_ identifier: String, of session: SessionModel) async -> Bool? {
    await ControlProbe.read(identifier, in: accessory(of: session)) { _ in true }
  }

  /// Reads the thought level field of the ``ThoughtLevelPicker`` of
  /// `session`.
  ///
  /// - Parameters:
  ///   - session: The session model of the picker.
  ///   - read: The read of the field.
  /// - Returns: What `read` returns, or `nil` when no single field shows.
  static func readField<Value>(of session: SessionModel, _ read: (NSObject) -> Value) async -> Value? {
    await ControlProbe.read(ThoughtLevelPicker.pickerIdentifier, in: ThoughtLevelPicker(session: session), read)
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

  // MARK: - The accessory

  /// A production change that fails this test: the accessory row shows a
  /// thought level field, which takes space in the composer.
  @Test func theAccessoryShowsNoThoughtLevelFieldWithTheOption() async {
    let (session, _) = Self.thoughtSession()

    let shown = await Self.accessoryShows(ThoughtLevelPicker.pickerIdentifier, of: session)

    #expect(shown == nil)
  }

  /// A production change that fails this test: the accessory row loses the
  /// permission mode picker with the thought level field.
  @Test func theAccessoryKeepsThePermissionModePicker() async {
    let session = SessionModel.preview(
      configOptions: PreviewFixtures.configOptions + [ConfigOptionCommandsTests.thoughtOption()],
      requestSender: PreviewSessionRequestSender())

    let shown = await Self.accessoryShows(PermissionModePicker.pickerIdentifier, of: session)

    #expect(shown == true)
  }

  // MARK: - The picker

  /// A production change that fails this test: the picker shows no thought
  /// level field for a session with the option.
  @Test func thePickerShowsOneThoughtLevelFieldWithTheOption() async {
    let (session, _) = Self.thoughtSession()

    let shown = await Self.readField(of: session) { _ in true }

    #expect(shown == true)
  }

  /// A production change that fails this test: the picker shows a field for
  /// a session with no thought level option.
  @Test func thePickerShowsNoThoughtLevelFieldWithNoOption() async {
    let session = SessionModel.preview(requestSender: PreviewSessionRequestSender())

    let shown = await Self.readField(of: session) { _ in true }

    #expect(shown == nil)
  }

  /// A production change that fails this test: the picker keeps its field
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
