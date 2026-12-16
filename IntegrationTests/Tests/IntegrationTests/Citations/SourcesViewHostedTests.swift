import AgentViewKitTestSupport
import AppKit
import EditorSwiftUI
import EditorTestSupport
import Foundation
import SwiftUI
import Testing

@testable import AgentViewKit

/// A button that opens a URL through the `openURL` action of the environment.
private struct OpenURLButton: View {
  /// The accessibility identifier of the button.
  static let identifier = "open-url-button"

  /// The URL to open.
  let url: URL

  @Environment(\.openURL) private var openURL

  var body: some View {
    Button("Open") { openURL(url) }
      .accessibilityIdentifier(Self.identifier)
  }
}

@Suite(.serialized, .hostedSerially) @MainActor struct SourcesViewHostedTests {
  /// The size of the host view.
  static let hostSize = CGSize(width: 600, height: 600)

  /// The text of the cited message: two paragraphs.
  static let text = "First claim.\n\nSecond claim."

  /// The height of the tall spacer in the scroll test, in points.
  static let spacerHeight: CGFloat = 3_000

  /// The first source.
  static let alpha = CitationSource(
    id: "alpha", title: "Alpha Guide", url: URL(string: "https://example.com/docs/alpha.html")!,
    snippet: "About alpha.")

  /// The second source.
  static let beta = CitationSource(
    id: "beta", title: "Beta Notes", url: URL(string: "https://example.com/docs/beta.html")!, snippet: "")

  /// A payload with two sources. Each paragraph cites one source at its end.
  static let payload = CitationPayload(
    sources: [alpha, beta],
    markers: [
      CitationMarker(sourceID: "alpha", paragraphIndex: 0, offset: 12),
      CitationMarker(sourceID: "beta", paragraphIndex: 1, offset: 13),
    ])

  // MARK: - Helpers

  /// Makes a response of ``text`` with the citations of the payload, and the
  /// footer of the payload below it, in one citation scope.
  ///
  /// - Parameters:
  ///   - id: The id of the response view.
  ///   - cache: The cache that keeps the model of the response.
  /// - Returns: The view.
  static func citedResponse(id: String, cache: CodeBlockModelCache) -> some View {
    VStack {
      ResponseView(id: id, markdown: text, citations: payload)
      SourcesView(payload: payload)
    }
    .citationScope()
    .environment(\.codeBlockModelCache, cache)
  }

  /// The accessibility label of the citation chip of the source at
  /// `index`: "Citation N: title".
  ///
  /// - Parameter index: The one-based number of the source.
  /// - Returns: The label.
  static func chipLabel(index: Int) -> String {
    EditorSwiftUIStrings.citationLabel(number: index, title: payload.sources[index - 1].title)
  }

  /// Mounts the cited response `id`, and renders it after the syntax parse
  /// of its model.
  ///
  /// - Parameter id: The id of the response view.
  /// - Returns: The harness. The caller closes it.
  /// - Throws: An issue when the cache has no model for the response.
  static func mountCitedResponse(id: String) async throws -> HostedViewHarness<some View> {
    let cache = CodeBlockModelCache()
    let harness = HostedViewHarness(citedResponse(id: id, cache: cache), size: hostSize)
    harness.render()
    let model = try #require(ResponseTextChecks.model(of: id, in: cache))
    await ResponseTextChecks.renderParsed(model, in: harness)
    return harness
  }

  /// Tells whether a row shows the highlight.
  ///
  /// - Parameters:
  ///   - harness: The harness.
  ///   - index: The one-based number of the row.
  /// - Returns: `true` when the number of the row has the highlighted value.
  static func isHighlighted<Content: View>(_ harness: HostedViewHarness<Content>, index: Int)
    -> Bool
  {
    harness.element(identifier: SourcesView.numberIdentifier(index: index))?.value
      == SourcesView.highlightedValue
  }

  // MARK: - Footer

