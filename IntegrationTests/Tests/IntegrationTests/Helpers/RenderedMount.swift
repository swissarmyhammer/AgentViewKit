import CoreFoundation
import EditorTestSupport
import Testing

/// A view mounted in a window, which a test renders after a change of its
/// model. A helper that sends a change and waits for it takes this protocol.
protocol RenderedMount {
  /// Makes SwiftUI update the view now, with no run loop turn and no clock.
  func render()
}

extension RenderedMount {
  /// Waits until `condition` holds, then until the main run loop has run the
  /// update that SwiftUI queued for the change, then renders.
  ///
  /// The wait has a bound, so a change that never comes fails the test and
  /// the run goes on. The bound is a guard against a defect, not a delay: a
  /// wait whose change comes ends at the change. Use this method, and not
  /// the `render(when:)` of EditorKit's `HostedViewHarness`, which waits with
  /// no bound.
  ///
  /// - Parameters:
  ///   - bound: The longest time that the wait suspends. The default is
  ///     `BoundedWait.defaultBound`.
  ///   - sourceLocation: The place of the wait in the test, for the issue
  ///     when the bound passes.
  ///   - condition: The condition on observable model values that are
  ///     certain to change.
  func renderAfter(
    within bound: Duration = BoundedWait.defaultBound,
    sourceLocation: SourceLocation = #_sourceLocation,
    _ condition: @MainActor () -> Bool
  ) async {
    await ObservationWait.until(within: bound, sourceLocation: sourceLocation, condition)
    await RunLoopBlockFence.afterPendingBlocks()
    render()
  }
}

extension RenderedMount {
  /// Renders the view at the end of each turn of the main run loop, and
  /// waits until `condition` holds.
  ///
  /// Use this wait for a fact of the layout that no observable value
  /// reports, such as the frame of a view, the scroll views that scroll, or
  /// the value that a row speaks. Such a fact comes from work that the main
  /// run loop runs: the updates that SwiftUI queues, a layout that queues one
  /// more update, or a main-actor job that ends work off the main actor. The
  /// number of these turns is not known, so a fixed number of passes is not
  /// sufficient.
  ///
  /// The event of the wait is the end of a turn: the main run loop ran all
  /// the work that it holds and goes to sleep (`beforeWaiting`). At each
  /// such event, the wait renders the view and reads `condition` one time.
  /// The wait does not read a clock and does not poll: a run loop with no
  /// work sleeps, and the wait reads nothing until new work comes.
  ///
  /// The wait has a bound. When `condition` does not hold before the bound,
  /// the wait ends and gives `false`, so a production defect fails the test
  /// and the run goes on. The bound is a guard against a defect, not a
  /// delay: a wait whose condition holds ends at that turn.
  ///
  /// - Parameters:
  ///   - bound: The longest time that the wait suspends. The default is
  ///     `BoundedWait.defaultBound`.
  ///   - condition: The fact of the rendered view.
  /// - Returns: Whether `condition` holds at the end of the wait.
  @MainActor func renderUntil(
    within bound: Duration = BoundedWait.defaultBound,
    _ condition: @escaping @MainActor () -> Bool
  ) async -> Bool {
    render()
    guard !condition() else { return true }
    let mainLoop = CFRunLoopGetMain()
    var observer: CFRunLoopObserver?
    defer {
      if let observer { CFRunLoopObserverInvalidate(observer) }
    }
    _ = await BoundedWait.untilOutcome(within: bound) { gate in
      let turnEnd = CFRunLoopObserverCreateWithHandler(
        kCFAllocatorDefault, CFRunLoopActivity.beforeWaiting.rawValue, true, 0
      ) { _, _ in
        MainActor.assumeIsolated {
          render()
          if condition() { gate.open() }
        }
      }
      observer = turnEnd
      CFRunLoopAddObserver(mainLoop, turnEnd, .commonModes)
      CFRunLoopWakeUp(mainLoop)
    }
    return condition()
  }
}

extension HostedViewHarness: RenderedMount {}
