import SwiftUI

/// The motion signal of the rows of a thread (card ^9ync5h3, spike
/// ^fa3j934).
///
/// While the list of a ``ConversationView`` moves, each row that can show
/// its static form shows it (``TranscriptStaticRow``): its text in SwiftUI
/// `Text`, and no EditorKit editor. At rest, each row shows its real form.
/// The list moves while the SwiftUI scroll phase is not idle: the user
/// drags, flicks or scrolls the list, the list decelerates, or the kit
/// animates a scroll. The list also moves in a motion that SwiftUI reports
/// with no live phase: free steps of its offset in consecutive frames
/// (``TranscriptUnphasedScroll``, card ^5tkkb4g).
///
/// While a jump session of EditorKit is open, the rows do not move: each
/// row shows its real form, so that the jump targets of the rows are the
/// targets of the real views.
///
/// Only a live motion of the user (``isLiveMotion(_:)``) makes the rows
/// that come into the list wait in the ``TranscriptRowMountQueue`` (card
/// ^7625j1b). A scroll of the kit, such as a jump to a row, makes no row
/// wait.
enum TranscriptRowMotion {
  /// Tells if the list moves in a scroll phase.
  ///
  /// - Parameter phase: The scroll phase of the list.
  /// - Returns: `true` when `phase` is not idle.
  static func isMoving(_ phase: ScrollPhase) -> Bool {
    phase != .idle
  }

  /// Tells if the user moves the list in a scroll phase: the user drags,
  /// flicks or scrolls the list, or the list decelerates after a flick. An
  /// animated scroll of the kit is not a live motion.
  ///
  /// - Parameter phase: The scroll phase of the list.
  /// - Returns: `true` when `phase` scrolls and is not the animating phase.
  static func isLiveMotion(_ phase: ScrollPhase) -> Bool {
    phase.isScrolling && phase != .animating
  }

  /// Tells if the rows of the list show their static forms.
  ///
  /// - Parameters:
  ///   - isMoving: Whether the list moves (``isMoving(_:)``).
  ///   - isJumping: Whether a jump session of EditorKit is open.
  /// - Returns: `true` when the list moves and no jump session is open.
  static func rowsMove(isMoving: Bool, isJumping: Bool) -> Bool {
    isMoving && !isJumping
  }
}

/// The motion of the rows of a thread, from the scroll phases of its list
/// (card ^9ync5h3).
///
/// The end of a live motion of the user comes in two frames. In the frame
/// of the end, the rows take the hit test again (``isLiveMoving`` is
/// `false`), and they keep their motion form (``isMoving`` stays `true`).
/// One frame later (``endMotion()``), the rows come to rest and change
/// their form. Thus the hover of the row under a still mouse and the form
/// change of the rows never land in the same frame. While the end waits
/// for its frame (``endsLiveMotion``), a row that the list makes waits in
/// the ``TranscriptRowMountQueue`` as a row of the motion does. The end of
/// a scroll of the kit comes in one frame.
///
/// A motion with no live phase (``noteUnphasedMotion()``) is a live motion
/// too. Its end (``endUnphasedMotion()``) comes in the same two frames.
struct TranscriptMotionState: Equatable {
  /// Whether the rows move: the list moves (``TranscriptRowMotion/isMoving(_:)``),
  /// or a live motion ended and its next frame did not come yet.
  private(set) var isMoving = false

  /// Whether the user moves the list
  /// (``TranscriptRowMotion/isLiveMotion(_:)``).
  private(set) var isLiveMoving = false

  /// Whether a live motion ended, and the rows wait for the next frame to
  /// come to rest (``endMotion()``).
  private(set) var endsLiveMotion = false

  /// Whether the rows move in a motion for which SwiftUI reports no live
  /// phase (``noteUnphasedMotion()``, card ^5tkkb4g).
  private(set) var isUnphased = false

  /// Whether the last scroll phase of the list is idle. Only then can a
  /// motion with no live phase start.
  private var phaseIsIdle = true

  /// Records a new scroll phase of the list.
  ///
  /// - Parameter phase: The new scroll phase.
  /// - Returns: `true` when the phase ends a live motion: the caller then
  ///   calls ``endMotion()`` in the next frame.
  mutating func note(_ phase: ScrollPhase) -> Bool {
    let isLive = TranscriptRowMotion.isLiveMotion(phase)
    let moving = TranscriptRowMotion.isMoving(phase)
    endsLiveMotion = isLiveMoving && !isLive && !moving
    isLiveMoving = isLive
    phaseIsIdle = phase == .idle
    isUnphased = false
    isMoving = moving || endsLiveMotion
    return endsLiveMotion
  }

  /// Brings the rows to rest in the frame after the end of a live motion.
  /// When a new phase came after that end, the call changes nothing.
  mutating func endMotion() {
    guard endsLiveMotion else { return }
    endsLiveMotion = false
    isMoving = false
    isUnphased = false
  }

