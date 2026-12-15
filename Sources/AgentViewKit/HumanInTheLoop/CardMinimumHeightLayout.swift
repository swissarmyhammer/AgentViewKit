import SwiftUI

/// A layout of one card that keeps its minimum height at or below its ideal
/// height.
///
/// The minimum probe of a host, such as the window, proposes a zero size. At a
/// zero width, each button of a card that has an icon shows its icon alone, in
/// a square as high as the longer side of its symbol. A wide symbol, such as
/// the symbol of Reject with Comment…, makes that square higher than the
/// button with its caption, so a card can be higher at a zero width than at
/// the width of the window. A card that a host places alone has no
/// ``RequestDeck`` to give it a smaller minimum, so the card wraps itself in
/// this layout with ``SwiftUI/View/cardMinimumHeight()``.
///
/// A proposal with a zero height gets ``minimumHeight(of:width:)``. Any other
/// proposal goes to the card unchanged.
struct CardMinimumHeightLayout: Layout {
  /// The minimum height of a card for the minimum probe of a host.
  ///
  /// The height is the smaller of two heights:
  /// - The height of the card at a zero height. Thus the minimum is not the
  ///   height of its text wrapped at a zero width, which is taller than a
  ///   screen.
  /// - The ideal height of the card, at which no text wraps and each button
  ///   shows its caption.
  ///
  /// - Parameters:
  ///   - card: The card.
  ///   - width: The proposed width, or `nil`.
  /// - Returns: The minimum height of the card.
  static func minimumHeight(of card: LayoutSubview, width: CGFloat?) -> CGFloat {
    let squeezed = card.sizeThatFits(ProposedViewSize(width: width, height: .zero)).height
    return min(squeezed, card.sizeThatFits(.unspecified).height)
  }

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    guard let card = subviews.first else { return .zero }
    let size = card.sizeThatFits(proposal)
    guard proposal.height == .zero else { return size }
    return CGSize(width: size.width, height: Self.minimumHeight(of: card, width: proposal.width))
  }

  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    subviews.first?.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
  }
}

extension View {
  /// The view with a minimum height that is not more than its ideal height
  /// (``CardMinimumHeightLayout``).
  ///
  /// - Returns: The view in the layout.
  func cardMinimumHeight() -> some View {
    CardMinimumHeightLayout { self }
  }
}
