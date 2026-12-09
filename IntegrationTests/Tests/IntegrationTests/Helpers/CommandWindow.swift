import EditorCommands
import EditorCommandsUI
import EditorTestSupport
import SwiftUI
import Testing

/// The window of one hosted test of scopes: the content of the bed under a
/// command system and the key router of EditorKit (`.commandKeyRouting()`),
/// at the root of the harness window, as a host mounts them. The window is
/// never ordered in. It becomes key only when a test sends a key through the
/// application (`HostedViewHarness.sendKey(_:modifiers:)`), so each suite
/// that sends keys runs under `.hostedSerially`.
///
/// Each bed of rows mounts its content through this one mount, and reads the
/// system and the harness from it: the content is the scope of the window
/// and its rows, as each bed builds them, and the mount waits for the beacons
/// of the scopes that the bed names.
@MainActor struct CommandWindow {
  /// The command system of the window.
  let system: CommandSystem

  /// The harness that shows the window.
  let harness: HostedViewHarness<AnyView>

  /// Mounts `content` under the key router and `system`, lets SwiftUI land
  /// the updates of the mount, and waits for the beacon of each scope in
  /// `beacons`.
  ///
  /// - Parameters:
  ///   - system: The command system of the window. A bed passes its own when
  ///     it registers commands before the mount, or reads the system in its
  ///     content.
  ///   - size: The size of the window.
  ///   - beacons: The paths of the scopes whose beacons the mount waits for.
  ///   - content: The content of the window.
  /// - Throws: The error of `#require` when a beacon is not live in time.
  init(
    system: CommandSystem = CommandSystem(), size: CGSize = HostedViewHarness<AnyView>.defaultSize,
    beacons: [FocusPath] = [], @ViewBuilder content: () -> some View
  ) async throws {
    self.system = system
    harness = HostedViewHarness(AnyView(content().commandKeyRouting().commandSystem(system)), size: size)
    await RunLoopBlockFence.afterPendingBlocks()
    try #require(await waitForLiveBeacons(beacons, in: system))
  }
}