  /// Starts or continues a live motion for which SwiftUI reports no live
  /// phase: the offset of the list moves in free steps in consecutive
  /// frames while the phase stays idle (``TranscriptUnphasedScroll``). In
  /// any other phase, the phase gives the motion, and the call changes
  /// nothing. A step in the frame of the end of the motion continues the
  /// motion.
  mutating func noteUnphasedMotion() {
    guard phaseIsIdle else { return }
    isUnphased = true
    isLiveMoving = true
    isMoving = true
    endsLiveMotion = false
  }

  /// Ends a live motion with no live phase, in the first frame with no free
  /// step. The rows take the hit test again, and come to rest in the next
  /// frame (``endMotion()``), as at the end of a live phase.
  ///
  /// - Returns: `true` when the call ends such a motion: the caller then
  ///   calls ``endMotion()`` in the next frame.
  mutating func endUnphasedMotion() -> Bool {
    guard isUnphased, isLiveMoving else { return false }
    isLiveMoving = false
    endsLiveMotion = true
    return true
  }
}

/// Takes the hit test away from one element of the rows of a thread in a
/// live motion of the user (card ^9ync5h3).
///
/// In a live motion, the content moves under a still mouse, and SwiftUI
/// hit-tests each hover responder of the rows again on each frame. The
/// elements take no hit test then, so their rows have no hover responder
/// to test. A scroll-wheel event goes to the scroll view of the list. At
/// rest, and in the frame of the end of a live motion
/// (``TranscriptMotionState``), the elements take the hit test again.
///
/// ``ConversationView`` gives the modifier to each element in its
/// `ForEach`, outside the body of the row, so a change of the hit test
/// evaluates no row. One modifier on the lazy stack of the rows also keeps
/// the hover responders from the hit test, but then the list draws the
/// layers of some rows again in the steps of a flick
/// (`TranscriptRowRedrawTests`).
struct TranscriptRowsHitTest: ViewModifier {
  /// Whether the user moves the rows
  /// (``TranscriptMotionState/isLiveMoving``). It is `false` in the frame
  /// of the end of a live motion.
  let rowsMoveLive: Bool

  func body(content: Content) -> some View {
    content.allowsHitTesting(!rowsMoveLive)
  }
}

extension EnvironmentValues {
  /// Whether the rows of the thread move (``TranscriptRowMotion``).
  ///
  /// ``ConversationView`` sets it for its rows. Each
  /// ``TranscriptRowElement`` reads it, and shows the static form of its
  /// row while the value is `true` (``TranscriptStaticRow``). Outside a
  /// thread, the value is `false`, so each row shows its real form.
  @Entry var transcriptRowsMove = false

  /// Whether the rows of the thread move in a live motion of the user
  /// (``TranscriptRowMotion/isLiveMotion(_:)``), or in the frame of the end
  /// of such a motion (``TranscriptMotionState/endsLiveMotion``).
  ///
  /// ``ConversationView`` sets it for its rows. A static row that comes
  /// into view while the value is `true` waits in the
  /// ``TranscriptRowMountQueue`` (``TranscriptRowElement``). The value
  /// stays `true` in the frame of the end of a live motion, so a row that
  /// comes into view in that frame waits too, and the rows evaluate no
  /// change in that frame. The stack of the rows takes the hit test again
  /// in that frame (``TranscriptRowsHitTest``). Outside a thread, the value
  /// is `false`.
  @Entry var transcriptRowsMoveLive = false
}

/// One sample of the scroll geometry of the list of a thread, for the
/// steps of a motion with no live scroll phase (``TranscriptUnphasedScroll``,
/// card ^5tkkb4g).
struct TranscriptScrollSample: Equatable {
  /// The vertical content offset of the scroll view, in points.
  var offsetY: CGFloat

  /// The size of the content of the scroll view.
  var contentSize: CGSize

  /// The size of the container of the scroll view.
  var containerSize: CGSize

  /// The content insets of the scroll view.
  var insets: EdgeInsets

  /// The number of writes of the list to its scroll position
  /// (``ConversationScrollPosition/writeCount``) when the sample was made.
  var listWrites: Int

  /// Makes a sample from a scroll geometry of the list.
  ///
  /// - Parameters:
  ///   - geometry: The scroll geometry.
  ///   - listWrites: The number of writes of the list to its scroll
  ///     position.
  init(_ geometry: ScrollGeometry, listWrites: Int) {
    self.init(
      offsetY: geometry.contentOffset.y, contentSize: geometry.contentSize, containerSize: geometry.containerSize,
      insets: geometry.contentInsets, listWrites: listWrites)
  }

