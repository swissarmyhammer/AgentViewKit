import EditorCommands
import EditorCommandsUI
import EditorStyle
import EditorSwiftUI
import FoundationModelsACPClient
import SwiftUI

/// One shown entry of the transcript and its position in the transcript.
///
/// The `ForEach` of the rows of a ``ConversationView`` maps the positions of
/// the shown entries to slots lazily, so a body of the list builds no array
/// of the entries. The id of a slot is the id of its entry, so the row
/// identity is `TranscriptEntry.id` (plan.md §3.8) and not the position: a
/// replay gives a position to a new entry.
struct TranscriptRowSlot: Identifiable {
  /// The position of the entry in the transcript.
  let position: Int

  /// The entry.
  let entry: TranscriptEntry

  /// The id of the entry.
  var id: TranscriptEntry.ID {
    entry.id
  }
}

/// One element of the `ForEach` of the rows of a ``ConversationView``: the
/// row of an entry, and the modelChanged status lines after it
/// (task ^c4sg6gz).
///
/// The element is one view, so the virtual stack of the list
/// (``TranscriptRowStack``) places and measures one view for each element.
///
/// The row gives its position in the transcript and its coordinate space to
/// the file views in it, which place their files in the
/// ``TranscriptFileOrder`` of the thread (card ^4138tmp). The row gets its
/// liveness as a `Bool` (``TranscriptRowLiveness``), so a move of the
/// ``LiveRowRange`` evaluates only the responses of the rows that enter or
/// leave the range. The row gets the search mark of its entry
/// (``TranscriptSearchRowMark``). A row with no search hit gets nothing.
/// The row and the lines are in the linked reading group of the thread, so
/// VoiceOver reads from one row into the next row
/// (``ThreadAccessibility/threadGroupID``).
///
/// A row that comes into the list while the rows move
/// (``TranscriptRowMotion``) shows its static form (``TranscriptStaticRow``,
/// card ^9ync5h3), unless a hold keeps it real (``TranscriptRowHolds``): the
/// keyboard focus in its item scope, the mouse, the text selection of the
/// thread in one of its text areas, or the stream of its entry. A row that
/// was shown at rest before the motion started stays real for the whole
/// motion, so a flick does not swap the editors of the rows in view. A row
/// whose height the thread does not know yet shows its real form. When
/// such a row comes into view in a live motion with the height of its
/// first layout, it reads that height again and takes its static form, so
/// it mounts its editors one time in the motion. The mouse holds a row only
/// when it comes on the row at rest: a row that moves under the mouse does
/// not mount its editors. The mouse does not hold a row that waits in the
/// queue: the row under the mouse at the end of a live motion keeps its
/// static form as each other row of the motion does
/// (``TranscriptRowHolds/keepsRealRow(waitsToMount:)``). A press of the
/// mouse on the static text of a row that waits at rest, and a right click
/// on it, make the row real at once (``StaticEditorSlot``). A real move of
/// the mouse into a row that waits at rest makes the row real too, before
/// a press, a drag or a right click (card ^y4ym5m4). A list that comes to
/// rest under a still mouse makes no row real: SwiftUI then calls the
/// hover of the row under the mouse at the last place of the mouse, and
/// that is no move (``TranscriptRowMountQueue/notePointer(at:)``).
///
/// Only a row that shows its static form in a live motion of the user
/// (``SwiftUI/EnvironmentValues/transcriptRowsMoveLive``) waits in the
/// ``TranscriptRowMountQueue`` of the thread (card ^7625j1b). The mount of
/// a row that the list makes in a live motion waits from the start of the
/// row, so the row stays static at rest also when it did not appear before
/// the rest. A row in view puts its mount in the queue when it shows its
/// static form in a live motion. A waiting row keeps its static form at
/// rest, and mounts its editors only when the user interacts with it, or
/// when its data changes
/// (``TranscriptRowMountQueue/releaseOnEdit(_:of:expandedBlocks:)``), so a
/// rest after a flick mounts no editor. A row that shows its real form
/// never waits: its mount leaves the queue at once, so a row that is real
/// at the end of a motion stays real at rest. A row that a scroll of the
/// kit makes, such as the row of a jump, does not wait. A row that leaves
/// the view leaves the queue and keeps its wait, so a row that the list
/// keeps out of view does not mount its editors. A row that is real at
/// rest or in a motion for a different cause, such as a hold, leaves the
/// queue at once, and each of its text areas shows its editor.
///
/// In a live motion of the user, the row and its status lines take no hit
/// test (``TranscriptRowsHitTest``, which ``ConversationView`` gives to
/// each element), and the live motion ends the hover of the row
/// (``TranscriptRowHover``).
/// The row of an entry, or no view for an entry that draws no row
/// (``TranscriptEntry/drawsNoRow``), such as an agent message with no text.
///
/// The modifier reads the content of the entry in its own body, so a chunk
/// of a message evaluates only this body, and not the body of the element.
/// The check stops at the first character that is not white space.
private struct TranscriptNoRow: ViewModifier {
  /// The entry of the row.
  let entry: TranscriptEntry

