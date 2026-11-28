@testable import AgentViewKit
import AgentViewKitStyle
import SwiftUI
import Testing

/// Tests for the corners of the focus ring of a bar control
/// (``AgentControlCorners``).
///
/// The scope of a control asks for the ring of this surface radius, or
/// asks for none, so the ring takes the shape that the control tells the
/// scope.
@Suite struct AgentControlCornersTests {
  /// A production change that fails this test: the scope of a button asks
  /// for corners of its own, which hide the shape of the bezel that the
  /// button tells the scope.
  @Test func theScopeOfAControlAsksForNoCorners() {
    #expect(AgentControlCorners.control.surfaceRadius == nil)
  }

  @Test func theRingOfASurfaceControlHasTheRadiusOfTheSurface() {
    let corners = AgentControlCorners.surface(.medium)

    #expect(corners.surfaceRadius == .medium)
  }
}
