import AgentViewKitStyle
import Foundation
import Testing

/// Checks the start and the end of a reload through the public API of
/// ``ReloadPhase``, as a host that draws its own Reload button writes them.
@Suite @MainActor struct ReloadPhaseStartEndTests {
  @Test func startingAReloadMovesToReloadingWithTheIdentityItReturns() {
    var phase = ReloadPhase.idle

    let id = phase.startReload()

    #expect(phase == .reloading(id: id))
  }

  @Test func eachStartGivesANewIdentity() {
    var phase = ReloadPhase.idle

    let first = phase.startReload()
    let second = phase.startReload()

    #expect(first != second)
  }

  @Test func endingTheCurrentReloadWritesItsOutcome() {
    var phase = ReloadPhase.idle
    let id = phase.startReload()

    phase.endReload(id, in: .failed("The server went away"))

    #expect(phase == .failed("The server went away"))
  }

  @Test func aStaleIdentityDoesNotChangeThePhase() {
    var phase = ReloadPhase.idle
    let stale = phase.startReload()
    let current = phase.startReload()

    phase.endReload(stale, in: .failed("late"))

    #expect(phase == .reloading(id: current))
  }

  @Test func anEndedEpisodeIgnoresTheReloadInFlight() {
    var phase = ReloadPhase.idle
    let id = phase.startReload()
    phase = .idle

    phase.endReload(id, in: .failed("late"))

    #expect(phase == .idle)
  }
}