  func body(content: Content) -> some View {
    if !entry.drawsNoRow {
      content
    }
  }
}

struct TranscriptRowElement: View, Equatable {
  /// The entry of the row, and its position.
  let slot: TranscriptRowSlot

  /// Whether the entry is the last entry of the transcript.
  ///
  /// The element of the last entry has the row padding of the style below
  /// it, in place of a bottom inset of the content of the list. Thus the
  /// bottom of the element is the end of the content, and a scroll to the
  /// bottom of the element stops at the end of the content (task ^pc1w14d).
  let isLast: Bool

  /// The status lines after the entry, in arrival order.
  let lines: [ModelChangeLine]

  @Environment(\.editorStyle) private var editorStyle
  @Environment(\.transcriptRowsMove) private var rowsMove
  @Environment(\.transcriptRowsMoveLive) private var rowsMoveLive
  @Environment(\.staticRowHeights) private var heights
  @Environment(\.transcriptRowMounts) private var mounts
  @Environment(\.sessionModel) private var session
  @Environment(\.expandedBlocksStore) private var expandedBlocks
  @Environment(\.transcriptSearch) private var search
  @Environment(\.textSelectionRegion) private var threadSelection

  /// Whether the keyboard focus is in the item scope of the row. The focus
  /// modifier of the row writes it (``TranscriptRowFocus``), so the body
  /// of the row does not read the focused values of the window.
  @State private var hasFocus = false

  /// The text selection region of the row.
  @State private var selection = TranscriptRowSelection()

  /// Whether the mouse came on the row at rest, and is still on it.
  @State private var hover = TranscriptRowHover()

  /// Whether the row showed its real form at rest. A row that the list
  /// makes while the rows move did not, until the user interacts with it.
  @State private var wasShownAtRest = false

  /// The count of the reads of the height of the first layout of the row.
  /// A row in view that is real in a live motion, only because the thread
  /// did not know its height, changes it when the thread knows the height,
  /// so the row evaluates its form again with that height. The height
  /// record is not observable.
  @State private var heightReads = 0

  /// The wait of the row in the queue of the thread.
  @State private var mount: TranscriptRowMount

  /// Whether the row built the views of its real row, so its static form
  /// keeps them and is not its flat form (``TranscriptRowRealViews``).
  @State private var realViews = TranscriptRowRealViews()

  /// Makes the element of an entry.
  ///
  /// - Parameters:
  ///   - slot: The entry of the row, and its position.
  ///   - isLast: Whether the entry is the last entry of the transcript.
  ///   - lines: The status lines after the entry, in arrival order.
  ///   - entersWhileMoving: Whether the rows of the thread move in a live
  ///     motion of the user when the list makes the row. The mount of such
  ///     a row waits from its start, until the row shows its real form.
  init(slot: TranscriptRowSlot, isLast: Bool, lines: [ModelChangeLine], entersWhileMoving: Bool = false) {
    self.slot = slot
    self.isLast = isLast
    self.lines = lines
    _mount = State(initialValue: TranscriptRowMount(waits: entersWhileMoving))
  }

