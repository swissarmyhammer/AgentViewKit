import AgentViewKit
import EditorTestSupport
import SwiftUI
import Testing

#if DEBUG
  /// A live row costs the main thread nothing per frame.
  ///
  /// The highlight of the shimmer is a Core Animation animation, so the render
  /// server moves it. The test reads no pixel: it counts the evaluations of
  /// the shimmer (``ShimmerView/evaluationKey``) in a window for one second
  /// after the first layout.
  @Suite(.serialized, .hostedSerially) @MainActor struct ShimmerQuietHostedTests {
    /// The time the window stays on screen, in seconds.
    static let watchSeconds = 1

    @Test func aLiveShimmerEvaluatesNothingAfterTheFirstLayout() async throws {
      let harness = HostedViewHarness {
        ShimmerView(text: "Thinking")
          .environment(\._accessibilityReduceMotion, false)
      }
      defer { harness.close() }
      harness.render()
      #expect(BodyEvaluationCounter.count(ShimmerView.evaluationKey) >= 1)
      BodyEvaluationCounter.reset(ShimmerView.evaluationKey)

      try await Task.sleep(for: .seconds(Self.watchSeconds))

      #expect(BodyEvaluationCounter.count(ShimmerView.evaluationKey) == 0)
    }
  }
#endif
