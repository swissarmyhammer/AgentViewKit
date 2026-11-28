import EditorCommandsUI
import EditorStyle
import SwiftUI

extension View {
  /// Gives this item the look of its selection and its focus, in the surface
  /// shape of its corners (EditorKit style.md, "Selection and focus").
  ///
  /// This is the one way that a view kit gives an item that it draws itself
  /// (a card, a chip, a row, a tile) its selection and its focus. Put it
  /// inside the `.commandScope` of the item:
  ///
  /// ```swift
  /// CardContent(card)
  ///   .selectableSurface(isSelected, corners: .step(.large))
  ///   .commandScope(segment: FocusSegment(kind: "card", id: card.id))
  /// ```
  ///
  /// The item shows a fill in its own shape, never an outline: the soft
  /// accent while it is selected, a stronger accent while its scope holds the
  /// focus, and the inactive grey while the window is not key. The scope then
  /// draws no focus ring. A base fill of the item, such as the fill of a
  /// chip, stands inside this modifier and draws nothing while
  /// `\.isItemStateFillShown` is `true`, so no two fills stack. Outside each
  /// scope, for example in a gallery sample, the item shows its selection
  /// only.
  ///
  /// A part that has no scope of its own inside another item, such as a tab
  /// chip, uses EditorKit's `.selectionSurface(_:corners:)`: this modifier
  /// would show the focus of the scope around it.
  ///
  /// - Parameters:
  ///   - isSelected: Whether the item is selected.
  ///   - corners: The corners of the surface of the item
  ///     (`EditorStyle.SelectionCorners`), for example `.step(.large)` for a
  ///     card.
  /// - Returns: The item with the fill of its state and its hit shape.
  public func selectableSurface(_ isSelected: Bool, corners: EditorStyle.SelectionCorners) -> some View {
    modifier(SelectableSurface(isSelected: isSelected, corners: corners))
  }

  /// Gives a focusable item the look of its selection and of the focus that
  /// its host gives, in the surface shape of its corners (EditorKit
  /// style.md, "Selection and focus").
  ///
  /// Use it on an item that takes the keyboard focus itself, for example a
  /// card with `.focusable()` and `.focusEffectDisabled()`. A jump or a move
  /// then gives the focus to the item and not to the beacon of its scope, so
  /// ``selectableSurface(_:corners:)`` would show no focus. Give the focus of
  /// the item from `@FocusState`:
  ///
  /// ```swift
  /// CardContent(card)
  ///   .focusable()
  ///   .focusEffectDisabled()
  ///   .focused($isFocused)
  ///   .selectableSurface(false, isFocused: isFocused, corners: .step(.large))
  /// ```
  ///
  /// The item shows the stronger accent fill while `isFocused` is `true` or
  /// while its scope holds the focus. It shows no focus ring. Each other part
  /// of the look is the look of ``selectableSurface(_:corners:)``.
  ///
  /// - Parameters:
  ///   - isSelected: Whether the item is selected.
  ///   - isFocused: Whether the item holds the keyboard focus, as its host
  ///     knows it.
  ///   - corners: The corners of the surface of the item
  ///     (`EditorStyle.SelectionCorners`).
  /// - Returns: The item with the fill of its state and its hit shape.
  public func selectableSurface(
    _ isSelected: Bool, isFocused: Bool, corners: EditorStyle.SelectionCorners
  ) -> some View {
    modifier(SelectableSurface(isSelected: isSelected, isFocused: isFocused, corners: corners))
  }

  /// Gives this item with no surface of its own the focus ring of its scope,
  /// with the corners of a step of the radius scale (EditorKit style.md,
  /// "Selection and focus").
  ///
  /// Use it for an item that has no fill, such as a message or a list, or for
  /// a control whose ring follows a surface of the kit, such as the field of
  /// the composer. Put it around the `.commandScope` of the item:
  ///
  /// ```swift
  /// MessageContent(message)
  ///   .commandScope(segment: FocusSegment(kind: "message", id: message.id))
  ///   .surfaceFocusRing(.large)
  /// ```
  ///
  /// While the beacon of the scope holds the focus, the scope draws the one
  /// focus ring of EditorKit (`EditorFocusIndicatorKind.ring`, through
  /// `.scopeFocusRing(radius:)`) in these corners. This is the one place
  /// where a view kit asks for a focus ring, so the ring of each item
  /// changes here.
  ///
  /// - Parameter radius: The step of the radius scale of `\.editorStyle` that
  ///   gives the corners of the ring, for example `.large` for a card.
  /// - Returns: The scope, with the corners of its focus ring.
  public func surfaceFocusRing(_ radius: EditorStyle.Radius) -> some View {
    scopeFocusRing(radius: radius)
  }

  /// Turns off the system focus effect of this control and of each control
  /// in it (Docs/decisions/focus-audit.md).
  ///
  /// The kit shows one focus look: the focus background of EditorKit on a
  /// selectable surface, or the focus ring of EditorKit on a scope. An
  /// EditorKit button, toolbar button or menu button turns off its own
  /// system focus effect, so it takes no such modifier. Each other control
  /// of the kit, such as a `PathChip` with an action, takes this modifier,
  /// so it shows no system focus ring. Put the modifier on the control,
  /// inside each `.commandScope` that draws a ring, because a scope under
  /// `.focusEffectDisabled()` draws no ring:
  ///
  /// ```swift
  /// PathChip(file.path) { open(file) }
  ///   .withoutSystemFocusEffect()
  /// ```
  ///
  /// This is the one place where a view kit turns off the system focus
  /// effect of a control, so the focus look of each control changes here.
  ///
  /// - Returns: The control, with no system focus effect.
  public func withoutSystemFocusEffect() -> some View {
    focusEffectDisabled()
  }
}

