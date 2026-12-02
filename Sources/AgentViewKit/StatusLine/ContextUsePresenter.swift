import Foundation
import Observation

/// The identity of one context gauge item of the status bar, the anchor of
/// the context use popover.
struct ContextGaugeAnchor: Hashable, Sendable {
  /// The unique value of the anchor.
  private let id = UUID()
}

/// Whether the context use popover shows, and the gauge items that can show
/// it (Testudo D228).
///
/// The thread scope (``AgentCommandTarget/contextUse``) owns one presenter.
/// ``AgentCommandVerb/showContextUse`` toggles ``isPresented``. Each context
/// item of the status bar of the scope adds its anchor while it shows, and
/// the first anchor shows the popover. The popover binds ``isPresented``, so
/// Esc or a click outside the popover sets it to `false`.
@MainActor @Observable final class ContextUsePresenter {
  /// Whether the popover shows.
  private(set) var isPresented = false

  /// The anchors of the gauge items that show, in the order that they came.
  private(set) var anchors: [ContextGaugeAnchor] = []

  /// Whether a gauge item shows, so the popover has an anchor.
  var hasAnchor: Bool {
    !anchors.isEmpty
  }

  /// Opens the popover when it is closed, and closes it when it is open.
  func toggle() {
    isPresented.toggle()
  }

  /// Tells if the popover shows at a gauge item.
  ///
  /// - Parameter anchor: The anchor of the gauge item.
  /// - Returns: `true` while the popover shows and `anchor` is the first
  ///   anchor. Thus two gauge items of one session never both show it.
  func isPresented(at anchor: ContextGaugeAnchor) -> Bool {
    isPresented && anchors.first == anchor
  }

  /// Takes a change of the popover: Esc or a click outside closes it.
  ///
  /// - Parameter isShown: Whether the popover shows now.
  func popoverDidChange(_ isShown: Bool) {
    guard !isShown else { return }
    isPresented = false
  }

  /// Adds the anchor of a gauge item that shows.
  ///
  /// - Parameter anchor: The anchor of the gauge item.
  func addAnchor(_ anchor: ContextGaugeAnchor) {
    guard !anchors.contains(anchor) else { return }
    anchors.append(anchor)
  }

  /// Removes the anchor of a gauge item that goes. When the last anchor
  /// goes, the popover closes, so it does not open again when a gauge item
  /// comes back.
  ///
  /// - Parameter anchor: The anchor of the gauge item.
  func removeAnchor(_ anchor: ContextGaugeAnchor) {
    anchors.removeAll { $0 == anchor }
    if anchors.isEmpty {
      isPresented = false
    }
  }
}