  /// Makes a sample from its values.
  ///
  /// - Parameters:
  ///   - offsetY: The vertical content offset.
  ///   - contentSize: The size of the content.
  ///   - containerSize: The size of the container.
  ///   - insets: The content insets.
  ///   - listWrites: The number of writes of the list to its scroll
  ///     position.
  init(offsetY: CGFloat, contentSize: CGSize, containerSize: CGSize, insets: EdgeInsets, listWrites: Int) {
    self.offsetY = offsetY
    self.contentSize = contentSize
    self.containerSize = containerSize
    self.insets = insets
    self.listWrites = listWrites
  }

  /// Tells if the sample has the same content, container and insets as
  /// `other`: a change of the offset between the two then moves only the
  /// content, as a scroll of the user does.
  ///
  /// - Parameter other: The other sample.
  /// - Returns: `true` when only the offset or the write count can differ.
  func hasSameFrame(as other: TranscriptScrollSample) -> Bool {
    contentSize == other.contentSize && containerSize == other.containerSize && insets == other.insets
  }
}

/// The record of the free steps of the list of a thread: the moves of its
/// content for which SwiftUI reports no live scroll phase (card ^5tkkb4g).
///
/// In a real-scroll trace, the first flick of a thread reported no
/// `.interacting` phase and no `.decelerating` phase. The phase stayed
/// idle, but the scroll geometry moved on each frame, so the rows that came
/// into view mounted their editors. A free step is a change of the offset
/// with an idle phase, with the same content size, container size and
/// insets, and with no write of the list to its scroll position since the
/// last change of the offset (``record(_:)``). The geometry of a scroll of
/// the kit, of a bottom anchor that follows a growing row, and of a resize
/// of the list is no free step.
///
/// One free step is not a motion: a jump that does not write the scroll
/// position, such as a jump of the minimap, is one step. A free step in the
/// frame after a free step moves the rows (``noteStep(continuesMotion:)``,
/// ``noteFrame()``), as the frames of a flick do. A move of the clip view
/// with no frame between its steps, as in a test at rest, is no motion.
///
/// The record is a class that no body reads: the transform of the scroll
/// geometry writes it on each frame, with no action of SwiftUI
/// (``TranscriptScrollOffset`` does the same for the offset).
@MainActor final class TranscriptUnphasedScroll {
  /// Whether the last scroll phase of the list is idle. In any other
  /// phase, the phase gives the motion, and no step is free.
  private var phaseIsIdle = true

  /// The last sample of the geometry, or `nil` before the first sample.
  private var last: TranscriptScrollSample?

  /// The write count of the scroll position at the last change of the
  /// offset (``TranscriptScrollSample/listWrites``).
  private var writesAtLastMove = 0

  /// The number of free steps. The transform of the geometry returns it,
  /// so only a free step runs the action of the geometry.
  private var freeSteps = 0

  /// Whether a free step came since the last frame.
  private var steppedInFrame = false

  /// Whether a free step came in the frame before the last frame.
  private var steppedInLastFrame = false

  /// Makes a record with no sample.
  init() {}

  /// Records a new scroll phase of the list. A phase change ends the
  /// watch of the frames: the phase now gives the motion.
  ///
  /// - Parameter phase: The new scroll phase.
  func notePhase(_ phase: ScrollPhase) {
    phaseIsIdle = phase == .idle
    steppedInFrame = false
    steppedInLastFrame = false
  }

  /// Records a sample of the geometry of the list.
  ///
  /// - Parameter sample: The sample.
  /// - Returns: The number of free steps, which changes only when the
  ///   sample is a free step.
  func record(_ sample: TranscriptScrollSample) -> Int {
    defer { last = sample }
    guard let last else {
      writesAtLastMove = sample.listWrites
      return freeSteps
    }
    guard sample.offsetY != last.offsetY else { return freeSteps }
    let listScrolled = sample.listWrites != writesAtLastMove
    writesAtLastMove = sample.listWrites
    if phaseIsIdle, !listScrolled, sample.hasSameFrame(as: last) {
      freeSteps += 1
    }
    return freeSteps
  }

  /// Records a free step.
  ///
  /// - Parameter continuesMotion: Whether the rows move in a motion with
  ///   no live phase (``TranscriptMotionState/isUnphased``).
  /// - Returns: `true` when the step moves the rows: the rows move with no
  ///   live phase already, or a free step came in the last frame.
  func noteStep(continuesMotion: Bool) -> Bool {
    steppedInFrame = true
    return continuesMotion || steppedInLastFrame
  }

  /// Records a frame of the display.
  ///
  /// - Returns: `true` when a free step came since the last frame. The
  ///   caller then watches the next frame.
  func noteFrame() -> Bool {
    let stepped = steppedInFrame
    steppedInLastFrame = stepped
    steppedInFrame = false
    return stepped
  }
}
