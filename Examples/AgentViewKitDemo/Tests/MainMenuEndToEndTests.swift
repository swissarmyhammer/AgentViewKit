import XCTest

/// The end-to-end tests of the agent commands in the main menu bar of the
/// demo app.
///
/// The app mirrors the registry of its one `CommandSystem` into the menu bar
/// with EditorKit `EditorMenuCommands`, so the menu bar shows the agent
/// commands of the scope that has the focus. Each test starts the app on the
/// Gallery tab and opens the scripted session `gallery-permission`, whose
/// agent message stands above a waiting permission request. The test gives
/// the focus to the message or to the card of the request, then opens a menu
/// of the menu bar, as the user does, and reads its rows.
///
/// The titles are the English titles of the kit verbs and of the system Edit
/// menu. This test bundle does not link the kit, so it writes them as text.
///
/// The XCUIAutomation API is main-actor isolated, so the class is too.
@MainActor
final class MainMenuEndToEndTests: XCTestCase {
  /// The identifier of the text of an answer (`ResponseView.textIdentifier`).
  private static let responseText = "response-text"

  /// The identifier of the title of a permission request card
  /// (`PermissionView.titleIdentifier`).
  private static let permissionTitle = "permission-title"

  /// The identifier of the focus probe of the demo (`FocusProbe.identifier`).
  private static let focusProbe = "focus-probe"

  /// The normalized offset of the middle of an element, for a click.
  private static let middle = CGVector(dx: 0.5, dy: 0.5)

  /// The title of the system Edit menu.
  private static let editMenu = "Edit"

  /// The title of the system Copy row of the Edit menu.
  private static let copyRow = "Copy"

  /// The title of the Session menu of the agent commands (`MenuPath.session`).
  private static let sessionMenu = "Session"

  /// The title of the Copy Message row (`AgentCommandVerb.copyMessage`).
  private static let copyMessageRow = "Copy Message"

  /// The title of the Approve Request row (`AgentCommandVerb.approvePending`).
  private static let approveRow = "Approve Request"

  /// The title of the Reject Request row (`AgentCommandVerb.rejectPending`).
  private static let rejectRow = "Reject Request"

  /// The app under test. XCTest makes one test instance for each test
  /// method, so each test has its own app.
  private let app = XCUIApplication()

  override func setUp() async throws {
    try await super.setUp()
    continueAfterFailure = false
    try app.launch(arguments: DemoTestValues.galleryLaunchArguments)
  }

  override func tearDown() async throws {
    try app.terminateAndRemoveTheTemporaryRoot()
    try await super.tearDown()
  }

  /// Opens a top-level menu of the menu bar.
  ///
  /// - Parameter title: The title of the menu.
  /// - Returns: The rows of the open menu.
  private func openMenu(_ title: String) -> XCUIElementQuery {
    let menuBarItem = app.menuBars.menuBarItems[title]
    // The click waits for the app to idle, which is slow on a loaded Mac; the
    // watch reports on the app when the wait is long (`IdleDiagnostic`).
    IdleDiagnostic.watch("Click \(title) menu") {
      XCTAssertTrue(menuBarItem.appears(), "The menu bar has no \(title) menu.")
      menuBarItem.click()
    }
    return menuBarItem.menus.firstMatch.menuItems
  }

  /// The position of the row titled `title` among the rows of a menu.
  ///
  /// - Parameters:
  ///   - title: The title of the row.
  ///   - titles: The titles of the rows of an open menu.
  /// - Returns: The index of the first row with that title.
  /// - Throws: An `XCTUnwrap` failure when no row has the title.
  private func position(of title: String, in titles: [String]) throws -> Int {
    try XCTUnwrap(titles.firstIndex(of: title), "The menu has no \(title) row. Its rows: \(titles)")
  }

  func testTheEditMenuShowsCopyMessageEnabledAfterCopyForTheFocusedMessage() throws {
    app.openThePermissionSession()
    // A click on the text of the message makes the EditorKit text view the
    // first responder, which stands in the scope of the message row.
    app.element(DemoTestValues.permissionAgentMessageRow).element(Self.responseText).click()

    let rows = openMenu(Self.editMenu)

    let copyMessage = rows[Self.copyMessageRow]
    XCTAssertTrue(copyMessage.exists, "The Edit menu has no Copy Message row.")
    XCTAssertTrue(copyMessage.isEnabled, "Copy Message is disabled while a message has the focus.")
    // One read of the rows: each read asks the app for every row of the menu.
    let titles = rows.allElementsBoundByIndex.map(\.title)
    XCTAssertGreaterThan(
      try position(of: Self.copyMessageRow, in: titles), try position(of: Self.copyRow, in: titles),
      "Copy Message is not below Copy.")
  }

  func testTheSessionMenuShowsApproveAndRejectEnabledWhileARequestWaits() throws {
    app.openThePermissionSession()
    // A click on the card gives the focus to the card, which stands in the
    // scope of the request. XCUITest reports no element of the floating
    // controls of the thread as hittable, so the click goes to the point at
    // the middle of the title of the card.
    app.element(DemoTestValues.permissionCard).element(Self.permissionTitle).coordinate(withNormalizedOffset: Self.middle)
      .click()

    // The probe tells what the real window holds: the first responder, the
    // focused command path and the views under the click. Read it at once and
    // again a second later, to tell a wrong path from a path that arrives late.
    let probe = app.element(Self.focusProbe)
    let atOnce = probeValue(probe)
    var readings = "right after the click: \(atOnce)"
    print("lane31 probe \(readings)")

    var rows = openMenu(Self.sessionMenu)
    var approve = rows[Self.approveRow]
    if !approve.exists {
      // Diagnostic: close the menu, wait a second, then read the menu again.
      app.typeKey(.escape, modifierFlags: [])
      Thread.sleep(forTimeInterval: 1)
      readings += "; one second later: \(probeValue(probe))"
      rows = openMenu(Self.sessionMenu)
      approve = rows[Self.approveRow]
      readings += "; Approve Request in the menu one second later: \(approve.exists)"
    }
    print("lane31 probe \(readings)")
    XCTContext.runActivity(named: "Focus probe") { activity in
      let attachment = XCTAttachment(string: readings)
      attachment.lifetime = .keepAlways
      activity.add(attachment)
    }

    for title in [Self.approveRow, Self.rejectRow] {
      let row = rows[title]
      XCTAssertTrue(row.exists, "The Session menu has no \(title) row. Focus probe: \(readings)")
      XCTAssertTrue(row.isEnabled, "\(title) is disabled while a request waits. Focus probe: \(readings)")
    }
  }

  /// The value of the focus probe of the demo app.
  private func probeValue(_ probe: XCUIElement) -> String {
    guard probe.waitForExistence(timeout: DemoTestValues.elementTimeout) else { return "no focus-probe element" }
    // The probe puts its text in the label: an empty element reports no value.
    return probe.label
  }
}
