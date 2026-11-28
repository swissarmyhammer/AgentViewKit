import AppKit
import SwiftUI
import Testing

@testable import AgentViewKit

/// A layout with no alignment guide of its own (``GuidelessLayout``) asks
/// its children for no guide.
///
/// The default guides of `Layout` place the children and ask them for their
/// guides. The scroll view of a thread and the bars of a thread ask for the
/// guides of their content on each layout pass, so that query would lay out
/// the rows again on each frame of a scroll.
@MainActor @Suite struct GuidelessLayoutTests {
  /// The proposed size of the layout.
  static let proposal = CGSize(width: 320, height: 240)

  /// The height of the probe in the layout, in points.
  static let probeHeight: CGFloat = 100

  /// A layout that takes its guides from ``GuidelessLayout``, and places
  /// each child at its top leading corner.
  ///
  /// The test keeps this layout apart from the layouts of the kit, which
  /// also conform to ``GuidelessLayout``: a layout of the kit can get a guide
  /// of its own, and the test of the protocol must then still read only the
  /// guides that the protocol gives.
  struct ProbeLayout: GuidelessLayout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
      proposal.replacingUnspecifiedDimensions(by: .zero)
    }

    func placeSubviews(
      in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
    ) {
      for subview in subviews {
        subview.place(
          at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
      }
    }
  }

  /// The number of alignment guide queries that the probe in `layout` gets
  /// when a stack asks the layout for its guides.
  ///
  /// - Parameter layout: The layout around the probe.
  /// - Returns: The number of the guide queries of the probe.
  static func guideQueries(of layout: (SizeQueryRecord) -> some View) -> Int {
    let record = SizeQueryRecord()
    _ = NSHostingController(rootView: AlignmentQueryStack { layout(record) }).sizeThatFits(in: proposal)
    return record.alignmentQueryCount
  }

  /// A production change that fails this test: the guides of
  /// ``GuidelessLayout`` are the default guides of `Layout`, which ask each
  /// child for its guides.
  @Test func aGuidelessLayoutAsksItsChildForNoGuide() {
    let queries = Self.guideQueries { record in
      ProbeLayout { SizeQueryProbe(record: record, height: Self.probeHeight) {} }
    }

    #expect(queries == 0)
  }

  /// A production change that fails this test: the virtual stack of a
  /// thread takes the default guides of `Layout`, so the scroll view of the
  /// thread measures each mounted row again on each layout pass.
  @Test func theVirtualStackAsksItsRowsForNoGuide() {
    let geometry = TranscriptRowGeometry(rowKeys: ["row"], heights: [Self.probeHeight], spacing: .zero)

    let queries = Self.guideQueries { record in
      TranscriptStackLayout(geometry: geometry) { SizeQueryProbe(record: record, height: Self.probeHeight) {} }
    }

    #expect(queries == 0)
  }

  /// A production change that fails this test: the columns of a static
  /// text take the default guides of `Layout`, so a guide query lays out
  /// the text of each column again.
  @Test func theStaticTextColumnsAskTheirColumnsForNoGuide() {
    let queries = Self.guideQueries { record in
      StaticTextColumns { SizeQueryProbe(record: record, height: Self.probeHeight) {} }
    }

    #expect(queries == 0)
  }
}
