import AgentViewKitTestSupport
import AppKit
import EditorCommands
import EditorCommandsUI
import EditorTestSupport
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// Tests for the commands of the composer of the host in a read-only thread
/// (TestudoApp D212 and D108): with
/// `threadComposer(placeholder:onSubmit:)`, the thread scope of a read-only
/// session registers Send Message, Move Focus to Composer and Mention…, and Send
/// Message gives the draft to the closure of the host.
///
/// The registry tests register the commands with
/// ``AgentCommandRegistration``, as the mount of a scope does. The thread
/// tests lay out a thread view in an `NSHostingView` with no window, under a
/// command system of the test, and keep the hosting view while they read
/// the registry. The draft of the default composer is in
/// ``PromptDraftStore``, so the tests set it and read it with no window. A
/// side card of the thread keeps the command target of the thread scope, so
/// a send test awaits the end of the submit
/// (``AgentCommandTarget/finishComposerSubmit()``), with no clock. No test
/// shows a window or takes the focus.
@MainActor @Suite struct ThreadComposerCommandTests {
  /// The prompt that the user sends.
  static let prompt = "Run the tests again."

  /// The verbs of the group `compose`, which the composer of the host runs.
  nonisolated static let composeVerbs: [AgentCommandVerb] = [
    .send, .sendNow, .focusComposer, .insertMention, .leaveComposer,
  ]

  /// The verbs that change the session with no composer. A read-only thread
  /// does not register them, also with the composer of the host.
  nonisolated static let sessionChangeVerbs: [AgentCommandVerb] = [
    .cancel, .approvePending, .approveAlways, .approveAndSwitchToAuto, .rejectPending, .rejectAlways,
    .forkFromHere,
  ]

  /// A thread view of a read-only session under a command system of the
  /// test, laid out with no window.
  struct ThreadFixture {
    /// The session model of the thread.
    let session: SessionModel

    /// The command system of the thread.
    let system: CommandSystem

    /// The hosting view, which keeps the thread mounted.
    let hosting: NSView

    /// The parts of the thread that the probe card sees: the command target
    /// of the thread scope.
    let seen: ThreadSlotChainTests.SeenScope

    /// The path of the thread scope.
    var path: FocusPath {
      FocusPath.root(AgentCommandTarget.segment(for: session))
    }

    /// The draft of the default composer of the thread.
    var draft: PromptDraft {
      PromptDraftStore.shared.draft(for: session)
    }

    /// Lays out a thread view of a new read-only session.
    ///
    /// - Parameters:
    ///   - host: The record of the host closure, or `nil` for no composer of
    ///     the host.
    ///   - draft: The text of the draft before the thread shows.
    init(host: ThreadComposerTests.HostRecord?, draft: String = ThreadComposerCommandTests.prompt) {
      let session = ReadOnlyThreadTests.readOnlyModel()
      PromptDraftStore.shared.draft(for: session).text = AttributedString(draft)
      let system = CommandSystem()
      let seen = ThreadSlotChainTests.SeenScope()
      let thread = AgentThreadView(session: session)
        .sideCards { ThreadSlotChainTests.ProbeCard(seen: seen) }
      let view: AnyView =
        if let host {
          AnyView(
            thread.threadComposer(
              placeholder: ThreadComposerTests.placeholder, onSubmit: host.take))
        } else {
          AnyView(thread)
        }
      let hosting = NSHostingView(
        rootView: view.commandSystem(system)
          .frame(width: ThreadSlotChainTests.width, height: ThreadSlotChainTests.height))
      StyleViewHost.layOut(hosting)
      self.session = session
      self.system = system
      self.hosting = hosting
      self.seen = seen
    }

    /// Tells if the registry has `verb` at the thread path.
    ///
    /// - Parameter verb: The verb.
    /// - Returns: `true` when the registry has a definition of the verb.
    func registers(_ verb: AgentCommandVerb) -> Bool {
      system.registry.definition(for: verb.id, at: path) != nil
    }

    /// The availability of Send Message at the thread path.
    var sendAvailability: Availability {
      system.registry.availability(of: AgentCommandVerb.send.id, at: path)
    }

    /// Runs Send Message through the registry at the thread path.
    ///
    /// - Returns: `true` when the command ran.
    func performSend() -> Bool {
      system.registry.perform(AgentCommandVerb.send.id, at: path)
    }

