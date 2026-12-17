import AgentViewKitTestSupport
import EditorTestSupport
import FoundationModelsACP
import SwiftUI
import Testing

@testable import AgentViewKit

/// The folder of each row of a ``SessionListView`` that is not for one folder
/// is the path chip of the kit (^0sghcav): the symbol alone when the row has
/// no room for its name, the whole path as its accessibility value, and no text of the
/// raw path.
@Suite(.serialized, .hostedSerially) @MainActor struct SessionFolderChipHostedTests {
  /// The width of a list too narrow for the name of a folder, in points.
  nonisolated static let narrowWidth: CGFloat = 200

  /// The width of a list with room for the whole chip, in points.
  nonisolated static let wideWidth: CGFloat = 640

  /// The height of the list, in points.
  static let height: CGFloat = 640

  /// The largest difference that layout rounding makes, in points.
  static let tolerance: CGFloat = 1

  /// The two sessions of the first page and their folders.
  static let sessions = [
    (SessionPickerConnectionModelHostedTests.row(ScriptedSession.sessionID), ScriptedSession.sessionID,
     SessionPickerConnectionModelHostedTests.listedDirectory),
    (SessionPickerConnectionModelHostedTests.row(SessionPickerConnectionModelHostedTests.closedSessionID),
     SessionPickerConnectionModelHostedTests.closedSessionID, SessionPickerConnectionModelHostedTests.docsDirectory),
  ]

  /// Mounts the list of `session` at `width` and waits for its first refresh.
  static func mount(
    _ session: ScriptedSession, cwd: AbsolutePath? = nil, width: CGFloat
  ) async -> HostedViewHarness<some View> {
    let calls = ReportRecorder<String?>()
    let harness = HostedViewHarness(
      SessionListView(connection: session.connection, cwd: cwd, onOpen: { _ in })
        .environment(\.sessionListCallReport, calls.report),
      size: CGSize(width: width, height: height))
    await harness.renderAfter { !calls.values.isEmpty }
    return harness
  }

  @Test(arguments: [narrowWidth, wideWidth]) func eachRowHoldsOneFolderChipWithTheWholePath(width: CGFloat) async throws {
    let session = try await SessionPickerConnectionModelHostedTests.openSession()
    defer { session.close() }
    let harness = await Self.mount(session, width: width)
    defer { harness.close() }

    for (_, id, folder) in Self.sessions {
      let chip = try #require(
        harness.element(identifier: SessionListView.folderIdentifier(for: SessionId(rawValue: id))), "\(id)")
      #expect(chip.value == folder)
      let frame = try #require(harness.frame(identifier: SessionListView.folderIdentifier(for: SessionId(rawValue: id))))
      if width == Self.narrowWidth {
        // The chip has the first claim on the width, up to its share of the
        // row, so a short folder name shows its name in a narrow row, as
        // the chip does when it has the room. It never passes its share.
        #expect(frame.maxX <= width + Self.tolerance, "the chip is inside the row: \(frame)")
        #expect(frame.width <= width * 0.8 + Self.tolerance, "the chip leaves the title its room: \(frame)")
      }
    }
    // A static text that holds a folder path would be the raw path as text.
    let freeText = harness.accessibilityElements().filter { element in
      element.role == "AXStaticText"
        && Self.sessions.contains { [element.label, element.value].contains($0.2) }
    }
    #expect(freeText.isEmpty)
  }

  @Test func eachRowHasTheSameHeightForAShortAndALongFolder() async throws {
    let session = try await SessionPickerConnectionModelHostedTests.openSession()
    defer { session.close() }
    let harness = await Self.mount(session, width: Self.narrowWidth)
    defer { harness.close() }

    let heights = Self.sessions.compactMap { harness.frame(identifier: $0.0)?.height }
    #expect(heights.count == Self.sessions.count)
    #expect(Set(heights.map { ($0 / Self.tolerance).rounded() }).count == 1, "\(heights)")
  }

  @Test func aListForOneFolderShowsNoFolderChip() async throws {
    let session = try await SessionPickerConnectionModelHostedTests.openSession()
    defer { session.close() }
    let folder = AbsolutePath(rawValue: SessionPickerConnectionModelHostedTests.listedDirectory)
    let harness = await Self.mount(session, cwd: folder, width: Self.wideWidth)
    defer { harness.close() }

    let chips = harness.accessibilityElements().compactMap(\.identifier).filter {
      $0.hasPrefix(SessionListView.folderIdentifierPrefix)
    }
    #expect(chips.isEmpty)
  }
}
