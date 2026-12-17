import AgentViewKitTestSupport
import AppKit
import EditorCommands
import EditorCommandsUI
import EditorCore
import EditorSwiftUI
import EditorTestSupport
import SwiftUI
import Testing

@testable import AgentViewKit

/// The values that the select-on-focus tests share.
@MainActor private enum SelectBed {
  /// The text of each field: one row that every field shows whole.
  static let text = "Fix the login bug before the release on Friday"

  /// The UTF-16 offset in ``text`` of a click in the middle of the row.
  static let clickIndex = 21

  /// The UTF-16 offset in ``text`` where a drag starts, and where a Shift-click
  /// test puts its first caret.
  static let dragStart = 8

  /// The UTF-16 offset in ``text`` where a drag ends, and where a Shift-click
  /// extends to.
  static let dragEnd = 33

  /// The text a person types after a click.
  static let typed = "x"

  /// The size of the window of a rename field.
  static let renameSize = CGSize(width: 420, height: 140)

  /// The run loop and render passes that a load of an editor takes to settle.
  static let settlePasses = 4

  /// The ids of the rows of the rename bed, in list order.
  static let ids = ["first", "second"]

  /// The list of the rename bed.
  static let scope = AgentRowListScope(list: FocusSegment(kind: "selectList"), rowKind: "selectRow")

  /// The id of the rename field of the row `id`.
  static func fieldID(_ id: String) -> String { "select-rename-\(id)" }

  /// The range that a person sees selected in `textView`.
  static func selection(in textView: NSTextView?) -> NSRange? {
    textView?.selectedRange()
  }
}

/// When the rename field makes its editor: at its first layout, or on its first focus.
private enum SelectLoading: CaseIterable, Sendable, CustomStringConvertible {
  case loaded
  case resting

  var description: String { self == .loaded ? "loaded" : "resting" }
}

/// The window points of the presses, read from the text view of a loaded twin of a field.
private struct SelectPoints {
  /// The point before the character at ``SelectBed/clickIndex``.
  let click: NSPoint
  /// The point before the character at ``SelectBed/dragStart``.
  let dragStart: NSPoint
  /// The point before the character at ``SelectBed/dragEnd``.
  let dragEnd: NSPoint

  /// Reads the points from the text view of `harness`.
  /// - Parameter harness: A harness whose first editable text view shows ``SelectBed/text``.
  /// - Throws: An issue when the text view is missing or has no caret point for an index.
  init(in harness: HostedViewHarness<some View>) throws {
    let textView = try #require(harness.firstEditableTextView(of: NSTextView.self))
    let row = textView.bounds.minY + (textView.font?.pointSize ?? 0) / 2
    func point(before index: Int) throws -> NSPoint {
      let point = try #require(harness.caretPoint(before: index, in: textView, atY: row))
      return textView.convert(point, to: nil)
    }
    click = try point(before: SelectBed.clickIndex)
    dragStart = try point(before: SelectBed.dragStart)
    dragEnd = try point(before: SelectBed.dragEnd)
  }
}

/// The window of a rename field: an ``AgentRowList`` of two rows with a borderless EditorKit
/// field (`SingleLineField`) in each, as the rename of a session in the sidebar of a host
/// shows it. A resting bed loads each editor on its focus (`editorFieldLoading(.onFocus)`).
@MainActor private struct RenameFieldBed {
  /// The command system of the window.
  let system: CommandSystem

  /// The model of the field of each row, by the id of the row.
  let models: [String: EditorModel]

  /// The harness that shows the window.
  let harness: HostedViewHarness<AnyView>

  /// Mounts the list and waits for the beacons of its rows.
  /// - Parameter loading: When each field makes its editor.
  init(_ loading: SelectLoading) async throws {
    let system = CommandSystem()
    let models = Dictionary(uniqueKeysWithValues: SelectBed.ids.map { ($0, EditorModel(SelectBed.text)) })
    self.system = system
    self.models = models
    let list = AgentRowList(SelectBed.ids, id: \.self, scope: SelectBed.scope) { _ in
    } row: { id in
      SingleLineField(model: models[id] ?? EditorModel(id), id: SelectBed.fieldID(id))
        .editorTextAccessibilityIdentifier(SelectBed.fieldID(id))
    }
    let content: AnyView =
      switch loading {
      case .loaded: AnyView(list)
      case .resting: AnyView(list.editorFieldLoading(.onFocus))
      }
    harness = try await CommandWindow(
      system: system, size: SelectBed.renameSize,
      beacons: SelectBed.ids.map { SelectBed.scope.path(ofRow: $0) }
    ) { content }.harness
    await harness.orderInAndSettle()
  }

