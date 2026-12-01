import Observation
import SwiftUI
import Synchronization
import Testing

@testable import AgentViewKit

/// The changes that the scroll position model of a ``ConversationView``
/// tells its observers (card ^9ync5h3).
///
/// The scroll view writes the position back through its binding while it
/// applies a scroll request, inside the update of SwiftUI. If that write
/// tells a change, the change evaluates ``ConversationScrollPositionBinding``
/// again at once, in the same update, and that evaluation gives the scroll
/// view a new request. In a hosted window the two did not stop, and the main
/// thread was in a loop (`TranscriptSearchStepHostedTests`,
/// `SessionTranscriptViewHostedTests`).
@MainActor @Suite struct ConversationScrollPositionModelTests {
  /// The id of the row of the scroll request of the tests.
  static let rowID = "row"

  /// A production change that fails this test: a write of the scroll view
  /// through the binding of the model tells a change, as the setter of an
  /// `@Observable` property does.
  @Test func aWriteOfTheScrollViewTellsNoChange() {
    let model = ConversationScrollPosition()
    let binding = model.binding { _ in }

    let changes = Self.changes(of: model) { _ in binding.wrappedValue.scrollTo(id: Self.rowID) }

    #expect(changes == 0)
  }

  /// A production change that fails this test: the binding of the model
  /// does not keep a write of the scroll view, so the list reads an old
  /// position.
  @Test func theListReadsAWriteOfTheScrollView() {
    let model = ConversationScrollPosition()

    model.binding { _ in }.wrappedValue.scrollTo(id: Self.rowID)

    #expect(model.value.viewID(type: String.self) == Self.rowID)
  }

  /// A production change that fails this test: the binding of the model
  /// does not give a write of the scroll view to its note, so the reader of
  /// the binding is not evaluated again, and its next update gives the
  /// scroll view the old position of the binding.
  @Test func theNoteGetsAWriteOfTheScrollView() {
    let model = ConversationScrollPosition()
    var noted: ScrollPosition?

    model.binding { noted = $0 }.wrappedValue.scrollTo(id: Self.rowID)

    #expect(noted?.viewID(type: String.self) == Self.rowID)
  }

  /// A production change that fails this test: a write of the scroll view
  /// while the user moves the rows keeps the row id of the write as a
  /// request (card ^st3t0wb).
  ///
  /// In a flick, SwiftUI writes the row at the top edge as a position that
  /// the user did not set. The binding holds such writes, so its reader is
  /// not evaluated. At the end of the motion, the reader gives the scroll
  /// view a new binding with that position, and the scroll view applied it
  /// as a scroll to the row: the list jumped 238 pt in the first frame of
  /// rest (real-scroll trace of main 67cd3205).
  @Test func aHeldWriteOfTheScrollViewKeepsAPositionOfTheUser() {
    let model = ConversationScrollPosition()

    model.binding(holdsWrites: true) { _ in }.wrappedValue.scrollTo(id: Self.rowID)

    #expect(model.value.isPositionedByUser)
    #expect(model.value.viewID(type: String.self) == nil)
  }

  /// A production change that fails this test: a held write of the scroll
  /// view goes to the note, so it evaluates the reader in each step of a
  /// flick (card ^9ync5h3).
  @Test func aHeldWriteOfTheScrollViewGoesToNoNote() {
    let model = ConversationScrollPosition()
    var noted: ScrollPosition?

    model.binding(holdsWrites: true) { noted = $0 }.wrappedValue.scrollTo(id: Self.rowID)

    #expect(noted == nil)
  }

  /// A production change that fails this test: the binding decides to hold
  /// a write of the scroll view only from the value that the last body gave
  /// it, and not from the motion of the rows at the time of the write
  /// (card ^d0c0552).
  ///
  /// In Testudo, a small wheel step at rest moved the clip view before
  /// SwiftUI reported a scroll phase. In one later update, the motion of the
  /// rows became live, and then SwiftUI wrote the row at the top edge
  /// through the binding of the last body, which did not hold the writes.
  /// The model kept that row as a request, and the next body gave it to the
  /// scroll view, which scrolled the clip view back to the row: the step
  /// moved no row (trace of the debug branch `debug-d0c0552`).
  @Test func aWriteOfTheScrollViewAfterTheRowsMoveLiveGivesNoRequest() {
    let model = ConversationScrollPosition()
    let bindingOfTheLastBody = model.binding(holdsWrites: false) { _ in }

    model.rowsMoveLive = true
    bindingOfTheLastBody.wrappedValue.scrollTo(id: Self.rowID)

    #expect(model.binding(holdsWrites: true) { _ in }.wrappedValue.viewID(type: String.self) == nil)
  }

  /// A production change that fails this test: the binding keeps holding
  /// the writes of the scroll view after the rows come to rest
  /// (``ConversationScrollPosition/rowsMoveLive`` returns to `false`), so a
  /// write at rest goes to no note, and the reader of the binding is not
  /// evaluated again (card ^d0c0552).
  @Test func aWriteOfTheScrollViewAfterTheRowsComeToRestGoesToTheNote() {
    let model = ConversationScrollPosition()
    var noted: ScrollPosition?
    let binding = model.binding(holdsWrites: false) { noted = $0 }

    model.rowsMoveLive = true
    model.rowsMoveLive = false
    binding.wrappedValue.scrollTo(id: Self.rowID)

    #expect(noted?.viewID(type: String.self) == Self.rowID)
  }

  /// A production change that fails this test: the model keeps a write of
  /// the scroll view after the rows come to rest as a position of the user,
  /// with no row id, so the list reads an old position (card ^d0c0552).
  @Test func theListReadsTheRowOfAWriteAfterTheRowsComeToRest() {
    let model = ConversationScrollPosition()
    let binding = model.binding(holdsWrites: false) { _ in }

    model.rowsMoveLive = true
    model.rowsMoveLive = false
    binding.wrappedValue.scrollTo(id: Self.rowID)

    #expect(model.value.viewID(type: String.self) == Self.rowID)
  }

  /// A production change that fails this test: a write of the list does not
  /// tell a change, so the scroll view does not get the request.
  @Test func aWriteOfTheListTellsAChange() {
    let model = ConversationScrollPosition()

    let changes = Self.changes(of: model) { $0.value.scrollTo(id: Self.rowID) }

    #expect(changes == 1)
  }

  /// A production change that fails this test: a write of the list of the
  /// position that the model holds tells a change.
  @Test func aWriteOfTheListOfTheEqualPositionTellsNoChange() {
    let model = ConversationScrollPosition()
    model.value.scrollTo(id: Self.rowID)

    let changes = Self.changes(of: model) { $0.value = $0.value }

    #expect(changes == 0)
  }

  /// The number of the changes of the position that the model tells while
  /// `write` runs, to an observer that reads the binding of the model, as
  /// ``ConversationScrollPositionBinding`` does in its body.
  ///
  /// - Parameters:
  ///   - model: The model of the position.
  ///   - write: The write to the model.
  /// - Returns: The number of the changes.
  private static func changes(
    of model: ConversationScrollPosition, during write: (ConversationScrollPosition) -> Void
  ) -> Int {
    let changes = Mutex(0)
    withObservationTracking {
      _ = model.binding { _ in }
    } onChange: {
      changes.withLock { $0 += 1 }
    }
    write(model)
    return changes.withLock { $0 }
  }
}
