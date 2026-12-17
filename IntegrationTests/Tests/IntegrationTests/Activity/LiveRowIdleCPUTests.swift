import AgentViewKit
import AppKit
import EditorSwiftUI
import EditorTestSupport
import SwiftUI
import Testing

@testable import AgentViewKit

/// The CPU time that the main thread spends while a window with one live row
/// stands idle.
///
/// The numbers compare the live cues with each other and with no cue, in the
/// same build. The test prints one line for each live cue. It fails when the
/// live glyph, the shimmer or both cost the main thread more than 300 ms in a
/// measure; the bare SwiftUI effects are printed for comparison only.
@MainActor @Suite(.serialized, .hostedSerially) struct LiveRowIdleCPUTests {
  /// The time of one measure, in seconds.
  static let measureSeconds = 3

  /// The CPU time of the calling thread, in seconds.
  static func threadCPUSeconds() -> Double {
    var info = thread_basic_info()
    var count = mach_msg_type_number_t(MemoryLayout<thread_basic_info>.size / MemoryLayout<integer_t>.size)
    let result = withUnsafeMutablePointer(to: &info) {
      $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
        thread_info(mach_thread_self(), thread_flavor_t(THREAD_BASIC_INFO), $0, &count)
      }
    }
    guard result == KERN_SUCCESS else { return -1 }
    func seconds(_ value: time_value_t) -> Double { Double(value.seconds) + Double(value.microseconds) / 1e6 }
    return seconds(info.user_time) + seconds(info.system_time)
  }

  /// Mounts `content`, lets it settle for a second, and returns the CPU time of the main thread over the
  /// next ``measureSeconds`` seconds.
  static func idleCPU<Content: View>(of content: Content) async throws -> Double {
    let harness = HostedViewHarness(content)
    defer { harness.close() }
    harness.render()
    try await Task.sleep(for: .seconds(1))
    let start = threadCPUSeconds()
    try await Task.sleep(for: .seconds(measureSeconds))
    return threadCPUSeconds() - start
  }

  @Test func anIdleWindowWithALiveRowCostsTheMainThreadLittle() async throws {
    let none = try await Self.idleCPU(of: Text("Read README.md").environment(\._accessibilityReduceMotion, false))
    let shimmer = try await Self.idleCPU(of: ShimmerView(text: "Thinking").environment(\._accessibilityReduceMotion, false))
    let symbol = try await Self.idleCPU(
      of: StatusGlyph(systemImage: "circle.dotted", tone: .neutral, isLive: true).environment(\._accessibilityReduceMotion, false))
    let both = try await Self.idleCPU(
      of: HStack {
        StatusGlyph(systemImage: "circle.dotted", tone: .neutral, isLive: true)
        ShimmerView(text: "Thinking")
      }.environment(\._accessibilityReduceMotion, false))
    let effect = try await Self.idleCPU(
      of: EditorSymbolImage(systemName: "circle.dotted", tone: .neutral).liveSymbolEffect(isActive: true)
        .environment(\._accessibilityReduceMotion, false))
    let variableColor = try await Self.idleCPU(
      of: Image(systemName: "circle.dotted").symbolEffect(.variableColor.iterative, isActive: true))
    let pulse = try await Self.idleCPU(
      of: Image(systemName: "circle.dotted").symbolEffect(.pulse, isActive: true))
    let breathe = try await Self.idleCPU(
      of: Image(systemName: "circle.dotted").symbolEffect(.breathe, isActive: true))
    let opacity = try await Self.idleCPU(of: PulsingSymbol())
    func ms(_ value: Double) -> String { String(format: "%.1f ms", value * 1000) }
    print(
      "LIVEROW main-thread CPU over \(Self.measureSeconds) s: no live cue \(ms(none)), shimmer \(ms(shimmer)), live glyph \(ms(symbol)), both \(ms(both)), EditorKit live effect \(ms(effect)), bare variableColor \(ms(variableColor)), bare pulse \(ms(pulse)), bare breathe \(ms(breathe)), repeating opacity \(ms(opacity))"
    )
    // A full core of the main thread is 3000 ms; a layer animation costs about 0.
    let limit = 0.3
    #expect(shimmer < limit)
    #expect(symbol < limit)
    #expect(both < limit)
    #expect(effect < limit)
  }
}

/// A symbol whose opacity a repeating SwiftUI animation moves.
private struct PulsingSymbol: View {
  @State private var dimmed = false

  var body: some View {
    Image(systemName: "circle.dotted")
      .opacity(dimmed ? 0.35 : 1)
      .onAppear {
        withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) { dimmed = true }
      }
  }
}
