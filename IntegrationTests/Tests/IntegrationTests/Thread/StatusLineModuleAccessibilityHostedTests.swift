#if DEBUG
  @testable import AgentViewKit
  import AgentViewKitTestSupport
  import AppKit
  import EditorCommands
  import EditorCommandsUI
  import EditorTestSupport
  import SwiftUI
  import Testing

  /// Tests that the modules of the status line of a root session are button
  /// elements, and that the glass of the header is one container element
  /// (^y43c2hw).
  ///
  /// A root session has no crumbs. VoiceOver presses a module through its
  /// element, and a UI test of the host, such as TestudoApp, reads the frame
  /// of each module and of the glass, so that it can find a point of the
  /// glass that is not on a control. Each test mounts a
  /// ``ThreadStatusHeader`` of a root session with a working folder, and
  /// reads the accessibility tree of the window.
  @Suite(.serialized, .hostedSerially) @MainActor struct StatusLineModuleAccessibilityHostedTests {
    /// The size of the window.
    static let size = CGSize(width: 640, height: 120)

    /// Mounts the header of a root session, whose status line action records
    /// each module in `log`.
    ///
    /// - Parameters:
    ///   - log: The log of the action.
    ///   - folder: The working folder of the session.
    ///   - definition: The status line definition.
    /// - Returns: The harness, after one render pass.
    static func mountHeader(
      log: StatusLineActionLog = StatusLineActionLog(), folder: String = StatusLineModuleFixtures.cwd,
      definition: StatusLineDefinition = StatusLines.defaultDefinition
    ) -> HostedViewHarness<some View> {
      let harness = HostedViewHarness(size: size) {
        StatusLineModuleFixtures.header(folder: folder, log: log, definition: definition)
          .transaction { $0.disablesAnimations = true }
      }
      harness.render()
      return harness
    }

    /// Mounts the header of a root session with the short working folder,
    /// whose line shows only the `directory` module.
    ///
    /// - Returns: The harness, after one render pass.
    /// - Throws: An error when the format of the definition does not parse.
    static func mountDirectoryOnlyHeader() throws -> HostedViewHarness<some View> {
      mountHeader(
        folder: StatusLineModuleFixtures.shortCwd, definition: try StatusLineModuleFixtures.directoryOnlyDefinition)
    }

    /// A production change that fails this test: the line of a root session
    /// is one element with no child again, so the module has no element.
    @Test func theDirectoryModuleIsAButtonInsideTheLine() {
      let harness = Self.mountHeader()
      defer { harness.close() }

      let roles = harness.elements(under: StatusLineView.identifier)
        .filter { $0.identifier == StatusLineModuleFixtures.directoryIdentifier }.map(\.role)

      #expect(roles == [NSAccessibility.Role.button.rawValue])
    }

    /// A production change that fails this test: the module has no
    /// accessibility action, so a press runs no host command.
    @Test func aPressOfTheDirectoryModuleRunsItsActionOneTime() throws {
      let log = StatusLineActionLog()
      let harness = Self.mountHeader(log: log)
      defer { harness.close() }

      try harness.perform(.press, on: StatusLineModuleFixtures.directoryIdentifier)

      #expect(log.modules == [.directory])
    }

    /// A production change that fails this test: the module runs its action
    /// on a tap only, and binds no Press command (`control.press`) at a scope
    /// of its own, so the palette and the keys of a focused module run
    /// nothing (card ^r35tfdm). The directory module is a path chip with its
    /// own scope, so the test takes the session module.
    @Test func thePressCommandOfAModuleRunsItsActionOneTime() {
      let log = StatusLineActionLog()
      let system = CommandSystem()
      let harness = Self.mountLine(
        input: StatusLineModuleFixtures.input(folder: StatusLineModuleFixtures.cwd),
        definition: StatusLines.defaultDefinition, log: log, system: system)
      defer { harness.close() }

      let pressed = system.registry.perform(.press, at: Self.pressPath(of: .session))

      #expect(pressed)
      #expect(log.modules == [.session])
    }

    /// A production change that fails this test: the caption of the button
    /// of a module is the text of the module again, so two modules that show
    /// the same text share one scope path, and a click on one module runs the
    /// action of the other (card ^r35tfdm).
    @Test func aClickOnEachOfTwoModulesWithTheSameTextRunsOnlyItsOwnAction() throws {
      let log = StatusLineActionLog()
      let input = StatusLineInput(
        cwd: StatusLineModuleFixtures.cwd,
        sessionTitle: Self.sharedText, agentName: Self.sharedText)
      var definition = StatusLines.defaultDefinition
      definition.format = try StatusLineFormat(parsing: "$session $agent")
      let texts = StatusLineRenderer.render(definition, input: input).pieces
        .filter { $0.module != nil }.map(\.plainText)
      try #require(texts == [Self.sharedText, Self.sharedText])
      let harness = Self.mountLine(input: input, definition: definition, log: log, system: CommandSystem())
      defer { harness.close() }

      try harness.perform(.press, on: StatusLineView.identifier(for: .agent))
      try harness.perform(.press, on: StatusLineView.identifier(for: .session))

      #expect(log.modules == [.agent, .session])
    }

    /// The text that both modules of
    /// ``aClickOnEachOfTwoModulesWithTheSameTextRunsOnlyItsOwnAction()``
    /// show.
    static let sharedText = "main"

    /// The scope that holds the line of ``mountLine(input:definition:log:system:)``.
    static let lineScope = FocusSegment(kind: "statusLineHost")

    /// Mounts a line of a root session, with no crumbs, in ``lineScope`` of
    /// `system`, whose status line action records each module in `log`.
    ///
    /// - Parameters:
    ///   - input: The data of the line.
    ///   - definition: The status line definition.
    ///   - log: The log of the action.
    ///   - system: The command system of the line.
    /// - Returns: The harness, after one render pass.
    static func mountLine(
      input: StatusLineInput, definition: StatusLineDefinition, log: StatusLineActionLog, system: CommandSystem
    ) -> HostedViewHarness<some View> {
      let harness = HostedViewHarness(size: size) {
        StatusLineContent(input: input, definition: definition, path: [], rootTitle: nil, select: { _ in })
          .statusLineActions { module, _ in log.record(module) }
          .commandScope(segment: lineScope)
          .commandSystem(system)
      }
      harness.render()
      return harness
    }

    /// The scope path of the button of `module` in the line of
    /// ``mountLine(input:definition:log:system:)``.
    ///
    /// - Parameter module: The module.
    /// - Returns: The path of the scope of its button.
    static func pressPath(of module: StatusLineModuleID) -> FocusPath {
      FocusPath([lineScope, .pressButton(title: module.localizedName)])
    }

    /// A production change that fails this test: the glass of the header has
    /// no element, or its frame does not hold the line.
    @Test func theFrameOfTheHeaderHoldsTheFrameOfTheLine() throws {
      let harness = Self.mountHeader()
      defer { harness.close() }

      let header = try #require(harness.frame(identifier: ThreadStatusHeader.identifier))
      let line = try #require(harness.frame(identifier: StatusLineView.identifier))

      #expect(header.contains(line), "header \(header), line \(line)")
    }

    /// A production change that fails this test: an accessibility shape on
    /// the line goes to the one module of the line, so the module has the
    /// frame of the line, where a tap does nothing.
    @Test func theOneModuleOfALineIsNarrowerThanTheLine() throws {
      let harness = try Self.mountDirectoryOnlyHeader()
      defer { harness.close() }

      let line = try #require(harness.frame(identifier: StatusLineView.identifier))
      let module = try #require(harness.frame(identifier: StatusLineModuleFixtures.directoryIdentifier))

      #expect(module.width > 0 && module.width < line.width, "line \(line), module \(module)")
    }

    /// The directory module is the one path chip of the folder: with room it
    /// shows the name, the whole path is its value, its label is the name, and
    /// no text beside it holds the path.
    @Test func theDirectoryModuleIsTheOnePathChipWithRoomForItsName() throws {
      let harness = Self.mountHeader()
      defer { harness.close() }

      let chip = try #require(harness.element(identifier: StatusLineModuleFixtures.directoryIdentifier))
      let frame = try #require(harness.frame(identifier: StatusLineModuleFixtures.directoryIdentifier))

      #expect(chip.value == StatusLineModuleFixtures.cwd)
      #expect(chip.label?.hasPrefix("Kit") == true)
      #expect(frame.width > frame.height, "the chip shows its name: \(frame)")
      let freeText = harness.accessibilityElements().filter {
        $0.role == "AXStaticText" && [$0.label, $0.value].contains { $0?.contains(StatusLineModuleFixtures.cwd) == true }
      }
      #expect(freeText.isEmpty)
    }

    /// With no room for the name the chip is the symbol alone, and the whole
    /// path stays its value.
    @Test func theDirectoryModuleIsTheSymbolAloneWithNoRoomForItsName() throws {
      let harness = HostedViewHarness(size: CGSize(width: Self.narrowWidth, height: 120)) {
        StatusLineModuleFixtures.header(folder: StatusLineModuleFixtures.cwd).transaction { $0.disablesAnimations = true }
      }
      defer { harness.close() }
      harness.render()

      let chip = try #require(harness.element(identifier: StatusLineModuleFixtures.directoryIdentifier))
      let frame = try #require(harness.frame(identifier: StatusLineModuleFixtures.directoryIdentifier))

      #expect(chip.value == StatusLineModuleFixtures.cwd)
      #expect(frame.width <= frame.height + 1, "the symbol alone: \(frame)")
    }

    /// The width of a header with no room for the name of the folder, in
    /// points.
    static let narrowWidth: CGFloat = 72

    /// A production change that fails this test: the line loses its label or
    /// its value, so VoiceOver does not read the text of the line or the
    /// full path of the folder.
    ///
    /// The line is an `.accessibilityElement(children: .contain)` container.
    /// SwiftUI puts the value of a container in its value description alone,
    /// and VoiceOver reads it from there. Thus the test reads only that field,
    /// as the unit test `StatusLineModuleAccessibilityTests` does.
    @Test func theLineKeepsItsLabelAndItsValue() throws {
      let harness = Self.mountHeader()
      defer { harness.close() }

      let line = try #require(harness.element(identifier: StatusLineView.identifier))

      #expect(line.label?.contains(StatusLineModuleFixtures.sessionTitle) == true)
      #expect(line.valueDescription == StatusLineModuleFixtures.cwd)
    }
  }
#endif