  var body: some View {
    let row = ItemRow(entry: slot.entry)
    let rowsMove = rowsMove
    // The body reads the count, so a new read of the height evaluates it.
    let _ = heightReads
    let slotForm = TranscriptRowForm.slotForm(
      rowsMove: rowsMove, waitsToMount: mounts != nil && mount.waits, holds: holds,
      knowsHeight: heights?.knowsHeight(of: slot.id) ?? false)
    let isStatic = slotForm != .real
    let formChange = TranscriptRowFormChange(isStatic: isStatic, rowsMove: rowsMove, rowsMoveLive: rowsMoveLive)
    ConversationLayout.tileStack(editorStyle) {
      row
        .equatable()
        .accessibilityReadingGroup(ThreadAccessibility.threadGroupID)
        .modifier(TranscriptSearchRowMark(rowKey: row.id))
        .environment(\.transcriptRowPosition, slot.position)
        .modifier(TranscriptRowLiveness(position: slot.position))
        .coordinateSpace(.named(TranscriptFileOrder.rowSpace))
        .textSelectionRegion(selection.forwarding(to: threadSelection))
        .modifier(
          TranscriptStaticRow(
            entry: slot.entry, slotForm: slotForm, heights: heights, realViews: realViews
          ) {
            noteFirstHeight(rowsMoveLive: rowsMoveLive)
          })
        // The flat form of the row is outside the content of the static
        // row, so the wait of the row reaches both forms.
        .environment(\.transcriptRowMount, mount)
        .onContinuousHover(coordinateSpace: .global) { phase in
          noteHover(phase, rowsMove: rowsMove)
        }
        .modifier(TranscriptNoRow(entry: slot.entry))
      TranscriptStatusLines(lines: lines)
    }
    .padding(.bottom, isLast ? editorStyle.rowPadding : 0)
    .onAppear { noteAppear(isStatic: isStatic, rowsMoveLive: rowsMoveLive) }
    .onDisappear { noteDisappear() }
    .onChange(of: formChange, initial: true) { _, change in
      noteForm(change)
    }
    .modifier(TranscriptRowFocus(itemScope: slot.entry.itemScopeSegment, hasFocus: $hasFocus))
  }

  /// Tells whether two elements show the same row: the same entry object at
  /// the same position, the same last state, and the same status lines.
  ///
  /// The virtual stack of the list evaluates its body each time that the
  /// rows in view change (``TranscriptRowStack``). With this equality, an
  /// element that stays in the stack does not evaluate its body again then
  /// (card ^kr7cx7b). The motion of the rows when the list makes the element
  /// sets only the first turn of the element, so it is not part of the
  /// equality.
  ///
  /// - Parameters:
  ///   - lhs: An element.
  ///   - rhs: An element.
  /// - Returns: `true` when the two elements show the same row.
  static func == (lhs: TranscriptRowElement, rhs: TranscriptRowElement) -> Bool {
    lhs.slot.position == rhs.slot.position && lhs.slot.id == rhs.slot.id
      && ObjectIdentifier(lhs.slot.entry.object) == ObjectIdentifier(rhs.slot.entry.object)
      && lhs.isLast == rhs.isLast && lhs.lines == rhs.lines
  }

  /// Records that the row comes into view. A static row in a live motion,
  /// or a row whose mount waits, puts its mount in the queue of the thread.
  /// A real row whose height the thread knows now reads that height
  /// (``readHeightIfNeeded(rowsMoveLive:)``).
  ///
  /// - Parameters:
  ///   - isStatic: Whether the row shows its static form.
  ///   - rowsMoveLive: Whether the rows of the thread move in a live
  ///     motion of the user, or in the frame of its end
  ///     (``SwiftUI/EnvironmentValues/transcriptRowsMoveLive``).
  private func noteAppear(isStatic: Bool, rowsMoveLive: Bool) {
    mount.isInView = true
    if isStatic {
      guard rowsMoveLive || mount.waits else { return }
      waitForInteraction()
    } else if heights?.knowsHeight(of: slot.id) == true {
      readHeightIfNeeded(rowsMoveLive: rowsMoveLive)
    }
  }

  /// Records that the thread knows the height of the row for the first
  /// time: a row in view reads that height
  /// (``readHeightIfNeeded(rowsMoveLive:)``). A row out of view reads it
  /// when it comes into view, so it does not change form out of view.
  ///
  /// - Parameter rowsMoveLive: Whether the rows of the thread move in a
  ///   live motion of the user, or in the frame of its end
  ///   (``SwiftUI/EnvironmentValues/transcriptRowsMoveLive``).
  private func noteFirstHeight(rowsMoveLive: Bool) {
    guard mount.isInView else { return }
    readHeightIfNeeded(rowsMoveLive: rowsMoveLive)
  }

