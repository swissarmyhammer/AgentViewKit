import EditorCommandsUI
import EditorSwiftUI
import SwiftUI

/// One EditorKit text area of a thread row, with its static form (card
/// ^9ync5h3).
///
/// In the real form of the row, the slot shows the editor, and records its
/// height at each layout. In the static form of the row
/// (``SwiftUI/EnvironmentValues/transcriptSlotForm``), the slot shows the
/// still view in place of the editor: the same text in SwiftUI `Text`, at
/// the height of the last layout of the editor, so no view of the row moves.
///
/// A row that waits at rest in the ``TranscriptRowMountQueue``
/// (``TranscriptSlotForm/waiting``) keeps its static form until the user
/// interacts with it (card ^7625j1b). A press of the mouse on the still view
/// of the slot makes the row real at once: the wait of the row
/// (``SwiftUI/EnvironmentValues/transcriptRowMount``) ends
/// (``TranscriptRowMountQueue/release(_:)``) before the window gives the
/// press to a view, so the press and its drag reach the editor that mounts
/// and select its text (``TranscriptStillInteraction``, card ^hrpzmvp). In
/// each other form, the still view has no such hook. The still view is one
/// accessibility element
/// (``StaticSlotAccessibility``): the press of an assistive app on it, or its
/// focus on it, also makes the row real, so the app reads the text of the
/// editor. A right click on the still view makes the row real before the
/// menu is built, so the item menu of the real row shows
/// (``TranscriptStillInteraction``). A real move of the mouse into the row
/// makes it real too (``TranscriptRowElement``, card ^y4ym5m4).
///
/// A slot whose editor was never laid out, such as the slot of a row that
/// shows its static form from its first frame, shows the still view at the
/// height of its text. The row then has the exact height of the height
/// cache (``TranscriptStaticRowHeights``), so the row does not move when it
/// changes form.
///
/// The height is not observable, so a new height does not make the slot
/// evaluate its body again. The slot reads it when the form of its row
/// changes.
///
/// A slot of Markdown text, of code or of an output names its text part
/// (``picturePart``). While the height cache of the thread has a picture of
/// that part, which EditorKit drew off the main thread, the still view of
/// the slot is that picture
/// (``StaticPictureView``), not its SwiftUI `Text`. Thus the list lays out
/// no text on the main thread while it moves (card ^9ync5h3). The picture
/// has the measured height of the text, so the row does not move.
///
/// A slot whose still view cannot show its text, such as a Markdown text
/// with math (card ^hh39bp4), keeps its editor in each form
/// (``keepsEditor``). The row keeps the frame of its static form, at the
/// exact height of the height cache, so the row does not move.
///
/// Each time the slot mounts its editor, such as when a mouse move makes
/// its row real (card ^y4ym5m4), the slot first gives the model of the
/// editor (``model``) the prepared measure of EditorKit of its text part,
/// when the height cache of the thread has one
/// (``TranscriptRowPictures/editorInput(of:)``). The model adopts the
/// parse, the scan and the wrap map of the measure (`EditorModel.adopt(_:)`),
/// so the mount does not parse, scan or wrap the text on the main thread
/// again.
struct StaticEditorSlot<Editor: View, Still: View>: View {
  /// The EditorKit editor of the text area.
  let editor: Editor

  /// Makes the still view of the static form. The slot calls it only in the
  /// static form.
  @ViewBuilder let still: () -> Still

  /// Whether the slot shows its editor in each form, because the still view
  /// cannot show its text.
  let keepsEditor: Bool

  /// The text part whose picture the slot shows in place of its still
  /// view, or `nil` for a slot with no picture.
  let picturePart: TranscriptTextPart?

  /// The model of the editor, which takes the prepared measure of
  /// ``picturePart`` when the editor mounts, or `nil`.
  let model: EditorModel?

  @Environment(\.transcriptSlotForm) private var form
  @Environment(\.transcriptRowPictures) private var pictures

  /// Whether the editor of the slot is mounted.
  @State private var editorMount = SlotEditorMount()

  /// The height of the editor at its last layout.
  @State private var laidOutHeight = LaidOutHeight()

  /// Makes the slot of an editor.
  ///
  /// - Parameters:
  ///   - keepsEditor: Whether the slot shows its editor in each form,
  ///     because the still view cannot show the text. The default is
  ///     `false`.
  ///   - picturePart: The text part whose picture the slot shows in its
  ///     static form, or `nil` (the default) for no picture.
  ///   - model: The model of the editor, which takes the prepared measure
  ///     of `picturePart` when the editor mounts, or `nil` (the default).
  ///   - editor: The EditorKit editor of the text area.
  ///   - still: Makes the static form of the text.
  init(
    keepsEditor: Bool = false, picturePart: TranscriptTextPart? = nil, model: EditorModel? = nil,
    @ViewBuilder editor: () -> Editor, @ViewBuilder still: @escaping () -> Still
  ) {
    self.keepsEditor = keepsEditor
    self.picturePart = picturePart
    self.model = model
    self.editor = editor()
    self.still = still
  }

  var body: some View {
    if !keepsEditor, form.showsStill {
      let _ = editorMount.noteStill()
      StaticSlotStill(picturePart: picturePart, still: still)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .frame(height: laidOutHeight.points, alignment: .top)
        .clipped()
        .modifier(TranscriptStillInteraction())
    } else {
      let _ = editorMount.prepare(model) { picturePart.flatMap { pictures?.editorInput(of: $0) } }
      let laidOutHeight = laidOutHeight
      editor
        .onGeometryChange(for: CGFloat.self) {
          $0.size.height
        } action: {
          laidOutHeight.points = $0
        }
    }
  }
}