/// The look of the selection and the focus of an item that a view kit draws
/// itself: EditorKit's `.selectableItem(isSelected:isFocused:corners:)` in
/// the corners of the item (EditorKit style.md, "Selection and focus").
///
/// The modifier gives the item the fill of its state, its hit and focus
/// shape in the same corners, and tells the enclosing `.commandScope` to draw
/// no focus ring. Thus the fill, the shape and the focus look always agree,
/// and no view of a kit pairs them itself.
///
/// The focus fill is the one focus background of EditorKit
/// (`EditorFocusIndicatorKind.background`), and the selection fill is the
/// selection fill of EditorKit. The modifier does not call
/// `.editorFocusIndicator(.background, ...)` directly: that modifier does not
/// tell the scope that an item surface shows the focus, so the scope would
/// draw its ring over the fill (Docs/decisions/focus-audit.md).
///
/// The corners are a value (`EditorStyle.SelectionCorners`). When the corners
/// of an item change, only that value changes, so the item keeps its
/// identity and its state.
public struct SelectableSurface: ViewModifier {
  /// Whether the item is selected.
  let isSelected: Bool

  /// Whether the item holds the keyboard focus, as its host knows it.
  let isFocused: Bool

  /// The corners of the surface.
  let corners: EditorStyle.SelectionCorners

  /// Whether the beacon of the enclosing `.commandScope` holds the focus.
  @Environment(\.commandScopeHoldsFocus) private var scopeHoldsFocus

  /// Makes the look of the selection and the focus of an item.
  ///
  /// - Parameters:
  ///   - isSelected: Whether the item is selected.
  ///   - isFocused: Whether the item holds the keyboard focus itself, as its
  ///     host knows it. The item shows the focused fill while this is `true`
  ///     or while its scope holds the focus.
  ///   - corners: The corners of the surface.
  public init(isSelected: Bool, isFocused: Bool = false, corners: EditorStyle.SelectionCorners) {
    self.isSelected = isSelected
    self.isFocused = isFocused
    self.corners = corners
  }

  /// The kind of the EditorKit focus indicator that the surface shows while
  /// it has the focus: the one focus background, which EditorKit's
  /// `.selectableItem` draws (EditorKit `EditorFocusLook.ofSelectableItem`).
  static let focusIndicatorKind = EditorFocusIndicatorKind.background

  /// Gives `content` the fill of its state and its hit and focus shape, and
  /// tells the views above which EditorKit focus indicator shows
  /// (``SurfaceFocusIndicatorKey``).
  ///
  /// - Parameter content: The item.
  /// - Returns: The item with the look of its selection and its focus.
  public func body(content: Content) -> some View {
    content
      .modifier(SurfaceFocusIndicatorReport(showsFocus: isFocused || scopeHoldsFocus))
      .selectableItem(isSelected: isSelected, isFocused: isFocused, corners: corners)
  }
}

/// Tells the views above a ``SelectableSurface`` which EditorKit focus
/// indicator the surface shows (``SurfaceFocusIndicatorKey``).
///
/// The report stands inside EditorKit's `.selectableItem`, as the content of
/// the item. It reads `\.isItemStateFillShown`, which EditorKit sets for the
/// content while it draws the state fill of the item. So the report gives the
/// focus background only while the item has the focus and EditorKit draws its
/// fill.
private struct SurfaceFocusIndicatorReport: ViewModifier {
  /// Whether the item has the focus: from its host, or from the beacon of its
  /// scope.
  let showsFocus: Bool

  /// Whether EditorKit draws the state fill of the item around this view.
  @Environment(\.isItemStateFillShown) private var isStateFillShown

  func body(content: Content) -> some View {
    content.preference(
      key: SurfaceFocusIndicatorKey.self,
      value: showsFocus && isStateFillShown ? SelectableSurface.focusIndicatorKind : nil)
  }
}

/// The kind of the EditorKit focus indicator that a selectable surface in
/// the content shows now, or `nil` when no surface shows the focus.
///
/// Each ``SelectableSurface`` gives the kind of its own focus look, so a view
/// above the surfaces can read the one focus look of the kit
/// (Docs/decisions/focus-audit.md).
struct SurfaceFocusIndicatorKey: PreferenceKey {
  /// No surface shows the focus.
  static var defaultValue: EditorFocusIndicatorKind? { nil }

  /// The first surface that shows the focus gives the kind.
  static func reduce(value: inout EditorFocusIndicatorKind?, nextValue: () -> EditorFocusIndicatorKind?) {
    value = value ?? nextValue()
  }
}

#Preview("A selected and an unselected surface") {
  HStack {
    ForEach([true, false], id: \.self) { isSelected in
      Text(StylePreviewFixtures.fileName)
        .padding(EditorStyle.default.spacing.s)
        .selectableSurface(isSelected, corners: .step(.large))
    }
  }
  .padding()
}