  /// Evaluates the form of the row again with the height that the thread
  /// knows now, when the row is real in a live motion only because the
  /// thread did not know its height, and the thread has a queue. The row
  /// then takes its static form in the step in which it gets its height,
  /// and waits in the queue, so it mounts its editors one time in the
  /// motion.
  ///
  /// - Parameter rowsMoveLive: Whether the rows of the thread move in a
  ///   live motion of the user, or in the frame of its end
  ///   (``SwiftUI/EnvironmentValues/transcriptRowsMoveLive``).
  private func readHeightIfNeeded(rowsMoveLive: Bool) {
    guard mounts != nil, rowsMoveLive, !holds.keepsRealRow(waitsToMount: mount.waits) else { return }
    heightReads += 1
  }

  /// Records a hover callback of the row.
  ///
  /// A row that comes under the mouse while the rows move takes no hold,
  /// so it does not mount its editors during the move. At rest, a real
  /// move of the mouse on a row that waits in the queue ends its wait, so
  /// the row is real before the user presses, drags or right-clicks on it
  /// (card ^y4ym5m4). A callback at the last place of the mouse, such as
  /// the callback of the row under a still mouse when the list comes to
  /// rest, is no move (``TranscriptRowMountQueue/notePointer(at:)``), so
  /// the rest mounts no editor.
  ///
  /// - Parameters:
  ///   - phase: The phase of the hover, with the place of the mouse in the
  ///     global space.
  ///   - rowsMove: Whether the rows of the thread move.
  private func noteHover(_ phase: HoverPhase, rowsMove: Bool) {
    guard case .active(let location) = phase else {
      hover.note(hovering: false, rowsMove: rowsMove)
      return
    }
    hover.note(hovering: true, rowsMove: rowsMove)
    guard let mounts, mounts.notePointer(at: location), !rowsMove, mount.waits else { return }
    mounts.release(mount)
  }

  /// Records that the row leaves the view: its mount leaves the queue of
  /// the thread, and keeps its wait.
  private func noteDisappear() {
    mount.isInView = false
    mounts?.withdraw(mount)
  }

  /// Records a new form of the row.
  ///
  /// A real row leaves the queue and does not wait, at rest or in a
  /// motion. A real row at rest holds its real form in the next motion. A
  /// row in view that takes its static form in a live motion puts its
  /// mount in the queue. A live motion ends the hover of the row
  /// (``TranscriptRowHover/noteLiveMotion()``).
  ///
  /// - Parameter change: The form of the row and the motion of the rows.
  private func noteForm(_ change: TranscriptRowFormChange) {
    if change.rowsMoveLive, hover.isHovered {
      hover.noteLiveMotion()
    }
    guard change.isStatic else {
      mounts?.release(mount)
      if !change.rowsMove, !wasShownAtRest {
        wasShownAtRest = true
      }
      return
    }
    if change.rowsMoveLive, mount.isInView {
      waitForInteraction()
    }
  }

  /// Puts the mount of the row in the queue of the thread: the row keeps
  /// its static form at rest until the user interacts with it, or until
  /// its data changes (``TranscriptRowMountQueue/releaseOnEdit(_:of:expandedBlocks:)``).
  private func waitForInteraction() {
    mounts?.enqueue(mount)
    mounts?.releaseOnEdit(mount, of: slot.entry, expandedBlocks: expandedBlocks)
  }

  /// The holds that keep the row real while the rows move, and the find
  /// hit that ends the wait of the row at rest.
  ///
  /// Only the last row reads the state of the agent, so a change of the
  /// state evaluates no other row. Only a row that waits reads the find
  /// hits, so a new search evaluates no real row.
  private var holds: TranscriptRowHolds {
    TranscriptRowHolds(
      wasRealAtRest: wasShownAtRest,
      hasFocus: hasFocus,
      isHovered: hover.isHovered,
      hasSelection: selection.holdsSelection,
      streams: isLast && session?.isRunning == true,
      isSearchTarget: mount.waits && TranscriptRowHolds.isSearchTarget(search?.mark(forRowKey: slot.entry.rowKey)))
  }
}

