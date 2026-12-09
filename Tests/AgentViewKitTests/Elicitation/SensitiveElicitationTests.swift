@testable import AgentViewKit
import AgentViewKitTestSupport
import EditorCore
import EditorSwiftUI
import EditorTestSupport
import Foundation
import FoundationModelsACP
import FoundationModelsACPClient
import OSLog
import Testing

/// A sensitive elicitation: the agent asks for a secret with
/// `"sensitive": true` in the `_meta` of `elicitation/create`. The answer
/// stays in no undo history, no model and no log after the send.
@Suite(.serialized) @MainActor struct SensitiveElicitationTests {
  /// The secret answer of the tests.
  static let secret = "sk-test-\(UUID().uuidString)"

  /// The params of a sensitive form request with one text field.
  static let sensitiveParams = #"""
    {"sessionId": "\#(ScriptedSession.sessionID)", "message": "The API key of the server?", "mode": "form",
     "_meta": {"sensitive": true},
     "requestedSchema": {"type": "object", "properties": {"apiKey": {"type": "string"}}, "required": ["apiKey"]}}
    """#

  /// The JSON-RPC id of the request of the agent.
  static let requestID = 7_001

  @Test func sensitiveMetaMarksTheRequest() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let model = session.model

    try await session.sendRequest(ScriptedSession.elicitationMethod, id: Self.requestID, params: Self.sensitiveParams)
    await ObservationWait.until { !model.pendingElicitations.isEmpty }

    #expect(try #require(model.pendingElicitations.first).isSensitive)
  }

  @Test func requestWithNoSensitiveMetaIsNotSensitive() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let model = session.model

    try await session.sendRequest(
      ScriptedSession.elicitationMethod, id: Self.requestID, params: ScriptedSession.formElicitationParams)
    await ObservationWait.until { !model.pendingElicitations.isEmpty }

    #expect(try #require(model.pendingElicitations.first).isSensitive == false)
  }

  /// The property names of the text fields of the name check: keys that
  /// name a secret by EditorKit's word rule, and keys that do not.
  nonisolated static let fieldKeys = [
    "apiKey", "APIKey", "password", "authTokens", "client_secret", "sshKeys", "name", "email", "keyboard",
    "monkey", "tokenizer", "notes", "x2Token", "secretive",
  ]

  /// The context of a text field of a request.
  ///
  /// - Parameters:
  ///   - name: The property name of the field.
  ///   - isSensitive: Whether the request is sensitive.
  ///   - box: The answer of the field.
  /// - Returns: The context.
  static func context(
    name: String, isSensitive: Bool, box: AnswerBox = AnswerBox()
  ) -> ElicitationFieldContext {
    ElicitationFieldContext(
      schema: ElicitationTestFields.field(ElicitationTestFields.text(), name: name), value: box.binding,
      validation: .satisfied, isSensitive: isSensitive)
  }

  /// The own model of a text field of `context` (the model that the field
  /// edits when the host gives no model).
  ///
  /// - Parameter context: The context of the field.
  /// - Returns: The model.
  static func ownModel(_ context: ElicitationFieldContext) -> EditorModel {
    ElicitationTextField.model(supplied: nil, own: OwnModelSlot(editable: true), text: "", context: context)
  }

  /// The context of a field of `kind` in a sensitive request.
  ///
  /// - Parameters:
  ///   - kind: The kind of the field.
  ///   - name: The property name of the field.
  /// - Returns: The context.
  static func sensitiveContext(_ kind: ElicitationFieldSchema.Kind, name: String) -> ElicitationFieldContext {
    ElicitationFieldContext(
      schema: ElicitationTestFields.field(kind, name: name), value: AnswerBox().binding, validation: .satisfied,
      isSensitive: true)
  }

  /// A sensitive request makes a secret field, also when the key names no
  /// secret.
  @Test func aSensitiveAnswerWithANeutralKeyIsASecret() {
    #expect(ElicitationTextField.secrecy(key: "answer", isSensitive: true) == .secret)
    #expect(Self.ownModel(Self.context(name: "answer", isSensitive: true)).secrecy == .secret)
  }

  /// A sensitive number, such as a PIN, is a secret in the number input.
  @Test func theNumberInputOfASensitiveAnswerIsASecret() {
    let context = Self.sensitiveContext(.number(integer: true, minimum: nil, maximum: 9_999), name: "pin")

    #expect(ElicitationNumberField.inputModel(in: OwnModelSlot(editable: true), context: context).secrecy == .secret)
  }

  @Test func theDateInputOfASensitiveAnswerIsASecret() {
    let context = Self.sensitiveContext(.date(dateTime: false), name: "birthday")

    #expect(ElicitationDateField.inputModel(in: OwnModelSlot(editable: true), context: context).secrecy == .secret)
  }

  /// A host gives a plain model for a sensitive answer: the field does not
  /// edit it, and edits its own secret model.
  @Test func aSuppliedModelThatIsNotSecretEnoughIsNotUsed() {
    let context = Self.apiKeyContext(isSensitive: true)
    let plain = EditorModel("")

    let model = ElicitationTextField.model(
      supplied: plain, own: OwnModelSlot(editable: true), text: "", context: context)

    #expect(model !== plain)
    #expect(model.secrecy == .secret)
    #expect(!ElicitationTextField.isStrongEnough(.plain, for: context))
    #expect(!ElicitationTextField.isStrongEnough(.credential, for: context))
  }

  /// A supplied model with the secrecy of the answer, or a stronger one, is
  /// the model that the field edits.
  @Test func aSuppliedModelThatIsSecretEnoughIsUsed() {
    let secret = EditorModel("", secrecy: .secret)
    let credentialContext = Self.apiKeyContext(isSensitive: false)

    let model = ElicitationTextField.model(
      supplied: secret, own: OwnModelSlot(editable: true), text: "", context: credentialContext)

    #expect(model === secret)
  }

  /// A slot that SwiftUI keeps for the field of another request makes a new
  /// model when the secrecy changes, and keeps its model otherwise.
  @Test func theSlotMakesANewModelWhenTheSecrecyChanges() {
    let slot = OwnModelSlot(editable: true)
    let plain = slot.model(text: "", secrecy: .plain)

    let secret = slot.model(text: "", secrecy: .secret)

    #expect(secret !== plain)
    #expect(secret.secrecy == .secret)
    #expect(slot.model(text: "", secrecy: .secret) === secret)
  }

  /// The secret words of the kit are the secret words of EditorKit.
  @Test func theSecretWordsOfTheKitAreTheSecretWordsOfEditorKit() {
    #expect(ElicitationSecretKey.secretWords == SecretFieldNames.secretWords)
  }

  /// The context of the `apiKey` text field of a request.
  ///
  /// - Parameter isSensitive: Whether the request is sensitive.
  /// - Returns: The context.
  static func apiKeyContext(isSensitive: Bool) -> ElicitationFieldContext {
    context(name: "apiKey", isSensitive: isSensitive)
  }

  /// The name check of EditorKit passes for each text field, sensitive or
  /// not: a field whose key names a secret has a marking.
  @Test(arguments: [true, false]) func eachTextFieldWhoseKeyNamesASecretIsMarked(isSensitive: Bool) {
    let fields = Self.fieldKeys.map { key in
      let model = Self.ownModel(Self.context(name: key, isSensitive: isSensitive))
      return (key: key, secrecy: model.secrecy)
    }

    SecretFieldNames.expectMarked(fields)
  }

  /// The rule of the kit is the word rule of EditorKit.
  @Test(arguments: fieldKeys) func theKeyRuleOfTheKitIsTheWordRuleOfEditorKit(key: String) {
    #expect(ElicitationSecretKey.namesSecret(key) == SecretFieldNames.namesSecret(key))
  }

  /// A key that names a secret, in a request that is not sensitive, gives a
  /// credential: the field shows the answer, but keeps no undo history.
  @Test func aKeyThatNamesASecretGivesACredentialWhenTheRequestIsNotSensitive() {
    let model = Self.ownModel(Self.apiKeyContext(isSensitive: false))

    #expect(ElicitationTextField.secrecy(key: "apiKey", isSensitive: false) == .credential)
    #expect(model.secrecy == .credential)
    model.replaceAll(Self.secret, origin: .user)
    model.finalizeUndoGroup()
    #expect(!model.canUndo)
    var dumped = ""
    dump(model, to: &dumped)
    #expect(!dumped.contains(Self.secret))
  }

  @Test func theModelOfASensitiveAnswerIsASecret() {
    let context = Self.apiKeyContext(isSensitive: true)
    let model = Self.ownModel(context)

    #expect(ElicitationTextField.secrecy(of: context) == .secret)
    #expect(model.secrecy == .secret)
    // The id of the field names a key, so the name check of EditorKit fails
    // when the field has no marking.
    SecretFieldNames.expectMarked([(key: context.identifier, secrecy: model.secrecy)])
  }

  @Test func theModelOfAnAnswerThatIsNotSensitiveIsPlain() {
    let context = Self.context(name: "name", isSensitive: false)
    let model = Self.ownModel(context)

    #expect(ElicitationTextField.secrecy(of: context) == .plain)
    #expect(model.secrecy == .plain)
  }

  /// The user types the answer, and then presses Esc (Cancel Edit). No undo
  /// entry holds the typed answer, so ⌘Z does not bring it back.
  @Test func aCancelledSensitiveAnswerLeavesNoUndoEntry() {
    let model = Self.ownModel(Self.apiKeyContext(isSensitive: true))
    let controller = SingleLineFieldController(model: model)
    controller.focusDidBegin()

    model.replaceAll(Self.secret, origin: .user)
    model.finalizeUndoGroup()
    #expect(!model.canUndo)
    #expect(model.undoTop == nil)
    #expect(controller.cancelEdit())
    model.undo()

    #expect(model.text.isEmpty)
    #expect(!model.canUndo)
    #expect(model.undoTop == nil)
  }

  /// The answer that the user typed stays the text of the model, so the form
  /// sends it. A dump of the model does not show it.
  @Test func theSecretModelKeepsTheTypedAnswerAndADumpDoesNotShowIt() {
    let model = Self.ownModel(Self.apiKeyContext(isSensitive: true))

    model.replaceAll(Self.secret, origin: .user)

    #expect(model.text == Self.secret)
    var dumped = ""
    dump(model, to: &dumped)
    #expect(!dumped.contains(Self.secret))
    #expect(!String(describing: model).contains(Self.secret))
    #expect(!String(reflecting: model).contains(Self.secret))
  }

  /// A field that is not sensitive, and whose key names no secret, keeps its
  /// undo history, so the checks of the marked fields above can fail.
  @Test func anAnswerThatIsNotSensitiveKeepsItsUndoHistory() {
    let model = Self.ownModel(Self.context(name: "name", isSensitive: false))

    model.replaceAll("text", origin: .user)
    model.finalizeUndoGroup()

    #expect(model.canUndo)
    model.undo()
    #expect(model.text.isEmpty)
  }

  @Test func acceptedSensitiveAnswerIsNotInTheModelOrTheLog() async throws {
    let start = Date()
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let model = session.model
    try await session.sendRequest(ScriptedSession.elicitationMethod, id: Self.requestID, params: Self.sensitiveParams)
    await ObservationWait.until { !model.pendingElicitations.isEmpty }
    let request = try #require(model.pendingElicitations.first)

    model.acceptElicitation(request.id, content: .object(["apiKey": .string(Self.secret)]))
    await ObservationWait.until { model.pendingElicitations.isEmpty }

    var dumped = ""
    dump(model, to: &dumped)
    #expect(!dumped.contains(Self.secret))
    // The marker shows that the read of the log works, so that the check of
    // the secret is not a check of an empty list.
    let marker = "sensitive-elicitation-marker-\(UUID().uuidString)"
    Logger(subsystem: "AgentViewKitTests", category: "SensitiveElicitation").error("\(marker, privacy: .public)")
    let messages = try Self.logMessages(since: start)
    #expect(messages.contains { $0.contains(marker) })
    #expect(messages.allSatisfy { !$0.contains(Self.secret) })
  }

  /// The log messages of this process since a time.
  static func logMessages(since date: Date) throws -> [String] {
    let store = try OSLogStore(scope: .currentProcessIdentifier)
    return try store.getEntries(at: store.position(date: date)).compactMap { ($0 as? OSLogEntryLog)?.composedMessage }
  }
}
