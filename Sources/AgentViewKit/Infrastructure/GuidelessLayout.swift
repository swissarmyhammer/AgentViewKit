import SwiftUI

/// A `Layout` with no alignment guide of its own: each guide query returns
/// `nil`, and the layout asks its children for no guide.
///
/// The default guides of `Layout` place the children and ask each of them
/// for its guides, so each guide query measures the children again. The
/// scroll view of a thread asks for the guides of its content on each
/// layout pass (for its `.alignment` scroll anchor), and the layout of
/// `.safeAreaBar` asks for the guides of its content on each layout. Thus a
/// layout in those places that takes the default guides lays out its
/// children again on each frame of a scroll. A layout that conforms to this
/// protocol takes this one implementation of the two guides.
///
/// The protocol is `nonisolated`, as `Layout` is: a conformance to it does
/// not isolate the conformance to `Layout` to the main actor.
nonisolated protocol GuidelessLayout: Layout {}

nonisolated extension GuidelessLayout {
  /// No horizontal guide of its own.
  ///
  /// - Parameters:
  ///   - guide: The guide.
  ///   - bounds: The bounds of the layout.
  ///   - proposal: The size that the parent proposes.
  ///   - subviews: The children, which the layout does not ask.
  ///   - cache: The cache of the layout.
  /// - Returns: `nil`.
  func explicitAlignment(
    of guide: HorizontalAlignment, in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews,
    cache: inout Cache
  ) -> CGFloat? {
    nil
  }

  /// No vertical guide of its own, for the reason of the horizontal guide.
  ///
  /// - Parameters:
  ///   - guide: The guide.
  ///   - bounds: The bounds of the layout.
  ///   - proposal: The size that the parent proposes.
  ///   - subviews: The children, which the layout does not ask.
  ///   - cache: The cache of the layout.
  /// - Returns: `nil`.
  func explicitAlignment(
    of guide: VerticalAlignment, in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews,
    cache: inout Cache
  ) -> CGFloat? {
    nil
  }
}