/// Whether the editor of a ``StaticEditorSlot`` is mounted, so the slot
/// gives the model of the editor its prepared input one time for each mount
/// (card ^y4ym5m4).
///
/// The value is not observable: the slot changes it while it evaluates its
/// body, and the change evaluates no view.
final class SlotEditorMount {
  /// Whether the slot shows its editor since its last still view.
  private var isMounted = false

  /// Records that the slot shows its still view: the editor is not
  /// mounted.
  func noteStill() {
    isMounted = false
  }

  /// Gives `model` the prepared input of the text when the editor of the
  /// slot mounts now: the first time that the slot shows its editor, or the
  /// first time after a still view.
  ///
  /// - Parameters:
  ///   - model: The model of the editor, or `nil`.
  ///   - input: The prepared measure of EditorKit of the text, or `nil`
  ///     when the height cache has none.
  func prepare(_ model: EditorModel?, input: () -> EditorLayoutMeasure.Prepared?) {
    guard !isMounted else { return }
    isMounted = true
    guard let model, let input = input() else { return }
    model.adopt(input)
  }
}

/// The interaction of the user with a still view of a thread row: the
/// still view of a ``StaticEditorSlot``, or a ``TranscriptFlatRow`` (card
/// ^7625j1b).
///
/// In a row that waits at rest in the ``TranscriptRowMountQueue``
/// (``TranscriptSlotForm/waiting``), a press of the mouse on the still view
/// ends the wait of the row (``SwiftUI/EnvironmentValues/transcriptRowMount``),
/// so the row shows its real form at once. The EditorKit press hook
/// (`onPressWillBegin(perform:)`) ends the wait before the window gives the
/// press to a view, and then lays the window out. Thus the window gives the
/// press to the view of the real row under the pointer, and a press and
/// drag on the still view selects the text of the editor that mounts (card
/// ^hrpzmvp). In each other form, the still view has no such hook. The still view is one accessibility element
/// (``StaticSlotAccessibility``): the press of an assistive app on it, or its
/// focus on it, also ends the wait. A mouse move into the row ends the wait
/// too (``TranscriptRowElement``, card ^y4ym5m4); the mouse that only comes
/// to rest on the row does not.
///
/// A right click on the still view of a waiting row also ends the wait,
/// before the menu is built (card ^y4ym5m4). Behind the still view stands
/// the site of an EditorKit context menu (`.commandContextMenu`) whose
/// `willOpen` hook ends the wait. EditorKit runs the hook of the innermost
/// site under a right click before the window gives the click to a view,
/// and lays the window out. The row is then real, so the click reaches the
/// views of the real row, and the item menu of the real row shows, such as
/// Copy Code Block in a code block. The site stands only in a waiting row,
/// so a moving row makes no site.
///
/// The context menu also holds the press hook (its `pressWillBegin` hook),
/// so one site view behind the still view serves the press and the right
/// click (card ^f2jt628). A right click or a Control-click runs only the
/// `willOpen` hook, and a plain press runs only the press hook. Outside a
/// command system, the still view has no context menu, and its site holds
/// only the press hook (`onPressWillBegin(perform:)`).
struct TranscriptStillInteraction: ViewModifier {
  @Environment(\.transcriptSlotForm) private var form
  @Environment(\.transcriptRowMount) private var rowMount
  @Environment(\.transcriptRowMounts) private var mounts
  @Environment(\.agentCommandSystem) private var system

  /// Whether an assistive app has its focus on the still view.
  @AccessibilityFocusState private var isAccessibilityFocused: Bool

  func body(content: Content) -> some View {
    content
      .background { interactionSite }
      .accessibilityElement(children: .combine)
      .accessibilityIdentifier(StaticSlotAccessibility.identifier)
      .accessibilityAction { noteInteraction() }
      .accessibilityFocused($isAccessibilityFocused)
      .onChange(of: isAccessibilityFocused) { _, isFocused in
        noteAccessibilityFocus(isFocused)
      }
  }

  /// The one site behind the still view of a waiting row, or no view in
  /// each other form (card ^hrpzmvp, card ^f2jt628).
  ///
  /// In a command system, the site is the site of the context menu. Its
  /// opening ends the wait of the row, and its press hook ends the wait
  /// before the window gives a plain press to a view. Outside a command
  /// system, the site holds only the press hook.
  @ViewBuilder private var interactionSite: some View {
    if form == .waiting {
      if let system {
        Color.clear.commandContextMenu(
          system, unavailable: .agentItem, willOpen: noteInteraction, pressWillBegin: noteInteraction)
      } else {
        Color.clear.onPressWillBegin(perform: noteInteraction)
      }
    }
  }

  /// Records an interaction of the user with the still view: a press of
  /// the mouse, a right click, or a press of an assistive app. In a row that waits, the
  /// wait of the row ends, so the row shows its real form at once. While
  /// the rows move, the row shows its real form when they come to rest.
  private func noteInteraction() {
    guard let rowMount, rowMount.waits else { return }
    mounts?.release(rowMount)
  }

  /// Records a new focus of an assistive app on the still view: the focus
  /// that comes on it is an interaction (``noteInteraction()``).
  ///
  /// - Parameter isFocused: Whether the app has its focus on the still view.
  private func noteAccessibilityFocus(_ isFocused: Bool) {
    guard isFocused else { return }
    noteInteraction()
  }
}

/// The accessibility of a still view of a thread row: the still view of a
/// ``StaticEditorSlot``, or a ``TranscriptFlatRow`` (card ^7625j1b).
///
/// The still view is one element that holds the text of the slot. Its
/// press, and the focus of an assistive app on it, make the row of the slot
/// real.
enum StaticSlotAccessibility {
  /// The accessibility identifier of a still view.
  static let identifier = "static-editor-slot-still"
}
