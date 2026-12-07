import AgentViewKitTestSupport
import FoundationModelsACPClient
import Observation
import SwiftUI
import Testing

@testable import AgentViewKit

/// Tests for the composer of the host in a read-only thread (TestudoApp
/// D212, design sections 5.3 and 5.4): `threadComposer(placeholder:onSubmit:)`.
///
/// The slot tests lay out a thread view in an `NSHostingView` with no window,
/// with a probe in the composer slot. The probe keeps the placeholder and the
/// submit hook that the slot gives to the composer. The submit tests call
/// that hook directly. No test shows a window or takes the focus.
@MainActor @Suite struct ThreadComposerTests {
  /// The placeholder of the host.
  static let placeholder = "Message to continue in Testudo"

  /// The prompt that the user sends.
  static let prompt = "Run the tests again."

  /// The texts that the host closure got, in order. While ``isHeld`` is
  /// `true`, the closure does not return until the test calls
  /// ``release()``. ``arrival(of:)`` waits, with no clock, until the closure
  /// has a number of texts, and ``arrival(of:or:)`` also ends when a run
  /// ends with no call of the closure.
  @MainActor @Observable final class HostRecord {
    /// Each text that the host closure got, in order.
    var texts: [String] = []

    /// Whether the closure waits for ``release()`` before it returns.
    @ObservationIgnored let isHeld: Bool

    /// The wait of each held closure that did not return yet.
    @ObservationIgnored private var holds: [CheckedContinuation<Void, Never>] = []

    /// The waits of ``arrival(of:)`` that did not end yet, with the count
    /// of texts that each one waits for.
    @ObservationIgnored private var arrivals: [(count: Int, wait: CheckedContinuation<Void, Never>)] = []

    /// Makes a record.
    ///
    /// - Parameter isHeld: Whether the closure waits for ``release()``.
    init(isHeld: Bool = false) {
      self.isHeld = isHeld
    }

    /// The host closure, which keeps each text.
    ///
    /// - Parameter text: The text of the prompt.
    func take(_ text: String) async {
      texts.append(text)
      let arrived = arrivals.filter { $0.count <= texts.count }
      arrivals.removeAll { $0.count <= texts.count }
      for arrival in arrived { arrival.wait.resume() }
      if isHeld {
        await withCheckedContinuation { holds.append($0) }
      }
    }

    /// Waits until the host closure got a number of texts. The wait has no
    /// time limit and reads no clock: the closure ends it when the text
    /// comes, also when the system is slow to run the closure.
    ///
    /// - Parameter count: The number of texts to wait for.
    func arrival(of count: Int) async {
      guard texts.count < count else { return }
      await withCheckedContinuation { arrivals.append((count, $0)) }
    }

    /// What ended a wait of ``arrival(of:or:)``.
    enum Arrival: Equatable {
      /// The closure got the number of texts.
      case arrived

      /// The run ended before the closure got the number of texts: the
      /// host was not called.
      case endedWithoutHost
    }

    /// Waits until the closure got a number of texts, or until a run ends,
    /// whichever comes first. Both ends are events, not a time: a change
    /// that never calls the host makes the wait end with
    /// ``Arrival/endedWithoutHost``, and does not hang the test. The other
    /// wait goes on in its own task, and ends when the test releases the
    /// host.
    ///
    /// - Parameters:
    ///   - count: The number of texts to wait for.
    ///   - end: Returns when the run ends.
    /// - Returns: The first event.
    func arrival(of count: Int, or end: @escaping @MainActor @Sendable () async -> Void) async -> Arrival {
      let (events, event) = AsyncStream<Arrival>.makeStream()
      Task { @MainActor in
        await self.arrival(of: count)
        event.yield(.arrived)
      }
      Task { @MainActor in
        await end()
        event.yield(.endedWithoutHost)
      }
      var first = events.makeAsyncIterator()
      return await first.next() ?? .endedWithoutHost
    }

    /// Lets each held closure return.
    func release() {
      let released = holds
      holds = []
      for hold in released { hold.resume() }
    }
  }

  /// What the composer slot gave to the probe.
  @MainActor final class SlotRecord {
    /// Whether the slot showed the probe.
    var isShown = false