  /// The model of the field that the tests press, the first row.
  var model: EditorModel { models[SelectBed.ids[0]] ?? EditorModel("") }

  /// The editor path of the field that the tests press.
  var editorPath: FocusPath {
    SelectBed.scope.path(ofRow: SelectBed.ids[0]).appending(
      .editor(id: SelectBed.fieldID(SelectBed.ids[0])))
  }

  /// The text view of the field once its editor is loaded.
  var textView: NSTextView? { harness.firstEditableTextView(of: NSTextView.self) }

  /// The UTF-16 selection of the field, read from its text view, or `nil` while it shows
  /// its picture.
  var selection: NSRange? { SelectBed.selection(in: textView) }

  /// Mounts the bed in a loaded twin, and reads the window points of its presses.
  static func points() async throws -> SelectPoints {
    let twin = try await RenameFieldBed(.loaded)
    defer { twin.harness.close() }
    return try SelectPoints(in: twin.harness)
  }

  /// Gives the field the focus as a rename command or a Tab does: a focus request at its
  /// path, with no click.
  func focusWithoutClick() async throws {
    harness.window.makeKeyAndOrderFront(nil)
    await harness.settle(passes: SelectBed.settlePasses)
    try #require(system.geometry.requestFocus(at: editorPath))
    await harness.settle(passes: SelectBed.settlePasses)
  }
}

/// The select-on-focus rule of EditorKit (`SelectionOnFocus.swift`, style.md, "A field's
/// selection on focus") in the fields of the kit: a click puts the caret where the click was, a
/// drag selects from the press to the release, a Shift-click extends the selection, and a focus
/// that no click gave (a rename command, a Tab) selects all of a one-line field and never of a
/// field of many lines.
///
/// Each gesture goes through the event queue of the application as a person's press comes
/// (`HostedViewHarness.sendClick`, `sendDrag`). The rename field runs both loaded and resting
/// (`editorFieldLoading(.onFocus)`): a person must see no difference between them.
@Suite(.serialized, .hostedSerially) @MainActor struct SelectOnFocusHostedTests {
  // MARK: - Session rename field

  /// A production change that fails this test: the editor that a click loads selects all of the
  /// name, or puts the caret at its end, so the click does not place the caret.
  @Test("one click in the rename field puts the caret where the click was", arguments: SelectLoading.allCases)
  fileprivate func oneClickInTheRenameFieldPlacesTheCaret(_ loading: SelectLoading) async throws {
    let points = try await RenameFieldBed.points()
    let bed = try await RenameFieldBed(loading)
    defer { bed.harness.close() }

    try await bed.harness.sendClick(atWindowPoint: points.click)
    await bed.harness.settle(passes: SelectBed.settlePasses)

    #expect(bed.selection == NSRange(location: SelectBed.clickIndex, length: 0), "\(loading)")
    #expect(bed.textView.map { bed.harness.window.firstResponder === $0 } == true, "\(loading)")
  }

  /// A production change that fails this test: the first key after a click on the picture goes
  /// nowhere, or replaces the name.
  @Test("a key typed after one click in the rename field goes in at the click", arguments: SelectLoading.allCases)
  fileprivate func aKeyAfterOneClickInTheRenameFieldTypesAtTheClick(_ loading: SelectLoading) async throws {
    let points = try await RenameFieldBed.points()
    let bed = try await RenameFieldBed(loading)
    defer { bed.harness.close() }

    try await bed.harness.sendClick(atWindowPoint: points.click)
    bed.harness.type(SelectBed.typed)
    await bed.harness.settle(passes: SelectBed.settlePasses)

    let utf16 = Array(SelectBed.text.utf16)
    let expected =
      String(decoding: utf16[..<SelectBed.clickIndex], as: UTF16.self) + SelectBed.typed
      + String(decoding: utf16[SelectBed.clickIndex...], as: UTF16.self)
    #expect(bed.model.text == expected, "\(loading)")
  }

