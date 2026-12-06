import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// A ``ToolCallView`` under ``SwiftUI/View/toolCallOutputHidden(_:)``
/// (card ^sb4pnc7): the row shows its header and no body, and has no
/// control that expands the call.
///
/// Each test lays out an expanded call in a window that is never ordered in
/// (``ControlProbe``), and reads the element of a part of the call.
@MainActor @Suite struct ToolCallOutputHiddenTests {
  /// The title of the tool call.
  static let title = "Read the parser"

  /// The tool call entry of each test: a completed read with a raw input.
  /// An expanded call with nothing to show has no body, so the call has an
  /// input.
  static func entry() throws -> ToolCallEntry {
    let item = PreviewTranscriptItem.update(
      .toolCallUpdate(
        ToolCallUpdate(
          toolCallId: ToolCallId(rawValue: "output-hidden"),
          kind: .value(.read),
          rawInput: .value(.object(["path": .string("Parser.swift")])),
          status: .value(.completed),
          title: .value(title))))
    return try #require(PreviewFixtures.entry(item, as: ToolCallEntry.self))
  }

  /// The view of `entry`, with a store that expands each call.
  ///
  /// - Parameter entry: The tool call entry.
  /// - Returns: The view.
  static func expandedView(of entry: ToolCallEntry) -> some View {
    ToolCallView(entry: entry)
      .environment(\.expandedBlocksStore, ExpandedBlocksStore { _ in true })
  }

  /// Tells whether `view` lays out one element with the accessibility
  /// identifier `identifier`.
  ///
  /// - Parameters:
  ///   - identifier: The accessibility identifier.
  ///   - view: The view to lay out.
  /// - Returns: `true` when one element has the identifier.
  static func shows(_ identifier: String, in view: some View) async -> Bool {
    await ControlProbe.read(identifier, in: view) { _ in true } ?? false
  }

  /// A production change that fails this test: ``ToolCallView`` does not
  /// read the value, so an expanded call still shows its body.
  @Test func anExpandedCallWithHiddenOutputShowsNoBody() async throws {
    let entry = try Self.entry()
    let view = Self.expandedView(of: entry).toolCallOutputHidden(true)

    #expect(await !Self.shows(ToolCallView.bodyIdentifier(for: entry.id.rowKey), in: view))
  }

  /// A production change that fails this test: the header of a call with
  /// hidden output is still the button that expands the call.
  @Test func aCallWithHiddenOutputHasNoExpandControl() async throws {
    let entry = try Self.entry()
    let view = Self.expandedView(of: entry).toolCallOutputHidden(true)

    #expect(await !Self.shows(ToolCallView.toggleIdentifier(for: entry.id.rowKey), in: view))
  }

  /// A production change that fails this test: the default of the value
  /// hides the output, so an expanded call shows no body.
  @Test func anExpandedCallShowsItsBodyByDefault() async throws {
    let entry = try Self.entry()

    #expect(await Self.shows(ToolCallView.bodyIdentifier(for: entry.id.rowKey), in: Self.expandedView(of: entry)))
  }

  /// A production change that fails this test: the disclosure of a call
  /// with hidden output follows the decision of the store, so the header
  /// shows an expanded call with no body.
  @Test func anExpandedCallWithHiddenOutputHasNoDisclosure() {
    #expect(TranscriptToolCallHeader.Disclosure(isExpanded: true, outputHidden: true) == .hidden)
  }

  /// A production change that fails this test: the disclosure of a call
  /// with shown output does not follow the decision of the store.
  @Test(arguments: [(false, TranscriptToolCallHeader.Disclosure.collapsed), (true, .expanded)])
  func theDisclosureOfACallWithShownOutputFollowsTheStore(
    isExpanded: Bool, disclosure: TranscriptToolCallHeader.Disclosure
  ) {
    #expect(TranscriptToolCallHeader.Disclosure(isExpanded: isExpanded, outputHidden: false) == disclosure)
  }

  /// A production change that fails this test: the default of the
  /// environment value is `true`.
  @Test func theOutputIsShownByDefault() {
    #expect(EnvironmentValues().toolCallOutputHidden == false)
  }
}