    /// The placeholder that the slot gave, or `nil`.
    var placeholder: String?

    /// The submit hook that the slot gave, or `nil`.
    var hook: ComposerSubmitHook?
  }

  /// A view in the composer slot that keeps what the slot gives to it.
  struct ComposerProbe: View {
    /// The record that gets what the slot gives.
    let record: SlotRecord

    /// The placeholder of the environment.
    @Environment(\.promptPlaceholder) private var placeholder

    /// The submit hook of the environment.
    @Environment(\.composerSubmitHook) private var hook

    var body: some View {
      Color.clear
        .onChange(of: placeholder, initial: true) {
          record.isShown = true
          record.placeholder = placeholder
          record.hook = hook
        }
    }
  }

  /// Lays out a thread of `session` with a probe in the composer slot.
  ///
  /// - Parameters:
  ///   - session: The session model of the thread.
  ///   - host: The record of the host closure, or `nil` for no composer of
  ///     the host.
  /// - Returns: What the slot gave to the probe.
  static func layOut(_ session: SessionModel, host: HostRecord?) -> SlotRecord {
    let record = SlotRecord()
    let thread = AgentThreadView(session: session) { ComposerProbe(record: record) }
    let view: AnyView =
      if let host {
        AnyView(thread.threadComposer(placeholder: placeholder, onSubmit: host.take))
      } else {
        AnyView(thread)
      }
    StyleViewHost.layOut(
      view.frame(width: ThreadSlotChainTests.width, height: ThreadSlotChainTests.height))
    return record
  }

  /// The route of a host composer whose closure keeps each text in `host`.
  ///
  /// - Parameter host: The record of the host closure.
  /// - Returns: The route.
  static func route(to host: HostRecord) -> ThreadComposerRoute {
    ThreadComposerRoute(placeholder: placeholder, onSubmit: host.take)
  }

  // MARK: - Slot

  /// A production change that fails this test: the thread shows no
  /// composer slot for a read-only session with the composer of the host.
  @Test func aReadOnlyThreadWithTheHostComposerShowsTheComposer() {
    let record = Self.layOut(ReadOnlyThreadTests.readOnlyModel(), host: HostRecord())

    #expect(record.isShown)
  }

  /// A production change that fails this test: the thread shows the
  /// composer slot for a read-only session with no composer of the host
  /// (TestudoApp D208 (i)).
  @Test func aReadOnlyThreadWithNoHostComposerShowsNoComposer() {
    let record = Self.layOut(ReadOnlyThreadTests.readOnlyModel(), host: nil)

    #expect(!record.isShown)
  }

  /// A production change that fails this test: the slot does not give the
  /// placeholder of the host to the composer.
  @Test func theComposerOfAReadOnlyThreadGetsThePlaceholderOfTheHost() {
    let record = Self.layOut(ReadOnlyThreadTests.readOnlyModel(), host: HostRecord())

    #expect(record.placeholder == Self.placeholder)
  }

  /// A production change that fails this test: the composer of the host
  /// changes the placeholder of a live thread.
  @Test func aLiveThreadKeepsItsOwnPlaceholder() throws {
    let record = Self.layOut(ThreadSlotChainTests.session(), host: HostRecord())
    // The slot showed the probe, so the record can show a placeholder.
    try #require(record.isShown)

    #expect(record.placeholder == nil)
  }

  /// A production change that fails this test: the composer of the host
  /// takes the prompts of a live thread.
  @Test func aLiveThreadKeepsItsOwnSubmit() throws {
    let record = Self.layOut(ThreadSlotChainTests.session(), host: HostRecord())
    // The slot showed the probe, so the record can show a hook.
    try #require(record.isShown)

    #expect(record.hook == nil)
  }

