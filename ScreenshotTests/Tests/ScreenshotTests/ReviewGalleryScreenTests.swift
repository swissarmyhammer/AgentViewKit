#if DEBUG
  import EditorTestSupport
  import Foundation
  import Testing

  /// The review gallery of the package (^8q34yt8, ^wprq982), written with
  /// EditorKit's `ReviewGallery` helper (EditorKit `style.md`, "Review
  /// gallery").
  ///
  /// The test records each image of the snapshot suites, then each
  /// ``ReviewGalleryScreen`` in a real window on the screen in Light and in
  /// Dark, and writes the page `index.html` with both into ``gallery``. Each
  /// run of `swift test --package-path ScreenshotTests` writes the folder
  /// again. Open the page to review the screens.
  ///
  /// The test fails when a key screen cannot be built or captured, and when
  /// the page does not show a key screen or a recorded image. It reads no
  /// pixel of an image.
  @Suite(.serialized, .hostedSerially) @MainActor struct ReviewGalleryScreenTests {
    /// The name of the package, for the folder and the title of the page.
    static let package = "AgentViewKit"

    /// The review gallery of the package, at
    /// `~/Library/Caches/AgentViewKit/screenshot-check/`.
    static let gallery = ReviewGallery(package: package)

    /// Records every image of the snapshot suites.
    ///
    /// The suites run in any order beside the gallery page, so the page test
    /// calls this before it writes the page; the page then shows every image
    /// of the run, whichever suite ran first.
    ///
    /// - Throws: The error of a capture or of a write.
    static func recordSnapshots() async throws {
      // An earlier run leaves its images in the folder, and the page shows
      // each image of the folder. Remove them, so the page shows the images
      // of this run only.
      try gallery.removeGeneratedImages()
      let hosted = HostedSnapshotTests()
      try await hosted.theThread()
      try await hosted.theStatusSymbolsOfEachRowInOneColumn()
      try await hosted.theStatusSymbolsOfAUserMessageAThoughtAToolCallAndTheOutputs()
      for (name, size) in HostedSnapshotTests.externalThreads {
        try await hosted.theExternalThreadWithItsHeader(named: name, size: size)
      }
      try await hosted.theExternalThreadWithTheComposerOfTheHost()
      try await hosted.theThreadWithTheTimeOfEachRow()
      try await hosted.theSharedThreadWithItsHeader()
      try await hosted.theSharedThreadThatIsNotAvailable()
      try await hosted.theButtonsOfTheBottomBarBelowTheTranscript()
      try await hosted.theSignInCardWhileSigningIn()
      try await hosted.theIdleComposer()
      try await hosted.theComposerWhileTheAgentRuns()
      try await hosted.thePermissionRequestCard()
      try await hosted.theRequestDeckInTheBar()
      try await hosted.theSessionNotice()
      try await hosted.theStatusBanner()
      try await hosted.theStatusOfEachKind()
      try await hosted.theStatusLine()
      try await hosted.theContextGaugeOfTheStatusBar()
      try await hosted.theTitleLinesOfTheBars()
      try await hosted.theConfigAndToolControls()
      try await hosted.theChipRowsInANarrowColumn()
      try await hosted.theMixedRowsOfARowList()
      for (name, size) in HostedSnapshotTests.rowSections {
        try await hosted.theSectionHeadersOfARowList(named: name, size: size)
      }
      try await hosted.theSourceIconsOfTheRowsOfARowList()
      try await hosted.theFilesWithTheirQuickLookThumbnails()
      for width in SessionJumpListGalleryFixtures.Width.allCases {
        try await hosted.theSessionJumpList(at: width)
      }
      for column in PathGalleryFixtures.columns {
        try await hosted.thePathsOfEachPlace(in: column)
      }
      try await hosted.theNormalTheSelectedAndTheFocusedStateOfEachView()
      try await hosted.theButtonsInANarrowColumn()
      try await hosted.theButtonsInAWideColumn()
      try await hosted.theCodeBlock()
      try await hosted.theResponseWithACodeBlock()
      try await hosted.theTerminalOutput()
      try await hosted.theCommandOutput()
      try await hosted.theElicitationForm()
      try await hosted.theAttachmentInspector()
      try await hosted.theDiff()
      try await hosted.theDiffOfAnUnreadablePatch()
      let glass = GlassSnapshotTests()
      try await glass.theHeaderOfTheThread()
      try await glass.theComposer()
      try await glass.theComposerWhileTheAgentRuns()
      try await glass.theComposerWhileRecording()
      try await glass.theComposerOfAFailedTurn()
      try await glass.theRequestDeckInTheBar()
      try await glass.theFloatingControlsOfTheThread()
      for (name, reducesTransparency) in GlassSnapshotTests.floatingNotes {
        try await glass.theFloatingNotesOverTheTranscript(named: name, reducesTransparency: reducesTransparency)
      }
      for (name, reducesTransparency) in GlassSnapshotTests.floatingSignInCards {
        try await glass.theFloatingSignInCardOverTheTranscript(named: name, reducesTransparency: reducesTransparency)
      }
      try await glass.theSideCardWithItsAnswer()
      try await glass.theSideCardThatNeedsInput()
      try await glass.theCompletionListOfTheComposer()
      try await InspectorGallery.record(in: gallery)
    }

    @Test func thePageShowsEachKeyScreenAndEachRecordedSnapshot() async throws {
      try await Self.recordSnapshots()
      // The page shows the images of the folder: exactly the images of the
      // list, with no image of an earlier run and no image left out.
      let recorded = Set(try Self.gallery.generatedImages().map { "\($0.suite)/\($0.name)" })
      let listed = Set(
        try ReviewGallerySection.allCases.flatMap { section in
          try section.imageNames.map { "\(section.suite)/\(try ReviewGallerySection.imageName(of: $0))" }
        })
      #expect(recorded.subtracting(listed).sorted() == [], "images that the list does not have")
      #expect(listed.subtracting(recorded).sorted() == [], "images that the page does not show")
      let report = try await ReviewGalleryScreen.withReviewScreens(ReviewGalleryScreen.allCases[...]) { screens in
        try await Self.gallery.record(screens, snapshotRoots: [])
      }

      expectReviewGalleryComplete(report)
    }
  }
#endif
