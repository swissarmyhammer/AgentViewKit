@testable import AgentViewKit
import AgentViewKitTestSupport
import Foundation
import Observation
import Testing

/// The availability of Jump to Next Prompt and Jump to Previous Prompt does
/// not track the rows in view (card ^xvc9wg2).
///
/// The menu-bar mirror of EditorKit evaluates the availability of each item
/// in its body. When the availability reads
/// ``ScrollAnchorManager/visibleIDs``, each change of the rows in view, at
/// the start and the end of each flick, builds the whole menu bar again.
@MainActor struct JumpAvailabilityObservationTests {
  /// Tells whether `verb` is available, in an evaluation that Observation
  /// tracks, as the body of the menu mirror evaluates it.
  ///
  /// - Parameters:
  ///   - verb: The jump verb.
  ///   - fixture: The command system and the scope.
  ///   - changes: The counter that the `onChange` of the tracking adds to.
  /// - Returns: The availability of `verb`.
  /// - Throws: When the registry has no definition of `verb`.
  static func observedAvailability(
    of verb: AgentCommandVerb, in fixture: AgentCommandsTests.Fixture, changes: CallCounter
  ) throws -> Bool {
    let definition = try #require(fixture.system.registry.definition(for: verb.id, at: fixture.path))
    return withObservationTracking {
      definition.make(nil).availability(in: fixture.system.context()).isAvailable
    } onChange: {
      MainActor.assumeIsolated { changes.count += 1 }
    }
  }

  @Test(arguments: [AgentCommandVerb.jumpToNext, .jumpToPrevious])
  func aChangeOfTheRowsInViewDoesNotChangeTheJumpAvailability(verb: AgentCommandVerb) async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let userKeys = try await AgentCommandsTests.sendTurns(to: session)
    let keys = session.model.transcript.map(\.rowKey)
    let anchors = ScrollAnchorManager { _ in }
    anchors.noteVisible(ids: [keys[0], keys[1]], distanceFromBottom: .greatestFiniteMagnitude)
    let fixture = AgentCommandsTests.makeFixture(session: session.model) { $0.anchors = anchors }
    let changes = CallCounter()

    let isAvailable = try Self.observedAvailability(of: verb, in: fixture, changes: changes)
    anchors.noteScrollByUser()
    anchors.noteVisible(ids: [keys[3], userKeys[2]], distanceFromBottom: .greatestFiniteMagnitude)

    #expect(isAvailable)
    #expect(changes.count == 0)
  }

  @Test(arguments: [AgentCommandVerb.jumpToNext, .jumpToPrevious])
  func aJumpWithNoPromptInItsDirectionDoesNotScroll(verb: AgentCommandVerb) async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let userKeys = try await AgentCommandsTests.sendTurns(to: session)
    var targets: [ScrollAnchorTarget] = []
    let anchors = ScrollAnchorManager { targets.append($0) }
    let edge = verb == .jumpToNext ? try #require(userKeys.last) : try #require(userKeys.first)
    anchors.noteVisible(ids: [edge], distanceFromBottom: .greatestFiniteMagnitude)
    let fixture = AgentCommandsTests.makeFixture(session: session.model) { $0.anchors = anchors }

    _ = fixture.system.perform(verb.id)

    #expect(targets.isEmpty)
  }

  @Test(arguments: [AgentCommandVerb.jumpToNext, .jumpToPrevious])
  func aTranscriptWithNoPromptHasNoJump(verb: AgentCommandVerb) async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let anchors = ScrollAnchorManager { _ in }
    let fixture = AgentCommandsTests.makeFixture(session: session.model) { $0.anchors = anchors }

    #expect(try !AgentCommandsTests.isAvailable(verb, in: fixture))
  }
}
