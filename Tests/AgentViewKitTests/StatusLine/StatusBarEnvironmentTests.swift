#if DEBUG
  import AgentViewKitTestSupport
  import SwiftUI
  import Testing

  @testable import AgentViewKit

  /// The status bar of the composer and the status line of the header are
  /// two values of the environment, and each modifier sets only its own
  /// value (Testudo ^1c29x01, D228).
  ///
  /// Each test lays out a probe view in an `NSHostingView` with no window,
  /// so the test shows no window and takes no focus.
  @MainActor @Suite struct StatusBarEnvironmentTests {
    /// The two definitions that the probe read.
    @MainActor final class Record {
      /// The status line definition of the environment, or `nil` before
      /// the probe shows.
      var line: StatusLineDefinition?

      /// The status bar definition of the environment, or `nil` before the
      /// probe shows.
      var bar: StatusLineDefinition?
    }

    /// A view that keeps the two definitions of its environment.
    struct Probe: View {
      /// The side of the probe, so that the layout shows it.
      static let side: CGFloat = 10

      /// The record that gets the definitions.
      let record: Record

      @Environment(\.statusLineDefinition) private var line
      @Environment(\.statusBarDefinition) private var bar

      var body: some View {
        Color.clear
          .frame(width: Self.side, height: Self.side)
          .onChange(of: [line, bar], initial: true) {
            record.line = line
            record.bar = bar
          }
      }
    }

    /// Lays out a probe in a view, and gives what it read.
    ///
    /// - Parameter wrap: Puts the probe in its environment.
    /// - Returns: The record of the probe.
    static func read(_ wrap: (Probe) -> some View) -> Record {
      let record = Record()
      StyleViewHost.layOut(wrap(Probe(record: record)))
      return record
    }

    /// The `minimal` status line preset.
    static var minimalLine: StatusLineDefinition {
      get throws { try #require(StatusLines.named("minimal")) }
    }

    /// A status bar that is not the default bar: the default bar with the
    /// model before the context.
    static var otherBar: StatusLineDefinition {
      var bar = StatusBars.defaultDefinition
      bar.format = "$model $context"
      return bar
    }

    /// A production change that fails this test: the status bar is off
    /// until the host sets it, and not on by default.
    @Test func theDefaultBarIsTheDefaultBarPreset() {
      let record = Self.read { $0 }
      #expect(record.bar == StatusBars.defaultDefinition)
    }

    /// A production change that fails this test: `.statusBar(_:)` does not
    /// set the bar of the environment.
    @Test func statusBarSetsTheBar() {
      let bar = Self.otherBar
      let record = Self.read { $0.statusBar(bar) }
      #expect(record.bar == bar)
    }

    /// A production change that fails this test: `.statusBar(_:)` also
    /// changes the status line.
    @Test func statusBarDoesNotChangeTheStatusLine() {
      let bar = Self.otherBar
      let record = Self.read { $0.statusBar(bar) }
      #expect(record.line == StatusLines.defaultDefinition)
    }

    /// A production change that fails this test: `.statusLine(_:)` also
    /// changes the status bar.
    @Test func statusLineDoesNotChangeTheStatusBar() throws {
      let line = try Self.minimalLine
      let record = Self.read { $0.statusLine(line) }
      #expect(record.bar == StatusBars.defaultDefinition)
    }
  }
#endif
