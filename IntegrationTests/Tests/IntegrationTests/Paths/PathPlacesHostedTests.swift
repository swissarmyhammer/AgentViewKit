#if DEBUG
  import AppKit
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
  ///
  /// The narrow width of a place is the smallest width that the app gives it
  /// (``PathPlace/narrowColumnWidth``): 72 pt for a bare chip, the smallest
  /// chat column for a card, a row or a header, the smallest inspector column
  /// for an inspector row. Each place states whether its chip keeps its name
  /// there (``PathPlace/showsNameWhenNarrow``). A place that is not the chip
  /// yet has a ``PathPlace/deviation``, and the test checks that it is true.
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
    @Test func eachPlaceShowsTheWholeChipWithRoomForIt() async throws {
      defer { PathPlaceFixtures.closeAll() }
      let reference = PathPlace.all[0]
      // The composer token draws at the size of the row of its editor, a little
      // smaller than the chip.
      let smallestShare: CGFloat = 0.8
      for place in PathPlace.all where place.deviation == nil {
        for isFolder in place.kinds {
          let path = isFolder ? PathPlace.longFolder : PathPlace.longFile
          try await place.prepare?(path)
          guard let own = Self.measure(place, place.subject(path, isFolder), width: PathPlace.wideWidth),
            let whole = Self.measure(reference, reference.subject(path, isFolder), width: PathPlace.wideWidth)
          else { continue }
          #expect(
            own.frame.width >= whole.frame.width * smallestShare,
            "\(place.name) \(isFolder ? "folder" : "file"): the chip drops its folder with room: \(own.frame.width) of \(whole.frame.width)")
        }
      }
    }

    /// A folder shows in one form: its chip says the path with no trailing
    /// separator, though the host gives the folder with one (a trailing
    /// separator marks a folder).
    @Test func aFolderWithATrailingSeparatorShowsWithNone() async throws {
      for name in ["path-chip", "composer-file-token"] {
        let place = try #require(PathPlace.all.first { $0.name == name })
        let given = place.subject(PathPlace.longFolder + "/", true)
        let harness = HostedViewHarness(size: CGSize(width: PathPlace.wideWidth, height: Self.height)) {
          place.view(given)
        }
        defer { harness.close() }
        harness.render()
        let value = harness.accessibilityElements().first { $0.identifier == given.identifier }?.value
          ?? harness.accessibilityElements().compactMap(\.value).first { $0.contains("A Folder With A Space") }
        #expect(value == PathPlace.longFolder, "\(name): \(value ?? "no value")")
      }
    }

    /// One icon for a folder everywhere: the chip of the Working Directory row
    /// of an inspector draws the blue folder of Finder, as the chip of the status
    /// line does, not the outlined folder of EditorKit.
    @Test func theInspectorFolderChipHasTheFolderIconOfTheStatusLine() async throws {
      defer { PathPlaceFixtures.closeAll() }
      let inspector = try #require(PathPlace.all.first { $0.name == "session-inspector-working-directory" })
      let statusLine = try #require(PathPlace.all.first { $0.name == "status-line-directory" })
      let inspectorBlue = try await Self.bluePixels(of: inspector, folder: PathPlace.longFolder)
      let statusLineBlue = try await Self.bluePixels(of: statusLine, folder: PathPlace.longFolder)
      #expect(statusLineBlue > 0, "the status line has the blue folder")
      #expect(inspectorBlue > 0, "the inspector has the blue folder: \(inspectorBlue)")
      #expect(
        Double(inspectorBlue) > Double(statusLineBlue) * 0.5 && Double(inspectorBlue) < Double(statusLineBlue) * 2,
        "the same icon: \(inspectorBlue) of \(statusLineBlue)")
    }

    /// The number of blue pixels that `place` draws for `folder`: the folder icon
    /// of Finder is the one blue thing of a chip, the outlined folder has none.
    private static func bluePixels(of place: PathPlace, folder: String) async throws -> Int {
      try await place.prepare?(folder)
      let subject = place.subject(folder, true)
      let harness = HostedViewHarness(size: CGSize(width: PathPlace.wideWidth, height: height)) {
        place.view(subject).transaction { $0.disablesAnimations = true }
      }
      defer { harness.close() }
      harness.render()
      let view = harness.hostingView
      guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return 0 }
      view.cacheDisplay(in: view.bounds, to: bitmap)
      var count = 0
      for x in 0..<bitmap.pixelsWide {
        for y in 0..<bitmap.pixelsHigh {
          guard let color = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { continue }
          if color.blueComponent > color.redComponent + 0.3 && color.alphaComponent > 0.5 { count += 1 }
        }
      }
      return count
    }

    @Test func eachPlaceShowsItsPathsAsTheOneChipAtANarrowAndAWideWidth() async throws {
      defer { PathPlaceFixtures.closeAll() }
      for place in PathPlace.all where place.deviation == nil {
        for isFolder in place.kinds {
          let path = isFolder ? PathPlace.longFolder : PathPlace.longFile
          try await place.prepare?(path)
          let subject = place.subject(path, isFolder)
          let label = "\(place.name) \(isFolder ? "folder" : "file")"
          guard let wide = Self.measure(place, subject, width: PathPlace.wideWidth),
            let narrow = Self.measure(place, subject, width: place.narrowColumnWidth)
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
          #expect(
            narrow.frame.maxX <= place.narrowColumnWidth + Self.tolerance,
            "\(label): the narrow chip is cut at the edge of its column: \(narrow.frame) in \(place.narrowColumnWidth)")
          if place.showsNameWhenNarrow {
            #expect(narrow.frame.width > narrow.frame.height, "\(label): the narrow chip keeps its name: \(narrow.frame)")
          } else {
            #expect(narrow.frame.width <= narrow.frame.height + Self.tolerance, "\(label): the narrow chip is the symbol alone: \(narrow.frame)")
          }
          #expect(wide.frame.width > wide.frame.height, "\(label): the wide chip shows the name")
        }
      }
    }

    /// A card, a row or a header is never narrower than the smallest chat
    /// column of the app, and an inspector never narrower than the smallest
    /// inspector column: 72 pt is for a bare chip alone (^cs21kek).
    @Test func eachPlaceThatIsMoreThanAChipHasTheSmallestWidthTheAppGivesIt() {
      let bare: Set<String> = [
        "path-chip", "tool-call-location", "attachment-chip", "composer-file-token",
      ]
      for place in PathPlace.all {
        if bare.contains(place.name) {
          #expect(place.narrowColumnWidth == PathPlace.narrowWidth, "\(place.name)")
        } else {
          #expect(
            [PathPlace.chatColumnWidth, PathPlaceFixtures.inspectorColumnWidth].contains(place.narrowColumnWidth),
            "\(place.name) is not a bare chip, so its narrow width is a column of the app, not \(PathPlace.narrowWidth) pt")
        }
      }
    }

    /// A place that has a deviation is not the chip: the deviation is true. A
    /// fix that makes the place the chip fails this test, and the fix takes
    /// the deviation out of the table.
    @Test func eachDeviationOfTheTableIsTrue() async throws {
      defer { PathPlaceFixtures.closeAll() }
      for place in PathPlace.all where place.deviation != nil {
        for isFolder in place.kinds {
          let path = isFolder ? PathPlace.longFolder : PathPlace.longFile
          try await place.prepare?(path)
          let subject = place.subject(path, isFolder)
          guard let wide = Self.measure(place, subject, width: PathPlace.wideWidth) else {
            Issue.record("\(place.name): no element \(subject.identifier), so its deviation is not checked")
            continue
          }
          let isChip =
            wide.element.value == subject.path && wide.element.label?.hasPrefix(subject.name) == true
            && wide.freeText.isEmpty && wide.frame.width > wide.frame.height
          #expect(!isChip, "\(place.name) is the chip now: remove its deviation from the table")
        }
      }
    }
  }
#endif
