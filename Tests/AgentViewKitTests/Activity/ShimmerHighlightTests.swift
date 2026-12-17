import QuartzCore
import SwiftUI
import Testing

@testable import AgentViewKit

/// The moving highlight of the shimmer is a Core Animation animation of a
/// mask layer, so the render server moves it.
@MainActor @Suite struct ShimmerHighlightTests {
  @Test func theMaskLayerCarriesOneRepeatingAnimationOfTheGradientStops() throws {
    let layer = ShimmerHighlight.makeMaskLayer(layoutDirection: .leftToRight)

    let animation = try #require(layer.animation(forKey: ShimmerHighlight.animationKey) as? CAKeyframeAnimation)
    #expect(animation.keyPath == "locations")
    #expect(animation.repeatCount == .infinity)
    #expect(animation.duration == ShimmerView.period)
    #expect(animation.isRemovedOnCompletion == false)
    #expect(animation.values?.count == ShimmerHighlight.keyframeCount + 1)
  }

  @Test func theAnimationMovesTheCenterFromBeforeTheLabelToAfterIt() throws {
    let animation = ShimmerHighlight.sweepAnimation()
    let values = try #require(animation.values as? [[NSNumber]])

    #expect(values.first == ShimmerHighlight.locations(center: -ShimmerView.highlightHalfWidth))
    #expect(values.last == ShimmerHighlight.locations(center: 1 + ShimmerView.highlightHalfWidth))
    let centers = values.map { $0[2].doubleValue }
    #expect(centers == centers.sorted())
  }

  @Test func theStopsStayInOrderAndInsideTheLabel() {
    for step in 0...20 {
      let center = -0.2 + Double(step) / 20 * 1.4
      let stops = ShimmerHighlight.locations(center: center).map(\.doubleValue)
      #expect(stops == stops.sorted())
      #expect(stops.allSatisfy { 0...1 ~= $0 })
    }
  }

  @Test func theHighlightMovesAgainstTheDirectionOfRightToLeftText() {
    let leading = ShimmerHighlight.makeMaskLayer(layoutDirection: .leftToRight)
    let trailing = ShimmerHighlight.makeMaskLayer(layoutDirection: .rightToLeft)

    #expect(leading.startPoint.x == 0 && leading.endPoint.x == 1)
    #expect(trailing.startPoint.x == 1 && trailing.endPoint.x == 0)
  }
}

/// The fade of the live status glyph is a Core Animation animation.
@MainActor @Suite struct LiveGlyphPulseTests {
  @Test func theFadeRepeatsForeverOnTheOpacityOfTheLayer() {
    let animation = LiveGlyphPulse.fadeAnimation()

    #expect(animation.keyPath == "opacity")
    #expect(animation.repeatCount == .infinity)
    #expect(animation.autoreverses)
    #expect(animation.isRemovedOnCompletion == false)
    #expect(animation.duration * 2 == LiveGlyphPulse.period)
    #expect(animation.toValue as? Float == LiveGlyphPulse.lowestOpacity)
  }
}
