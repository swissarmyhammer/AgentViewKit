import AgentViewKitTestSupport
import AppKit
import EditorCommands
import EditorCommandsUI
import EditorTestSupport
import Foundation
import SwiftUI
import Testing

@testable import AgentViewKit

/// Hosted tests of Copy of a file chip with the pasteboard of the
/// environment (card ^twkd2yt).
///
/// A chip with no service of the host runs its verbs on the presenter of its
/// scope. Copy of that presenter writes to the pasteboard of the
/// environment (`\.pasteboard`), as Copy Message does, so a host that gives
/// its own pasteboard gets the files there. The test runs Edit > Copy as the
/// role `std.copy` at the path of the chip. The window is never ordered in
/// and never key, and no test clicks.
@Suite(.serialized, .hostedSerially) @MainActor struct AttachmentCopyHostedTests {
  /// The size of the host window.
  static let hostSize = CGSize(width: 400, height: 200)

  /// A production change that fails this test: Copy of a chip writes to the
  /// general pasteboard, and not to the pasteboard of the environment.
  @Test func editCopyAtAChipWritesToThePasteboardOfTheEnvironment() async throws {
    let fileSet = try AttachmentFileSet()
    defer { fileSet.remove() }
    let file = fileSet.files[0]
    let system = CommandSystem()
    try await NSPasteboard.withIsolatedAsync { pasteboard in
      let harness = HostedViewHarness(
        AttachmentChip(file)
          .environment(\.pasteboard, pasteboard)
          .commandSystem(system),
        size: Self.hostSize)
      defer { harness.close() }
      harness.render()
      let segment = AgentScopeKind.attachment(file.id)
      let path = try #require(system.registry.tree.nodes.map(\.path).first { $0.segments.last == segment })

      _ = system.registry.resolveRole(.copy, from: path)

      #expect(pasteboard.readObjects(forClasses: [NSURL.self]) as? [URL] == [file.url])
    }
  }
}