  /// A production change that fails this test: the picture takes the press and the editor never
  /// sees the drag, so a drag that starts in the rename field selects nothing.
  @Test("a drag in the rename field selects from the press to the release", arguments: SelectLoading.allCases)
  fileprivate func aDragInTheRenameFieldSelects(_ loading: SelectLoading) async throws {
    let points = try await RenameFieldBed.points()
    let bed = try await RenameFieldBed(loading)
    defer { bed.harness.close() }

    try await bed.harness.sendDrag(from: points.dragStart, to: points.dragEnd)
    await bed.harness.settle(passes: SelectBed.settlePasses)

    #expect(
      bed.selection
        == NSRange(location: SelectBed.dragStart, length: SelectBed.dragEnd - SelectBed.dragStart),
      "\(loading)")
  }

  /// A production change that fails this test: a Shift-click after a click places a new caret
  /// in place of extending the selection from the first one.
  @Test("a Shift-click in the rename field extends the selection from the caret", arguments: SelectLoading.allCases)
  fileprivate func aShiftClickInTheRenameFieldExtends(_ loading: SelectLoading) async throws {
    let points = try await RenameFieldBed.points()
    let bed = try await RenameFieldBed(loading)
    defer { bed.harness.close() }

    try await bed.harness.sendClick(atWindowPoint: points.dragStart)
    await bed.harness.settle(passes: SelectBed.settlePasses)
    try await bed.harness.sendClick(atWindowPoint: points.dragEnd, modifiers: .shift)
    await bed.harness.settle(passes: SelectBed.settlePasses)

    #expect(
      bed.selection
        == NSRange(location: SelectBed.dragStart, length: SelectBed.dragEnd - SelectBed.dragStart),
      "\(loading)")
  }

  /// A production change that fails this test: a Shift-click on the picture, the first press
  /// that touches the field, places a caret, or extends from another end than the one of the
  /// selection the field has, as a Shift-click in a text view does.
  @Test("a Shift-click on the resting rename field extends the selection the field has")
  func aShiftClickOnTheRestingRenameFieldExtendsItsSelection() async throws {
    let points = try await RenameFieldBed.points()
    let bed = try await RenameFieldBed(.resting)
    defer { bed.harness.close() }
    let range = bed.model.selection.primary.range
    let start = range.lowerBound.utf8Offset
    #expect(range.isEmpty, "A new field holds a caret.")

    try await bed.harness.sendClick(atWindowPoint: points.dragEnd, modifiers: .shift)
    await bed.harness.settle(passes: SelectBed.settlePasses)

    let lower = min(start, SelectBed.dragEnd)
    let upper = max(start, SelectBed.dragEnd)
    #expect(bed.selection == NSRange(location: lower, length: upper - lower))
  }

  /// The rule of EditorKit for a focus that no click gave: a one-line field selects all its
  /// text, so the first key replaces the name. A production change that fails this test: the
  /// rename field takes the focus with a caret, or with a selection of part of its name.
  @Test("a focus that no click gave selects the whole name", arguments: SelectLoading.allCases)
  fileprivate func aFocusWithNoClickSelectsTheWholeName(_ loading: SelectLoading) async throws {
    let bed = try await RenameFieldBed(loading)
    defer { bed.harness.close() }

    try await bed.focusWithoutClick()

    #expect(bed.selection == NSRange(location: 0, length: SelectBed.text.utf16.count), "\(loading)")
  }

  /// A production change that fails this test: a click selects all, as the keyboard focus does,
  /// so a click into a name ends with the whole name selected.
  @Test("a click in the rename field after a focus with no click leaves a caret, not the name selected", arguments: SelectLoading.allCases)
  fileprivate func aClickAfterAKeyboardFocusPlacesTheCaret(_ loading: SelectLoading) async throws {
    let points = try await RenameFieldBed.points()
    let bed = try await RenameFieldBed(loading)
    defer { bed.harness.close() }
    try await bed.focusWithoutClick()

    try await bed.harness.sendClick(atWindowPoint: points.click)
    await bed.harness.settle(passes: SelectBed.settlePasses)

    // Known finding (editorkit-93): the click does not reach the focused editor. The first
    // responder becomes the beacon of a scope, and the name stays selected. A second click
    // after a click works (`aSecondClickMovesTheCaret`). Remove this wrapper when it is fixed.
    withKnownIssue("A click in a field focused by a focus request moves the focus off the field") {
      #expect(bed.selection == NSRange(location: SelectBed.clickIndex, length: 0))
    }
  }

  /// A production change that fails this test: a second click in the field that a first click
  /// focused leaves the focus on the row, so the caret does not move.
  @Test("a second click in the rename field moves the caret", arguments: SelectLoading.allCases)
  fileprivate func aSecondClickMovesTheCaret(_ loading: SelectLoading) async throws {
    let points = try await RenameFieldBed.points()
    let bed = try await RenameFieldBed(loading)
    defer { bed.harness.close() }
    try await bed.harness.sendClick(atWindowPoint: points.dragStart)
    await bed.harness.settle(passes: SelectBed.settlePasses)

    try await bed.harness.sendClick(atWindowPoint: points.dragEnd)
    await bed.harness.settle(passes: SelectBed.settlePasses)

    #expect(
      bed.selection == NSRange(location: SelectBed.dragEnd, length: 0),
      "\(loading): selection \(String(describing: bed.selection)), first responder \(String(describing: bed.harness.window.firstResponder))")
  }

  // MARK: - Composer

  /// The composer (the prompt editor of ``PromptInputView``) in a window, with the draft
  /// ``SelectBed/text``.
  private func mountComposer() async -> (HostedViewHarness<PromptInputHost>, SelectPoints?) {
    let draft = PromptInputHostedTestModel(text: SelectBed.text)
    let harness = HostedViewHarness(
      PromptInputHost(model: draft), size: EditorKitPromptEditorHostedTests.composerSize)
    await harness.orderInAndSettle()
    await harness.settle(passes: SelectBed.settlePasses)
    return (harness, try? SelectPoints(in: harness))
  }

  /// A production change that fails this test: a click in the composer selects all of the
  /// draft, or leaves the caret where the draft put it.
  @Test func oneClickInTheComposerPlacesTheCaret() async throws {
    let (harness, found) = await mountComposer()
    defer { harness.close() }
    let points = try #require(found)

    try await harness.sendClick(atWindowPoint: points.click)
    await harness.settle(passes: SelectBed.settlePasses)

    let textView = harness.firstEditableTextView(of: NSTextView.self)
    #expect(SelectBed.selection(in: textView) == NSRange(location: SelectBed.clickIndex, length: 0))
    #expect(textView.map { harness.window.firstResponder === $0 } == true)
  }

  /// A production change that fails this test: a drag in the composer selects nothing, or the
  /// press and the release take another end.
  @Test func aDragInTheComposerSelects() async throws {
    let (harness, found) = await mountComposer()
    defer { harness.close() }
    let points = try #require(found)

    try await harness.sendDrag(from: points.dragStart, to: points.dragEnd)
    await harness.settle(passes: SelectBed.settlePasses)

    #expect(
      SelectBed.selection(in: harness.firstEditableTextView(of: NSTextView.self))
        == NSRange(location: SelectBed.dragStart, length: SelectBed.dragEnd - SelectBed.dragStart))
  }

  /// A production change that fails this test: a Shift-click in the composer places a caret in
  /// place of extending the selection.
  @Test func aShiftClickInTheComposerExtendsTheSelection() async throws {
    let (harness, found) = await mountComposer()
    defer { harness.close() }
    let points = try #require(found)

    try await harness.sendClick(atWindowPoint: points.dragStart)
    await harness.settle(passes: SelectBed.settlePasses)
    try await harness.sendClick(atWindowPoint: points.dragEnd, modifiers: .shift)
    await harness.settle(passes: SelectBed.settlePasses)

    #expect(
      SelectBed.selection(in: harness.firstEditableTextView(of: NSTextView.self))
        == NSRange(location: SelectBed.dragStart, length: SelectBed.dragEnd - SelectBed.dragStart))
  }

  /// The rule of EditorKit: a field of many lines never selects all on focus. A production
  /// change that fails this test: the composer takes the focus with the whole draft selected,
  /// so the first key replaces the draft.
  @Test func aFocusThatNoClickGaveNeverSelectsTheWholeDraft() async throws {
    let (harness, _) = await mountComposer()
    defer { harness.close() }

    try #require(harness.focusFirstEditableTextView(of: NSTextView.self))
    await harness.settle(passes: SelectBed.settlePasses)

    let selection = try #require(
      SelectBed.selection(in: harness.firstEditableTextView(of: NSTextView.self)))
    #expect(selection.length == 0, "The composer selected \(selection) of its draft.")
  }

  // MARK: - Inspector fields

  /// The fields of the inspectors of the kit are read-only values, labels, chips and previews:
  /// no field is a text editor, so a click on one has no caret to place. A production change
  /// that fails this test: a field of an inspector of the kit becomes editable, and a click
  /// makes a text view for it.
  @Test func aClickOnAnInspectorFieldMakesNoEditor() async throws {
    let session = PreviewFixtures.configuredSession
    let harness = ClientModelInspectionHostedTests.mount(session, labels: .visible)
    defer { harness.close() }
    let row = ClientModelInspectionHostedTests.row(of: session, group: "session", field: "id")
    #expect(harness.firstEditableTextView(of: NSTextView.self) == nil)

    try await harness.sendClick(identifier: row)
    await harness.settle(passes: SelectBed.settlePasses)

    #expect(harness.firstEditableTextView(of: NSTextView.self) == nil)
  }
}