    /// Returns when the submit of the composer that Send started has ended:
    /// the closure of the host returned, and the composer did what its
    /// result tells. The call awaits the run of the submit, with no clock.
    ///
    /// - Parameter sourceLocation: The location of the caller, for an issue.
    func finishSend(sourceLocation: SourceLocation = #_sourceLocation) async throws {
      let target = try #require(
        seen.target, "the thread scope gave no command target", sourceLocation: sourceLocation)
      await target.finishComposerSubmit()
    }
  }

  /// Registers the commands of a scope for a read-only session, with the
  /// fork action of the host, as the mount of a scope does.
  ///
  /// - Parameter host: The record of the host closure, or `nil` for no
  ///   composer of the host.
  /// - Returns: The fixture.
  static func registryFixture(host: ThreadComposerTests.HostRecord?) -> ReadOnlyThreadTests.Fixture {
    let session = ReadOnlyThreadTests.readOnlyModel()
    let target = AgentCommandTarget()
    target.session = session
    target.forkFromHere = AgentCommandsTests.forkAction
    target.hostComposer = host.map(ThreadComposerTests.route(to:))
    let path = FocusPath.root(AgentCommandTarget.segment(for: session))
    var registry = CommandRegistry()
    AgentCommandRegistration.register(target, at: path, into: &registry)
    return ReadOnlyThreadTests.Fixture(target: target, registry: registry, path: path)
  }

  /// Registers the commands of a scope for a read-only session with the
  /// composer of a held host, runs a Send with a text payload, and waits
  /// until the host has the payload. The closure of the host then runs
  /// until the test releases the host.
  ///
  /// - Parameters:
  ///   - host: The record of a held host closure.
  ///   - sourceLocation: The location of the caller, for an issue.
  /// - Returns: The fixture.
  static func registryFixture(
    heldSendTo host: ThreadComposerTests.HostRecord,
    sourceLocation: SourceLocation = #_sourceLocation
  ) async throws -> ReadOnlyThreadTests.Fixture {
    let fixture = registryFixture(host: host)
    try #require(
      fixture.target.run(.send, payload: AgentCommandPayload.text(prompt)),
      sourceLocation: sourceLocation)
    let target = fixture.target
    let arrival = await host.arrival(of: 1) { await target.finishHostSubmission() }
    // A Send that did not call the host stops the test here: the steps after
    // it would wait for a held host that no Send started.
    try #require(arrival == .arrived, "the Send ended with no call of the host", sourceLocation: sourceLocation)
    return fixture
  }

  /// The result of a submit that a test runs in its own task. The result is
  /// observable, so a test can wait until the submit returns.
  @MainActor @Observable final class SubmitRecord {
    /// The result of the submit, or `nil` while the submit runs.
    var result: ComposerSubmitResult?
  }

  // MARK: - Registry

  /// A production change that fails this test: the scope of a read-only
  /// session drops a verb of the group `compose` while the host gives its
  /// composer.
  @Test(arguments: composeVerbs)
  func aReadOnlyScopeWithTheHostComposerRegistersAComposeVerb(_ verb: AgentCommandVerb) {
    let fixture = Self.registryFixture(host: ThreadComposerTests.HostRecord())

    #expect(fixture.registry.definition(for: verb.id, at: fixture.path) != nil)
  }

  /// A production change that fails this test: the composer of the host
  /// also gives Stop, Approve, Reject or Fork to a read-only session.
  @Test(arguments: sessionChangeVerbs)
  func aReadOnlyScopeWithTheHostComposerDoesNotRegisterASessionChangeVerb(
    _ verb: AgentCommandVerb
  ) throws {
    let fixture = Self.registryFixture(host: ThreadComposerTests.HostRecord())
    // A read verb is in the registry, so the registration ran at this path.
    let copyThread = fixture.registry.definition(
      for: AgentCommandVerb.copyThread.id, at: fixture.path)
    try #require(copyThread != nil)

    #expect(fixture.registry.definition(for: verb.id, at: fixture.path) == nil)
  }

  /// A production change that fails this test: a Send with a text payload
  /// in a read-only scope with no composer of the host is available, so it
  /// goes to the read-only model, which refuses it.
  @Test func aSendWithATextPayloadIsNotAvailableInAReadOnlyScopeWithNoHostComposer() {
    let fixture = Self.registryFixture(host: nil)

    let availability = fixture.target.availability(
      of: .send, payload: AgentCommandPayload.text(Self.prompt))

    #expect(availability == .unavailable(reason: AgentCommandTarget.readOnlySendReason))
  }

  /// A production change that fails this test: a Send with a text payload
  /// in a read-only scope with the composer of the host does not give the
  /// payload to the closure of the host, or gives it two times, or a second
  /// Send runs while the closure of the host runs (Testudo D108 and D100: a
  /// command does the same as a typed message).
  ///
  /// The host holds its closure, so the first run does not end. The second
  /// Send returns before the check, and a Send that does not run starts no
  /// run of the host. Thus the check comes after each submit was processed.
  @Test func aSendWithATextPayloadGivesThePayloadToTheHostOneTime() async throws {
    let host = ThreadComposerTests.HostRecord(isHeld: true)
    defer { host.release() }
    let fixture = try await Self.registryFixture(heldSendTo: host)

    let isSecondSendRun = fixture.target.run(
      .send, payload: AgentCommandPayload.text(Self.prompt))

    #expect(!isSecondSendRun && host.texts == [Self.prompt])
  }

  /// A production change that fails this test: a Send with a text payload
  /// is available while the closure of the host runs, so a second submit
  /// can start.
  @Test func aSendWithATextPayloadIsNotAvailableWhileTheHostRuns() async throws {
    let host = ThreadComposerTests.HostRecord(isHeld: true)
    defer { host.release() }
    let fixture = try await Self.registryFixture(heldSendTo: host)

    let availability = fixture.target.availability(
      of: .send, payload: AgentCommandPayload.text(Self.prompt))

    #expect(availability == .unavailable(reason: AgentCommandTarget.reason(for: .send)))
  }

  /// A production change that fails this test: a submit of the composer
  /// calls the closure of the host while a Send with a text payload runs
  /// it, so the host gets two prompts at one time.
  ///
  /// The submit runs in its own task. The wait ends when the submit returns,
  /// or when the host gets a second prompt, so a submit that waits for the
  /// held closure does not stop the test.
  @Test func aComposerSubmitWhileTheHostRunsDoesNotCallTheHost() async throws {
    let host = ThreadComposerTests.HostRecord(isHeld: true)
    defer { host.release() }
    let fixture = try await Self.registryFixture(heldSendTo: host)
    let route = try #require(fixture.target.hostComposer)
    let second = SubmitRecord()
    let submit = Task {
      second.result = await fixture.target.submitToHost(
        ComposerSubmission(AttributedString(Self.prompt), fileRoot: nil), through: route)
    }
    defer { submit.cancel() }

    // The wait ends at the first of two events, with no clock: the second
    // submit returns, or the host gets a second prompt.
    _ = await host.arrival(of: 2) { _ = await submit.value }

    #expect(second.result?.isCancelled == true && host.texts == [Self.prompt])
  }

  /// A production change that fails this test: a Send with a blank text
  /// payload is available in a read-only scope with the composer of the
  /// host.
  @Test func aSendWithABlankTextPayloadIsNotAvailable() {
    let fixture = Self.registryFixture(host: ThreadComposerTests.HostRecord())

    let availability = fixture.target.availability(
      of: .send, payload: AgentCommandPayload.text("  \n"))

    #expect(availability == .unavailable(reason: AgentCommandTarget.reason(for: .send)))
  }

  // MARK: - Thread

  /// A production change that fails this test: the thread scope does not
  /// give the composer of the host to its target, so a read-only thread
  /// drops a verb of the group `compose`.
  @Test(arguments: composeVerbs)
  func aReadOnlyThreadWithTheHostComposerRegistersAComposeVerb(_ verb: AgentCommandVerb) {
    let fixture = ThreadFixture(host: ThreadComposerTests.HostRecord())

    #expect(fixture.registers(verb))
  }

  /// A production change that fails this test: a read-only thread with no
  /// composer of the host registers a verb of the group `compose`.
  @Test(arguments: composeVerbs)
  func aReadOnlyThreadWithNoHostComposerDoesNotRegisterAComposeVerb(_ verb: AgentCommandVerb)
    throws
  {
    let fixture = ThreadFixture(host: nil)
    // A read verb is in the registry, so the scope registered at this path.
    try #require(fixture.registers(.copyThread))

    #expect(!fixture.registers(verb))
  }

  /// A production change that fails this test: Send Message does not give
  /// the draft to the closure of the host, or gives it two times.
  @Test func sendMessageGivesTheDraftToTheHostOneTime() async throws {
    let host = ThreadComposerTests.HostRecord()
    let fixture = ThreadFixture(host: host)
    try #require(fixture.performSend())

    try await fixture.finishSend()

    #expect(host.texts == [Self.prompt])
  }

  /// A production change that fails this test: after the host took the
  /// prompt, the draft keeps the text.
  @Test func sendMessageClearsTheDraftWhenTheHostReturns() async throws {
    let host = ThreadComposerTests.HostRecord()
    let fixture = ThreadFixture(host: host)
    try #require(fixture.performSend())

    try await fixture.finishSend()

    try #require(host.texts.count == 1, "the host did not get the prompt")
    #expect(fixture.draft.text.characters.isEmpty)
  }

  /// A production change that fails this test: Send Message is available
  /// while the closure of the host runs, so a second submit can start.
  @Test func sendMessageIsNotAvailableWhileTheHostRuns() async throws {
    let host = ThreadComposerTests.HostRecord(isHeld: true)
    defer { host.release() }
    let fixture = ThreadFixture(host: host)
    try #require(fixture.performSend())
    let arrival = await host.arrival(of: 1) { try? await fixture.finishSend() }
    try #require(arrival == .arrived, "the Send ended with no call of the host")

    #expect(fixture.sendAvailability == .unavailable(reason: AgentCommandTarget.reason(for: .send)))
  }

  /// A production change that fails this test: Send Message is available,
  /// or is not registered, for a blank draft in a read-only thread with the
  /// composer of the host.
  @Test func sendMessageIsNotAvailableForABlankDraft() {
    let fixture = ThreadFixture(host: ThreadComposerTests.HostRecord(), draft: "  \n")

    #expect(fixture.sendAvailability == .unavailable(reason: AgentCommandTarget.reason(for: .send)))
  }
}
