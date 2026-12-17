import EditorStyle
import SwiftUI
import Testing

@testable import AgentViewKit

/// The surface of the completion menu of the composer is opaque (card
/// 01M90K55D5D8H81WG286H8TXF4).
///
/// The user: "allowing the status message to bleed through is odd". In the
/// glass container of the bottom bar of a thread, the glass of each control
/// draws under the content of all controls, so a menu on glass alone shows
/// the state banner and the transcript through its rows. The tests read the
/// colour that the fill of the surface (``PromptEditorMenuFill``) resolves in
/// each colour scheme, and the values that ``PromptEditorMenuHiding`` gives a
/// covered row. They draw no picture and open no window.
@MainActor @Suite(.serialized) struct PromptEditorMenuSurfaceTests {
  /// A production change that fails this test: the menu has no fill of its
  /// own, or a fill that is not opaque, so what is behind it, such as the
  /// state banner or the transcript, shows through its rows.
  @Test(arguments: [ColorScheme.light, .dark])
  func nothingBehindTheMenuShowsThroughItsSurface(scheme: ColorScheme) {
    var environment = EnvironmentValues()
    environment.colorScheme = scheme

    #expect(PromptEditorMenuFill.color(in: environment).opacity == 1)
  }

  /// A production change that fails this test: a row of the bottom bar,
  /// such as the state banner, shows between the open menu and the field,
  /// or at the sides of the menu (the user: "somewhat 'far' away from the
  /// composer").
  @Test func aRowAboveTheComposerHidesWhileTheMenuShows() {
    let hiding = PromptEditorMenuHiding(hides: true)

    #expect(hiding.opacity == 0)
    #expect(!hiding.takesHits)
    #expect(hiding.isHiddenFromAccessibility)
  }

  /// A production change that fails this test: a row of the bottom bar
  /// hides also when the composer shows no menu.
  @Test func aRowAboveTheComposerShowsWhileNoMenuShows() {
    let hiding = PromptEditorMenuHiding(hides: false)

    #expect(hiding.opacity == 1)
    #expect(hiding.takesHits)
    #expect(!hiding.isHiddenFromAccessibility)
  }
}
