import Testing

/// The sections of the review gallery page (^h17q1rs): the order of the
/// sections, and the section of each image that the gallery records.
///
/// These tests show no window and capture nothing, so they hold no lock.
@Suite nonisolated struct ReviewGallerySectionTests {
  @Test func theSuitesSortedAsTextAreInTheOrderOfTheSections() {
    let suites = ReviewGallerySection.allCases.map(\.suite)

    #expect(suites.sorted() == suites)
  }

  /// A production change that fails this test: the images of a section go
  /// to the page in another order than the list of the section, such as by
  /// their plain names, with "floating-controls" before "thread".
  @Test(arguments: ReviewGallerySection.allCases)
  func theImagesSortedAsTextAreInTheOrderOfTheirSection(section: ReviewGallerySection) throws {
    let names = try section.imageNames.map(ReviewGallerySection.imageName(of:))

    #expect(names.sorted() == names)
  }

  /// A production change that fails this test: one name is in the lists of
  /// two sections, so the page shows the image in the first one only.
  @Test func eachImageNameIsInOneSectionOneTime() {
    let names = ReviewGallerySection.allCases.flatMap(\.imageNames)

    #expect(Set(names).count == names.count)
  }

  @Test func theCodeTheTerminalTheCommandOutputAndTheDiffAreInOneSection() {
    let sections = Set(["code-block", "terminal", "command-output", "diff"].map(ReviewGallerySection.section(of:)))

    #expect(sections.count == 1)
  }

  @Test func aNameThatNoSectionKnowsHasNoSection() {
    #expect(ReviewGallerySection.section(of: "no-such-image") == nil)
  }

  @Test func theSuiteOfANameIsTheSuiteOfItsSection() throws {
    #expect(try ReviewGallerySection.suite(of: "terminal") == ReviewGallerySection.codeAndOutput.suite)
  }

  @Test func theSuiteOfANameWithNoSectionThrowsAnErrorThatNamesTheImage() {
    #expect {
      try ReviewGallerySection.suite(of: "no-such-image")
    } throws: { error in
      String(describing: error).contains("no-such-image")
    }
  }
}
