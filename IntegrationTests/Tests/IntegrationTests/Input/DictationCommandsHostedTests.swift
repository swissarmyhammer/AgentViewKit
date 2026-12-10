import AgentViewKitTestSupport
import EditorTestSupport
import Foundation
import SwiftUI
import Testing

@testable import AgentViewKit

/// Hosted tests of the way out of a denied dictation and of the error of a
/// session that fails (card ^hntajd7), in the default composer with a
/// ``FakeSpeechTranscriber``.
@Suite(.serialized, .hostedSerially) @MainActor struct DictationCommandsHostedTests {
  /// The URLs that the button opened.
  final class OpenedURLs {
    /// The URLs, in order.
    var urls: [URL] = []
  }

  /// The error of a session that fails.
  struct RecognitionError: LocalizedError {
    /// The text of the error.
    var errorDescription: String? { "The recognizer stopped." }
  }

  /// Mounts a stock composer with `transcriber`, and an `openURL` action
  /// that records each URL.
  ///
  /// - Parameters:
  ///   - transcriber: The transcriber of the environment.
  ///   - opened: Records the URLs that the button opens.
  ///   - recorder: The recorder of the phases of the button.
  /// - Returns: The harness.
  static func mount(
    _ transcriber: FakeSpeechTranscriber, opened: OpenedURLs = OpenedURLs(),
    recorder: ReportRecorder<SpeechInputButton.Phase>
  ) -> HostedViewHarness<some View> {
    let harness = HostedViewHarness(size: PromptInputViewHostedTests.composerSize) {
      PromptInputHost(model: PromptInputHostedTestModel())
        .speechTranscriber(transcriber)
        .environment(\.speechInputPhaseReport, recorder.report)
        .environment(
          \.openURL,
          OpenURLAction { url in
            opened.urls.append(url)
            return .handled
          })
    }
    harness.render()
    return harness
  }

  /// A production change that fails this test: a denied permission gives
  /// the person no way to the privacy settings.
  @Test func aPressAfterADenialOpensThePrivacySettings() async throws {
    let transcriber = FakeSpeechTranscriber(isAuthorized: false)
    let opened = OpenedURLs()
    let recorder = ReportRecorder<SpeechInputButton.Phase>()
    let harness = Self.mount(transcriber, opened: opened, recorder: recorder)
    defer { harness.close() }
    try harness.perform(.press, on: SpeechInputButton.identifier)
    await harness.renderAfter { recorder.values.last == .denied }

    try harness.perform(.press, on: SpeechInputButton.identifier)

    #expect(opened.urls == [DictationCommands.speechRecognitionSettings])
  }

  /// A production change that fails this test: the error of a session goes
  /// only to the log, and the person sees nothing.
  @Test func aSessionThatFailsShowsItsError() async throws {
    let transcriber = FakeSpeechTranscriber()
    let recorder = ReportRecorder<SpeechInputButton.Phase>()
    let harness = Self.mount(transcriber, recorder: recorder)
    defer { harness.close() }
    try harness.perform(.press, on: SpeechInputButton.identifier)
    await ObservationWait.until(within: BoundedWait.defaultBound) { transcriber.isRunning }

    transcriber.fail(with: RecognitionError())
    await harness.renderAfter { recorder.values.last == .idle }

    #expect(harness.window.attachedSheet != nil)
  }
}
