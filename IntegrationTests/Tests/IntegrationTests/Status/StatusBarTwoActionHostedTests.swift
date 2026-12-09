import AgentViewKitStyle
import AgentViewKitTestSupport
import EditorStyle
import EditorSwiftUI
import EditorTestSupport
import SwiftUI
import Testing

/// A ``StatusBar`` with a button of the host and a Dismiss button
/// (KanbanViewKit ^k97m1gh), read from the accessibility elements of a bar in
/// a window: the order of the two buttons, their labels and identifiers, the
/// closure of each, and the layout in a narrow bar.
///
/// The frames have the origin at the bottom, so the top of a frame is its
/// `maxY`. The x axis goes from the leading edge to the trailing edge.
@Suite(.serialized, .hostedSerially) @MainActor struct StatusBarTwoActionHostedTests {
  /// The largest difference, in points, between two lengths that a test counts
  /// as the same length: the snapping of a frame to the pixels of the screen.
  static let layoutTolerance: CGFloat = 1

  /// The size of the window of the tests.
  static let size = CGSize(width: 520, height: 420)

  /// The width of a bar with room for the whole caption of each button.
  static let wideWidth: CGFloat = 480

  /// The width of a bar that wraps its long title.
  static let narrowWidth: CGFloat = 320

  /// The identifier of the whole bar.
  static let barIdentifier = "bar"

  /// The identifier of the text of the bar.
  static let textIdentifier = "text"

  /// The identifier of the button of the host.
  static let actionIdentifier = "reload"

  /// The identifier of the Dismiss button.
  static let dismissIdentifier = "dismiss"

  /// A title that wraps in a bar of ``narrowWidth``.
  static let longTitle = "The agent stopped because the package registry refused the credentials of the build service"

  /// The record of the presses of the buttons of a bar.
  @MainActor final class Presses {
    /// The identifier of each pressed button, in the order of the presses.
    var identifiers: [String] = []
  }

  /// Shows a bar with a Reload button and a Dismiss button at the top of a
  /// window.
  ///
  /// - Parameters:
  ///   - title: The title of the bar.
  ///   - width: The width of the bar.
  ///   - presses: The record that each press of a button adds to.
  /// - Returns: The harness, after one render pass. The caller closes it.
  static func mount(
    title: String = "The agent stopped", width: CGFloat = wideWidth, presses: Presses = Presses()
  ) -> HostedViewHarness<some View> {
    let message = StatusBar.Message(
      title: title, explanation: "Reload the board.", symbolName: EditorSymbol.severity(.error).systemImage,
      identifier: textIdentifier, severity: .failure)
    let bar = StatusBar(
      message: message,
      action: StatusBarFixtures.reloadAction(identifier: actionIdentifier) {
        presses.identifiers.append(actionIdentifier)
      },
      dismiss: .makeDismiss(identifier: dismissIdentifier) { presses.identifiers.append(dismissIdentifier) },
      identifier: barIdentifier)
    let harness = HostedViewHarness(size: size) {
      VStack {
        bar.frame(width: width)
        Spacer()
      }
    }
    harness.render()
    return harness
  }

  @Test func voiceOverReadsTheTextThenTheButtonThenTheDismissButton() throws {
    let harness = Self.mount()
    defer { harness.close() }

    let order = harness.accessibilityElementsInNavigationOrder().compactMap(\.identifier)
    let text = try #require(order.firstIndex(of: Self.textIdentifier))
    let action = try #require(order.firstIndex(of: Self.actionIdentifier))
    let dismiss = try #require(order.firstIndex(of: Self.dismissIdentifier))

    #expect(text < action)
    #expect(action < dismiss)
  }

  @Test func eachButtonHasItsLabelAndItsIdentifier() throws {
    let harness = Self.mount()
    defer { harness.close() }

    let action = try #require(harness.element(identifier: Self.actionIdentifier))
    let dismiss = try #require(harness.element(identifier: Self.dismissIdentifier))

    #expect(action.label == "Reload")
    #expect(dismiss.label == "Dismiss")
  }

  @Test func eachButtonRunsItsOwnClosure() throws {
    let presses = Presses()
    let harness = Self.mount(presses: presses)
    defer { harness.close() }

    try harness.perform(.press, on: Self.actionIdentifier)
    #expect(presses.identifiers == [Self.actionIdentifier])
    try harness.perform(.press, on: Self.dismissIdentifier)
    #expect(presses.identifiers == [Self.actionIdentifier, Self.dismissIdentifier])
  }

  @Test func theDismissButtonStandsAfterTheButtonOnTheTitleLine() throws {
    let harness = Self.mount()
    defer { harness.close() }

    let title = try #require(harness.frame(identifier: Self.textIdentifier))
    let action = try #require(harness.frame(identifier: Self.actionIdentifier))
    let dismiss = try #require(harness.frame(identifier: Self.dismissIdentifier))

    #expect(action.maxX <= dismiss.minX + Self.layoutTolerance)
    #expect(abs(action.midY - title.midY) <= Self.layoutTolerance)
    #expect(abs(dismiss.midY - title.midY) <= Self.layoutTolerance)
  }

  @Test func aNarrowBarWrapsItsTitleAndKeepsTheTwoButtonsInTheBar() throws {
    let harness = Self.mount(title: Self.longTitle, width: Self.narrowWidth)
    defer { harness.close() }

    let bar = try #require(harness.frame(identifier: Self.barIdentifier))
    let title = try #require(harness.frame(identifier: Self.textIdentifier))
    let action = try #require(harness.frame(identifier: Self.actionIdentifier))
    let dismiss = try #require(harness.frame(identifier: Self.dismissIdentifier))

    #expect(title.height > action.height)
    #expect(title.maxX <= action.minX + Self.layoutTolerance)
    #expect(action.maxX <= dismiss.minX + Self.layoutTolerance)
    #expect(dismiss.maxX <= bar.maxX + Self.layoutTolerance)
    #expect(action.width > 0)
    #expect(dismiss.width > 0)
  }
}
