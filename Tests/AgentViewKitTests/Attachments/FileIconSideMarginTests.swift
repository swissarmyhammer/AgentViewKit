import AppKit
import Testing
import UniformTypeIdentifiers

@testable import AgentViewKit

/// Tests for the empty sides of a file icon, which the chip of a file trims
/// so that the space at the left of its image equals the space at its right.
@MainActor struct FileIconSideMarginTests {
  /// The side of the icons of the tests, in points.
  static let side: CGFloat = 28

  /// An image of the test size that paints a black rectangle inset from its
  /// left and right edges.
  private static func image(left: CGFloat, right: CGFloat) -> NSImage {
    NSImage(size: CGSize(width: side, height: side), flipped: false) { bounds in
      NSColor.black.setFill()
      NSRect(x: left, y: 0, width: bounds.width - left - right, height: bounds.height).fill()
      return true
    }
  }

  /// A production change that fails this test: the margin is not the one of
  /// the paint of the image.
  @Test(arguments: [0, 1, 4.5] as [CGFloat])
  func theMarginIsTheEmptySpaceBesideThePaint(margin: CGFloat) {
    let image = Self.image(left: margin, right: margin)

    #expect(FileIcon.sideMargin(of: image, side: Self.side) == margin)
  }

  /// A production change that fails this test: an image with unequal sides
  /// loses a part of its paint.
  @Test func unequalSidesGiveTheSmallerMargin() {
    let image = Self.image(left: 6, right: 2)

    #expect(FileIcon.sideMargin(of: image, side: Self.side) == 2)
  }

  /// A production change that fails this test: an image with no paint gives
  /// a chip with no room for the icon.
  @Test func anEmptyImageHasNoMargin() {
    let image = Self.image(left: Self.side, right: 0)

    #expect(FileIcon.sideMargin(of: image, side: Self.side) == 0)
  }

  /// The icon of a document type stands in a square with empty sides.
  @Test func theIconOfAnArchiveHasEmptySides() {
    let image = FileThumbnails.placeholder(for: .type(.zip))

    #expect(FileIcon.sideMargin(of: image, side: Self.side) > 2)
  }
}
