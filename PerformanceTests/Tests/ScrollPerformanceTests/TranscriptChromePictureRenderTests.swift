#if !DEBUG
import FoundationModelsACP
import SwiftUI
import Testing

@testable import AgentViewKit

/// The time of one flat-row render: the picture of a chrome line that a
/// flat row draws the first time it shows the line
/// (``TranscriptChromePictures/image(of:size:environment:)``).
///
/// Each render takes a new ``TranscriptChromePictures``, so no kept picture
/// answers and the renderer draws every time. The test reads no pixel. Run
/// it in release, with testable imports:
/// `swift test -c release -Xswiftc -enable-testing --package-path PerformanceTests --filter TranscriptChromePictureRenderTests`.
@MainActor @Suite(.serialized) struct TranscriptChromePictureRenderTests {
  /// The size of the place of a line.
  static let size = CGSize(width: 600, height: 32)

  /// The renders of each line that the warm-up and the measure take.
  static let warmUpRenders = 20
  static let measuredRenders = 200

  /// The lines of the measure: the kinds of header that a thread shows.
  static var lines: [TranscriptChromeLine] {
    [
      .messageHeader(.user, .sent),
      .messageHeader(.assistant, nil),
      .toolCallHeader(
        TranscriptToolCallHeader(title: "Read Sources/Chrome.swift", kind: .read, status: .completed, disclosure: .collapsed)),
    ]
  }

  /// The median of a list of times, in milliseconds.
  static func median(_ times: [Double]) -> Double {
    let sorted = times.sorted()
    return sorted[sorted.count / 2]
  }

  /// The time that one flat-row render of a chrome line takes, in
  /// milliseconds, on the median of ``measuredRenders`` renders.
  @Test func oneFlatRowRenderTakesAMeasuredTime() throws {
    var environment = EnvironmentValues()
    environment.displayScale = 2
    let clock = ContinuousClock()
    var medians: [Double] = []
    for line in Self.lines {
      for _ in 0..<Self.warmUpRenders {
        _ = TranscriptChromePictures().image(of: line, size: Self.size, environment: environment)
      }
      var times: [Double] = []
      for _ in 0..<Self.measuredRenders {
        let pictures = TranscriptChromePictures()
        let started = clock.now
        let image = pictures.image(of: line, size: Self.size, environment: environment)
        let elapsed = clock.now - started
        #expect(image != nil, "\(line)")
        times.append(Double(elapsed.components.seconds) * 1_000 + Double(elapsed.components.attoseconds) / 1e15)
      }
      let median = Self.median(times)
      medians.append(median)
      print("FLAT-ROW-RENDER \(line): median \(String(format: "%.3f", median)) ms")
    }
    print("FLAT-ROW-RENDER overall median of lines \(String(format: "%.3f", Self.median(medians))) ms per row")
  }
}
#endif
