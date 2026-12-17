import AgentViewKitStyle
import SwiftUI

/// The preference that tells the bottom bar of a thread that the editor of
/// its composer shows a menu (``PromptEditorMenu``), such as the completion
/// list of a slash (card 01M90K55D5D8H81WG286H8TXF4).
struct PromptEditorMenuShownKey: PreferenceKey {
  static var defaultValue: Bool { false }

  /// The menu shows when one editor shows it.
  ///
  /// - Parameters:
  ///   - value: Whether a menu shows so far.
  ///   - nextValue: Whether the next view shows a menu.
  static func reduce(value: inout Bool, nextValue: () -> Bool) {
    value = value || nextValue()
  }
}

extension EnvironmentValues {
  /// Whether the composer of the bottom bar shows its menu. The rows above
  /// the composer then hide (``PromptEditorMenuCovered``).
  @Entry var promptEditorMenuShows = false
}

/// Reads whether the composer in the content shows its menu, and gives it
/// to the content as ``SwiftUI/EnvironmentValues/promptEditorMenuShows``.
///
/// The bottom bar of a thread puts it around the stack of its controls.
struct PromptEditorMenuTracking: ViewModifier {
  /// Whether the composer shows its menu.
  @State private var menuShows = false

  func body(content: Content) -> some View {
    content
      .environment(\.promptEditorMenuShows, menuShows)
      .onPreferenceChange(PromptEditorMenuShownKey.self) { menuShows = $0 }
  }
}

/// Hides a row of the bottom bar while the composer shows its menu: the
/// menu sits right above the field, and no row shows between them or at the
/// sides of the menu (the user: "somewhat 'far' away from the composer").
///
/// The row keeps its place in the layout, so the height of the bar and the
/// bottom inset of the list do not change. The hidden row takes no click and
/// no VoiceOver focus.
struct PromptEditorMenuCovered: ViewModifier {
  @Environment(\.promptEditorMenuShows) private var menuShows

  func body(content: Content) -> some View {
    content.modifier(PromptEditorMenuHiding(hides: menuShows))
  }

  /// A view that shows its content only while the composer shows no menu,
  /// for a view that takes no place in the layout, such as the pill of the
  /// bottom bar.
  struct Removed<Content: View>: View {
    /// The content.
    @ViewBuilder let content: Content

    @Environment(\.promptEditorMenuShows) private var menuShows

    var body: some View {
      if !menuShows {
        content
      }
    }
  }
}

/// Puts a bar of the bottom bar on the floating glass, as
/// ``StatusBarPlacement/floating`` does, and hides it while the composer
/// shows its menu (``PromptEditorMenuCovered``).
///
/// A glass in a glass container draws also at an opacity of zero, so the
/// hidden bar takes the content placement, which has no glass.
struct PromptEditorMenuCoveredBar: ViewModifier {
  @Environment(\.promptEditorMenuShows) private var menuShows

  func body(content: Content) -> some View {
    content
      .statusBarPlacement(menuShows ? .content : .floating)
      .modifier(PromptEditorMenuHiding(hides: menuShows))
  }
}

/// Hides a view, and keeps its place in the layout: no picture, no click
/// and no VoiceOver focus (``PromptEditorMenuCovered``).
struct PromptEditorMenuHiding: ViewModifier {
  /// Whether the view hides.
  let hides: Bool

  /// The opacity of the view.
  var opacity: Double { hides ? 0 : 1 }

  /// Whether the view takes a click.
  var takesHits: Bool { !hides }

  /// Whether the view is hidden from VoiceOver.
  var isHiddenFromAccessibility: Bool { hides }

  func body(content: Content) -> some View {
    content
      .opacity(opacity)
      .allowsHitTesting(takesHits)
      .accessibilityHidden(isHiddenFromAccessibility)
  }
}
