#if DEBUG
  @testable import AgentViewKit
  import EditorTestSupport
  import SwiftUI
  import Testing

  /// The rule of the path chip at each place of the kit that shows a path
  /// (``PathPlace``), at a narrow and a wide width (^v7fsmy7).
  ///
  /// The rule: a path is the one chip, never free text. With no room for the
  /// name the chip is the symbol alone, in a square; with room it shows the
  /// name. At each width the whole path is the accessibility value of the
  /// chip, and the chip stays one line high, so a narrow place
  /// never wraps a path to a second line. A place that shows a path joins
  /// ``PathPlace/all``, so the rule holds for new views.
  @Suite(.serialized, .hostedSerially) @MainActor struct PathPlacesHostedTests {
    /// The height of each harness, in points.
    static let height: CGFloat = 480

    /// The factor of the wide height under which a chip is one line: the symbol
    /// alone has a square a little taller than the chip with its name.
    static let lineLimit: CGFloat = 1.5

    /// The largest difference between two frames that layout rounding makes,
    /// in points.
    static let tolerance: CGFloat = 1

    /// The measures of one path at one width.
    struct Measure {
      /// The element of the chip.
      let element: AccessibilityElementSnapshot

      /// The frame of the chip.
      let frame: CGRect

      /// Each element that is not the chip and holds the whole path as text.
      let freeText: [AccessibilityElementSnapshot]
    }

    /// Shows the path of `subject` in `place` at `width`.
    ///
    /// - Returns: The measures, or `nil` when the place has no element with
    ///   the identifier of the subject.
    static func measure(_ place: PathPlace, _ subject: PathPlace.Subject, width: CGFloat) -> Measure? {
      let harness = HostedViewHarness(size: CGSize(width: width, height: height)) {
        place.view(subject).transaction { $0.disablesAnimations = true }
      }
      defer { harness.close() }
      harness.render()
      // The identifier of a place sits on the command scope of the chip, so the
      // chip itself is the element that has the whole path as its value.
      let holders = harness.accessibilityElements().filter { other in
        [other.label, other.value].contains { $0?.contains(subject.path) == true }
      }
      let chips = holders.filter { $0.value == subject.path }
      guard let element = chips.first, let frame = harness.frame(identifier: subject.identifier) else { return nil }
      return Measure(element: element, frame: frame, freeText: holders.filter {
        $0.value != subject.path && $0.label?.hasPrefix("agentAttachment") != true
          && !place.spokenIdentifiers.contains($0.identifier ?? "")
      })
    }

    /// With room, each place shows the chip whole, as the chip on its own does:
    /// a place that shares its line, such as the header of a terminal, must not
    /// give the chip so little that it drops its folder (^v7fsmy7).
    @Test func eachPlaceShowsTheWholeChipWithRoomForIt() {
      let reference = PathPlace.all[0]
      // The composer token draws at the size of the row of its editor, a little
      // smaller than the chip.
      let smallestShare: CGFloat = 0.8
      for place in PathPlace.all {
        for isFolder in place.kinds {
          let path = isFolder ? PathPlace.longFolder : PathPlace.longFile
          guard let own = Self.measure(place, place.subject(path, isFolder), width: PathPlace.wideWidth),
            let whole = Self.measure(reference, reference.subject(path, isFolder), width: PathPlace.wideWidth)
          else { continue }
          #expect(
            own.frame.width >= whole.frame.width * smallestShare,
            "\(place.name) \(isFolder ? "folder" : "file"): the chip drops its folder with room: \(own.frame.width) of \(whole.frame.width)")
        }
      }
    }

    @Test func eachPlaceShowsItsPathsAsTheOneChipAtANarrowAndAWideWidth() {
      for place in PathPlace.all {
        for isFolder in place.kinds {
          let subject = place.subject(isFolder ? PathPlace.longFolder : PathPlace.longFile, isFolder)
          let label = "\(place.name) \(isFolder ? "folder" : "file")"
          guard let wide = Self.measure(place, subject, width: PathPlace.wideWidth),
            let narrow = Self.measure(place, subject, width: PathPlace.narrowWidth)
          else {
            Issue.record("\(label): no element \(subject.identifier)")
            continue
          }
          for (width, measure) in [("wide", wide), ("narrow", narrow)] {
            #expect(measure.element.value == subject.path, "\(label) \(width): the value is the whole path")
            #expect(measure.element.label?.hasPrefix(subject.name) == true, "\(label) \(width): the label starts with the name (a diff adds its counts)")
            #expect(measure.freeText.isEmpty, "\(label) \(width): a path is free text beside the chip")
          }
          #expect(
            narrow.frame.height < wide.frame.height * Self.lineLimit,
            "\(label): the narrow chip is one line, not a wrapped path: \(narrow.frame) \(wide.frame)")
          #expect(narrow.frame.width <= narrow.frame.height + Self.tolerance, "\(label): the narrow chip is the symbol alone")
          #expect(wide.frame.width > wide.frame.height, "\(label): the wide chip shows the name")
        }
      }
    }
  }
#endif