/// The form of a row of a thread and the motion of its rows, whose change
/// the row records (``TranscriptRowElement``, card ^7625j1b).
struct TranscriptRowFormChange: Equatable {
  /// Whether the row shows its static form.
  let isStatic: Bool

  /// Whether the rows of the thread move (``TranscriptRowMotion``).
  let rowsMove: Bool

  /// Whether the rows of the thread move in a live motion of the user, or
  /// in the frame of its end
  /// (``SwiftUI/EnvironmentValues/transcriptRowsMoveLive``).
  let rowsMoveLive: Bool
}

/// Writes whether the keyboard focus is in the item scope of a row of a
/// thread, for the focus hold of the row (``TranscriptRowHolds/hasFocus``,
/// card ^ncd6pyn).
///
/// SwiftUI evaluates each view that reads a focused value again when a view
/// that publishes that value comes into the window or goes out of it. In a
/// command scope, each EditorKit button and each item scope publishes the
/// focused path (`FocusedValues.commandPath`). Thus each row that the list
/// makes in a flick evaluated each other row of the list, when the row
/// element read the focused path in its body: a row that the list mounted
/// before it came into view evaluated its body again in the step that
/// showed it.
///
/// Only this modifier reads the focused path. Its body does not evaluate
/// its content. It reads the focus of the row when the row mounts, and
/// again each time that the focused path changes. It writes the binding
/// only when the value is different from the value of the binding, so the
/// row evaluates its body only for a change of its own focus.
///
/// The body of this modifier still runs again for each mounted row when a
/// view that publishes the focused path comes into the window or goes out
/// of it. This cost stays, because a view that reads a focused value must
/// get it again then. It is acceptable: the body makes only one `onChange`
/// and compares the segments of one path, and it evaluates no content of
/// the row.
struct TranscriptRowFocus: ViewModifier {
  /// The segment of the item scope of the row
  /// (``FoundationModelsACPClient/TranscriptEntry/itemScopeSegment``).
  let itemScope: FocusSegment

  /// Whether the keyboard focus is in the item scope of the row.
  @Binding var hasFocus: Bool

  /// The path of the focused command scope of the window, or `nil`.
  @FocusedValue(\.commandPath) private var focusedPath

  func body(content: Content) -> some View {
    content.onChange(
      of: TranscriptRowHolds.hasFocus(itemScope: itemScope, focusedPath: focusedPath), initial: true
    ) { _, isFocused in
      if hasFocus != isFocused { hasFocus = isFocused }
    }
  }
}

/// Whether the mouse is on a row of a thread, as the row records it for its
/// hover hold (``TranscriptRowHolds/isHovered``, card ^9ync5h3).
///
/// The mouse holds a row only when it comes on the row at rest: a row that
/// moves under the mouse does not mount its editors. In a live motion, the
/// rows take no hit test and get no hover callback
/// (``TranscriptRowElement``), so a live motion clears the hover. When the
/// rows come to rest, the next hover callback of SwiftUI sets it again.
struct TranscriptRowHover: Equatable {
  /// Whether the mouse came on the row at rest, and is still on it.
  private(set) var isHovered = false

  /// Records a hover callback of the row.
  ///
  /// - Parameters:
  ///   - hovering: Whether the mouse is on the row.
  ///   - rowsMove: Whether the rows of the thread move. A mouse that comes
  ///     on the row while the rows move does not hover it.
  mutating func note(hovering: Bool, rowsMove: Bool) {
    guard !hovering || !rowsMove else { return }
    isHovered = hovering
  }

  /// Records that the rows of the thread move in a live motion of the
  /// user: the row takes no more hover callback, so its hover ends.
  mutating func noteLiveMotion() {
    isHovered = false
  }
}

/// The status lines of the modelChanged notices at one place of a
/// ``ConversationView``, in the linked reading group of the thread.
///
/// A line has no text identity, so it is not a scroll target of the anchors
/// (``ModelChangeLine/ID``).
struct TranscriptStatusLines: View {
  /// The lines, in arrival order.
  let lines: [ModelChangeLine]

  var body: some View {
    ForEach(lines) { line in
      ModelChangeNoticeView(line: line)
        .accessibilityReadingGroup(ThreadAccessibility.threadGroupID)
    }
  }
}