  @Test func aFooterWithTwoSourcesHasTwoRows() {
    let harness = HostedViewHarness(SourcesView(payload: Self.payload), size: Self.hostSize)
    defer { harness.close() }
    harness.render()

    #expect(harness.element(identifier: SourcesView.identifier) != nil)
    #expect(harness.element(identifier: SourcesView.rowIdentifier(index: 1)) != nil)
    #expect(harness.element(identifier: SourcesView.rowIdentifier(index: 2)) != nil)
    #expect(harness.element(identifier: SourcesView.rowIdentifier(index: 3)) == nil)
    #expect(
      harness.element(identifier: SourcesView.numberIdentifier(index: 2))?.label == "Source 2")
    let labels = harness.accessibilityElements().compactMap(\.label)
    #expect(labels.contains("Alpha Guide"))
    #expect(labels.contains("Beta Notes"))
    #expect(labels.contains { $0.contains("About alpha.") })
  }

  @Test func aPressOnARowOpensItsSource() throws {
    let recorder = OpenedURLRecorder()
    let harness = HostedViewHarness(
      SourcesView(payload: Self.payload)
        .environment(\.openURL, OpenURLAction(handler: recorder.open)),
      size: Self.hostSize)
    defer { harness.close() }
    harness.render()

    try harness.perform(.press, on: SourcesView.cardIdentifier(index: 1))

    #expect(recorder.urls == [Self.alpha.url])
  }

  @Test func aCollapsedFooterShowsNoRow() {
    let harness = HostedViewHarness(
      SourcesView(payload: Self.payload, isExpanded: false), size: Self.hostSize)
    defer { harness.close() }
    harness.render()

    #expect(harness.element(identifier: SourcesView.identifier) != nil)
    #expect(harness.element(identifier: SourcesView.rowIdentifier(index: 1)) == nil)
  }

  // MARK: - Chips

  @Test func eachCitedParagraphShowsItsChip() async throws {
    let harness = try await Self.mountCitedResponse(id: "cited-chips")
    defer { harness.close() }

    #expect(ResponseTextChecks.node(labeled: Self.chipLabel(index: 1), in: harness) != nil)
    #expect(ResponseTextChecks.node(labeled: Self.chipLabel(index: 2), in: harness) != nil)
  }

  @Test func aResponseWithNoCitationsShowsNoChip() {
    let harness = HostedViewHarness(
      ResponseView(id: "uncited", markdown: Self.text), size: Self.hostSize)
    defer { harness.close() }
    harness.render()

    #expect(ResponseTextChecks.texts(in: harness) == [Self.text])
    #expect(ResponseTextChecks.node(labeled: Self.chipLabel(index: 1), in: harness) == nil)
  }

  /// A press on a chip selects its source, as a press on an
  /// ``InlineCitation`` pill does.
  @Test func aPressOnChipTwoHighlightsRowTwo() async throws {
    let harness = try await Self.mountCitedResponse(id: "cited-press")
    defer { harness.close() }
    #expect(!Self.isHighlighted(harness, index: 2))
    let chip = try #require(ResponseTextChecks.node(labeled: Self.chipLabel(index: 2), in: harness))

    #expect(try performAccessibilityPress(on: chip))
    harness.render()

    #expect(Self.isHighlighted(harness, index: 2))
    #expect(!Self.isHighlighted(harness, index: 1))
  }

  @Test func aStandaloneInlineCitationHighlightsItsRow() throws {
    let harness = HostedViewHarness(
      VStack {
        InlineCitation(index: 1)
        SourcesView(payload: Self.payload)
      }
      .citationScope(),
      size: Self.hostSize)
    defer { harness.close() }
    harness.render()

    try harness.perform(.press, on: InlineCitation.identifier(index: 1))

    #expect(Self.isHighlighted(harness, index: 1))
    #expect(!Self.isHighlighted(harness, index: 2))
  }

  /// A pill opens a collapsed footer and highlights the row of its source.
  ///
  /// The footer opens in the `onChange` action of the render pass of the
  /// press. That action changes the state of the footer, so one more render
  /// pass shows the row.
  @Test func aPillOpensACollapsedFooter() throws {
    let harness = HostedViewHarness(
      VStack {
        InlineCitation(index: 2)
        SourcesView(payload: Self.payload, isExpanded: false)
      }
      .citationScope(),
      size: Self.hostSize)
    defer { harness.close() }
    harness.render()

    try harness.perform(.press, on: InlineCitation.identifier(index: 2))
    harness.render()

    #expect(Self.isHighlighted(harness, index: 2))
  }

  /// A pill scrolls the row of its source into view.
  ///
  /// The row scrolls in a main-actor task after the render pass of the press,
  /// and reports the scroll through
  /// ``SwiftUI/EnvironmentValues/citationScrollReport`` in the same step. The
  /// test waits for that report, so it reads the scroll position after the
  /// scroll, with no clock.
  @Test func aPillScrollsItsRowIntoView() async throws {
    let scrolls = ReportRecorder<Int>()
    let harness = HostedViewHarness(
      ScrollView {
        VStack {
          InlineCitation(index: 2)
          Color.clear.frame(height: Self.spacerHeight)
          SourcesView(payload: Self.payload)
        }
      }
      .citationScope()
      .environment(\.citationScrollReport, scrolls.report))
    defer { harness.close() }
    harness.render()
    let scrollView = try #require(views(ofType: NSScrollView.self, in: harness.hostingView).first)
    #expect(scrollView.contentView.bounds.minY == 0)

    try harness.perform(.press, on: InlineCitation.identifier(index: 2))
    // The pill selects its row in the same step, and the row then starts the
    // scroll task. A press that selected nothing stops the test here.
    try #require(Self.isHighlighted(harness, index: 2))
    await ObservationWait.until(within: BoundedWait.defaultBound) { !scrolls.values.isEmpty }

    #expect(scrolls.values.count == 1)
    #expect(scrollView.contentView.bounds.minY > 0)
  }

  // MARK: - Accent

  /// A link of the sources list shows the link mark in place of an accent
  /// text color: the accent is only for the selection and the focus (card
  /// ^y2mrfxt).
  @Test func aLinkInTheSourcesListShowsTheLinkMark() {
    let harness = HostedViewHarness(SourcesView(payload: Self.payload), size: Self.hostSize)
    defer { harness.close() }
    harness.render()

    #expect(harness.element(identifier: SourcesView.linkMarkIdentifier(index: 1))?.label == "Link")
    #expect(harness.element(identifier: SourcesView.linkMarkIdentifier(index: 2))?.label == "Link")
  }

  // MARK: - Local files

  /// A production change that fails this test: a source with a `file:` URL
  /// shows as a web link card, not as the path chip of the file (^vh7p0fm).
  @Test func aFileSourceShowsThePathChipAndAWebSourceKeepsTheCard() throws {
    let file = CitationSource(
      id: "file", title: "Notes", url: URL(filePath: "/Users/sample/Notes/plan.md"), snippet: "")
    let payload = CitationPayload(sources: [file, Self.beta], markers: [])
    let harness = HostedViewHarness(SourcesView(payload: payload), size: Self.hostSize)
    defer { harness.close() }
    harness.render()

    let chip = try #require(harness.element(identifier: SourcesView.pathIdentifier(index: 1)))
    #expect(chip.value == "/Users/sample/Notes/plan.md")
    #expect(harness.element(identifier: SourcesView.cardIdentifier(index: 1)) == nil)
    #expect(harness.element(identifier: SourcesView.linkMarkIdentifier(index: 1)) == nil)
    #expect(harness.element(identifier: SourcesView.cardIdentifier(index: 2)) != nil)
    #expect(harness.element(identifier: SourcesView.pathIdentifier(index: 2)) == nil)
  }

  /// A press on the chip of a file source selects the file for the inspector.
  @Test func aPressOnTheChipOfAFileSourceSelectsTheFile() throws {
    let url = URL(filePath: "/Users/sample/Notes/plan.md")
    let file = CitationSource(id: "file", title: "Notes", url: url, snippet: "")
    let selection = InspectorSelection()
    let harness = HostedViewHarness(
      SourcesView(payload: CitationPayload(sources: [file], markers: []))
        .environment(\.inspectorSelection, selection),
      size: Self.hostSize)
    defer { harness.close() }
    harness.render()

    try harness.perform(.press, on: SourcesView.pathIdentifier(index: 1))

    #expect(selection.attachments.map(\.url) == [url])
  }

  // MARK: - Links

  @Test func aCitationLinkInTheScopeHighlightsItsRow() throws {
    let recorder = OpenedURLRecorder()
    let url = try #require(InlineCitation.url(index: 2))
    let harness = HostedViewHarness(
      VStack {
        OpenURLButton(url: url)
        SourcesView(payload: Self.payload)
      }
      .citationScope()
      .environment(\.openURL, OpenURLAction(handler: recorder.open)),
      size: Self.hostSize)
    defer { harness.close() }
    harness.render()

    try harness.perform(.press, on: OpenURLButton.identifier)

    #expect(Self.isHighlighted(harness, index: 2))
    #expect(recorder.urls.isEmpty)
  }

  @Test func anOtherLinkInTheScopeGoesToTheOuterAction() throws {
    let recorder = OpenedURLRecorder()
    let url = try #require(URL(string: "https://example.com/page"))
    let harness = HostedViewHarness(
      OpenURLButton(url: url)
        .citationScope()
        .environment(\.openURL, OpenURLAction(handler: recorder.open)),
      size: Self.hostSize)
    defer { harness.close() }
    harness.render()

    try harness.perform(.press, on: OpenURLButton.identifier)

    #expect(recorder.urls == [url])
  }
}
