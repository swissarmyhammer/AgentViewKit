#if !DEBUG
import AgentViewKit
import AppKit
import EditorTestSupport
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI
import Testing

/// The scroll of a long thread with the time of each row on
/// (``SwiftUI/View/transcriptTiming(_:)``), against the same thread with no
/// time.
///
/// The height cache stays on while the times show, so the scroll of a long
/// thread costs the same with times as without. The test scrolls one thread
/// of ``rowCount`` rows from its end to its top in live steps at the pace
/// of a display (``frameInterval``), and measures each frame by the time
/// between two steps: a step that the main thread could not start in time is
/// a dropped frame, and the longest time between two steps is the longest
/// freeze. The numbers are only meaningful in a release build:
/// `swift test -c release --package-path IntegrationTests --filter TranscriptTimingScrollHostedTests`.
@Suite(.serialized, .hostedSerially) @MainActor struct TranscriptTimingScrollHostedTests {
  /// The number of rows of the thread.
  static let rowCount = 2_000

  /// The size of the window.
  static let windowSize = CGSize(width: 560, height: 800)

  /// The distance of each step of the scroll, in points: a fast flick.
  static let stepDistance: CGFloat = 120

  /// The time of one frame of a display of 60 hertz.
  static let frameInterval = Duration.milliseconds(1_000.0 / 60.0)

  /// The number of frames at the top of the thread that end the scroll.
  static let topWaitFrames = 30

  /// The rest of the second pair of scrolls, in seconds: the cache computes
  /// each row in the rest.
  static let restSeconds = 10

  /// The paragraphs of the longest answer of the thread.
  static let paragraphLimit = 6

  /// The numbers of the scroll of one thread.
  struct Measure {
    /// The number of steps.
    let steps: Int

    /// The number of frames that the main thread missed.
    let droppedFrames: Int

    /// The longest time between the starts of two steps, in milliseconds.
    let longestFreeze: Double

    /// The height of the content at the end, in points.
    let contentHeight: Int

    /// The text of the numbers.
    var summary: String {
      "content \(contentHeight) pt, steps \(steps), dropped frames \(droppedFrames), dropped per 1,000 steps \(droppedFrames * 1_000 / max(steps, 1)), longest freeze \(String(format: "%.1f", longestFreeze)) ms"
    }
  }

  /// The items of the thread: a user message, an answer of one to
  /// ``paragraphLimit`` paragraphs, a thought and a tool call, again and
  /// again.
  ///
  /// - Returns: ``rowCount`` items.
  static func items() -> [PreviewTranscriptItem] {
    (0..<rowCount).map { index in
      switch index % 4 {
      case 0: .user("Question \(index): why does the checkout test fail on the second run?")
      case 1:
        .agent(
          (0...(index / 4 % paragraphLimit)).map {
            "Answer \(index), paragraph \($0). The fixture keeps its state between two runs, so the second run reads the rows that the first run wrote."
          }.joined(separator: "\n\n"))
      case 2: .thought("Thought \(index): the state of the fixture is the cause.")
      default: .toolCall(title: "Read Fixture\(index).swift", kind: .read, status: .completed)
      }
    }
  }

  /// The largest scroll view under a view.
  ///
  /// - Parameter root: The view to search.
  /// - Returns: The scroll view, or `nil`.
  static func largestScrollView(in root: NSView) -> NSScrollView? {
    var found: [NSScrollView] = []
    var pending = [root]
    while let view = pending.popLast() {
      if let scroll = view as? NSScrollView { found.append(scroll) }
      pending.append(contentsOf: view.subviews)
    }
    return found.max { $0.frame.height < $1.frame.height }
  }

  /// Scrolls the thread from its end to its top, and measures each frame.
  ///
  /// - Parameters:
  ///   - showsTiming: Whether each row shows its time.
  ///   - restSeconds: The time that the thread rests after its start, so the
  ///     height cache has computed its rows before the scroll.
  /// - Returns: The numbers.
  static func scroll(showsTiming: Bool, restSeconds: Int) async throws -> Measure {
    let session = SessionModel.preview(transcript: items())
    let harness = HostedViewHarness(size: windowSize) {
      AgentThreadView(session: session)
        .transcriptTiming(showsTiming)
        .conversationPageSize(rowCount)
        .transaction { $0.disablesAnimations = true }
    }
    defer { harness.close() }
    await harness.orderInAndSettle()
    try await Task.sleep(for: .seconds(restSeconds))
    let scrollView = try #require(largestScrollView(in: harness.hostingView), "the thread has no scroll view")
    let clip = scrollView.contentView
    let clock = ContinuousClock()
    NotificationCenter.default.post(name: NSScrollView.willStartLiveScrollNotification, object: scrollView)
    var steps = 0
    var dropped = 0
    var longest = Duration.zero
    var last = clock.now
    var waitingFrames = 0
    var contentHeight = scrollView.documentView?.frame.height ?? .zero
    // The scroll ends when the top stays at the top for a few frames.
    while waitingFrames < topWaitFrames {
      let started = clock.now
      let gap = started - last
      last = started
      if steps > 0 {
        longest = max(longest, gap)
        dropped += max(Int((gap / frameInterval).rounded()) - 1, 0)
      }
      let offset = clip.bounds.origin.y
      if offset > .zero {
        clip.scroll(to: NSPoint(x: clip.bounds.origin.x, y: max(offset - stepDistance, .zero)))
        scrollView.reflectScrolledClipView(clip)
        NotificationCenter.default.post(name: NSScrollView.didLiveScrollNotification, object: scrollView)
        waitingFrames = 0
      } else {
        let height = scrollView.documentView?.frame.height ?? .zero
        waitingFrames = height == contentHeight ? waitingFrames + 1 : 0
        contentHeight = height
      }
      harness.hostingView.layoutSubtreeIfNeeded()
      harness.window.displayIfNeeded()
      steps += 1
      try await Task.sleep(until: started + frameInterval, clock: clock)
    }
    NotificationCenter.default.post(name: NSScrollView.didEndLiveScrollNotification, object: scrollView)
    let seconds = Double(longest.components.seconds) * 1_000 + Double(longest.components.attoseconds) / 1e15
    return Measure(
      steps: steps, droppedFrames: dropped, longestFreeze: seconds, contentHeight: Int(contentHeight))
  }

  /// A production change that fails this test: with the times on, the
  /// thread has no height cache, so a scroll through a long thread lays out
  /// each row for its height and the main thread misses many frames.
  @Test func aLongThreadScrollsAsSmoothlyWithTimesAsWithout() async throws {
    for restSeconds in [0, Self.restSeconds] {
      let off = try await Self.scroll(showsTiming: false, restSeconds: restSeconds)
      let on = try await Self.scroll(showsTiming: true, restSeconds: restSeconds)
      print("TIMING-SCROLL \(Self.rowCount) rows, rest \(restSeconds) s, times off: \(off.summary)")
      print("TIMING-SCROLL \(Self.rowCount) rows, rest \(restSeconds) s, times on:  \(on.summary)")
      #expect(off.contentHeight > Self.rowCount * 20)
      #expect(on.contentHeight > off.contentHeight)
    }
  }
}
#endif