  /// A production change that fails this test: the composer modifier, or
  /// the header modifier, returns a view that drops the value of the other
  /// in this order.
  ///
  /// - Parameter composerFirst: Whether the composer modifier is nearest to
  ///   the thread.
  @Test(arguments: [true, false])
  func theThreadShowsTheHeaderAndTheComposerInEachOrder(composerFirst: Bool) {
    let header = SlotProbeRecord()
    let record = SlotRecord()
    let thread = AgentThreadView(session: ReadOnlyThreadTests.readOnlyModel()) {
      ComposerProbe(record: record)
    }
    let view: AnyView =
      if composerFirst {
        AnyView(
          thread.threadComposer(placeholder: Self.placeholder) { _ in }
            .threadHeader { SlotProbe(record: header) })
      } else {
        AnyView(
          thread.threadHeader { SlotProbe(record: header) }
            .threadComposer(placeholder: Self.placeholder) { _ in })
      }

    StyleViewHost.layOut(
      view.frame(width: ThreadSlotChainTests.width, height: ThreadSlotChainTests.height))

    #expect(header.isShown && record.placeholder == Self.placeholder)
  }

  // MARK: - Submit

  /// A production change that fails this test: the slot of a read-only
  /// thread does not route a submit to the closure of the host.
  @Test func aSubmitInAReadOnlyThreadCallsTheHostOneTimeWithTheText() async throws {
    let host = HostRecord()
    let record = Self.layOut(ReadOnlyThreadTests.readOnlyModel(), host: host)
    let hook = try #require(record.hook)

    _ = await hook(ComposerSubmission(AttributedString(Self.prompt), fileRoot: nil))

    #expect(host.texts == [Self.prompt])
  }

  /// A production change that fails this test: the route does not tell the
  /// composer that the host took the prompt, so the composer sends the
  /// prompt to the session or keeps the text.
  @Test func aSubmitToTheHostConsumesThePrompt() async {
    let result = await Self.route(to: HostRecord())
      .submit(ComposerSubmission(AttributedString(Self.prompt), fileRoot: nil))

    #expect(result.isConsumed)
  }

  /// A production change that fails this test: after the host took the
  /// prompt, the composer keeps the text.
  @Test func aSubmitToTheHostClearsTheText() async throws {
    let composer = try ComposerSubmitFixture()
    let result = await Self.route(to: HostRecord())
      .submit(ComposerSubmission(composer.text, fileRoot: nil))

    _ = composer.apply(result)

    #expect(composer.text.characters.isEmpty)
  }

  /// A production change that fails this test: the route calls the host
  /// with a blank text.
  @Test func aBlankTextDoesNotCallTheHost() async {
    let host = HostRecord()

    _ = await Self.route(to: host).submit(ComposerSubmission(AttributedString("  \n"), fileRoot: nil))

    #expect(host.texts.isEmpty)
  }

  /// A production change that fails this test: the route clears a blank
  /// text or sends it.
  @Test func aBlankTextIsCancelled() async {
    let result = await Self.route(to: HostRecord())
      .submit(ComposerSubmission(AttributedString("  \n"), fileRoot: nil))

    #expect(result.isCancelled)
  }

  // MARK: - Placeholder

  /// A production change that fails this test: the composer does not show
  /// the placeholder of the environment.
  @Test func thePromptInputShowsThePlaceholderOfTheEnvironment() {
    let shown = PromptInputView<EditorKitPromptEditor, DefaultPromptAccessory>.placeholder(
      host: Self.placeholder)

    #expect(shown == Self.placeholder)
  }

  /// A production change that fails this test: with no placeholder in the
  /// environment, the composer does not show the placeholder of the kit.
  @Test func thePromptInputShowsThePlaceholderOfTheKitWithNoHostPlaceholder() {
    typealias Input = PromptInputView<EditorKitPromptEditor, DefaultPromptAccessory>

    #expect(Input.placeholder(host: nil) == Input.placeholder)
  }

  // MARK: - Accessory

  /// A production change that fails this test: the accessory of a
  /// read-only session shows the mode picker, whose change the model
  /// refuses.
  @Test func theAccessoryOfAReadOnlySessionShowsNoModePicker() {
    #expect(!DefaultPromptAccessory.showsModePicker(for: ReadOnlyThreadTests.readOnlyModel()))
  }

  /// A production change that fails this test: the accessory of a live
  /// session hides the mode picker.
  @Test func theAccessoryOfALiveSessionShowsTheModePicker() {
    #expect(DefaultPromptAccessory.showsModePicker(for: ThreadSlotChainTests.session()))
  }
}
