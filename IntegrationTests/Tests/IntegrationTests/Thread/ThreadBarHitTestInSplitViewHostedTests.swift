#if DEBUG
  @testable import AgentViewKit
  import AgentViewKitTestSupport
  import AppKit
  import EditorCommands
  @testable import EditorCommandsUI
  import EditorTestSupport
  import FoundationModelsACPClient
  import SwiftUI
  import Testing

  /// A thread with a composer in the detail column of a
  /// `NavigationSplitView`, as the ACP tab of the demo app shows it.
  ///
  /// With `hasHostScope`, the host puts the column in the agent command scope
  /// of the session, so the thread view makes no scope of its own.
  struct SplitViewThreadHost: View {
    /// The session model of the thread.
    let session: SessionModel

    /// The command system of the window.
    let system: CommandSystem

    /// Whether the host applies the agent command scope around the thread.
    let hasHostScope: Bool

    /// The text of the composer.
    @State private var draft = AttributedString()

    var body: some View {
      NavigationSplitView {
        List { Text(verbatim: "Session") }
      } detail: {
        VStack(spacing: 0) {
          AgentThreadView(session: session, connection: nil) {
            PromptInputView(text: $draft) {}
          }
          .conversationEmptyState(title: "Welcome", markdown: "Ask about the **code**.")
        }
        .modifier(SplitViewThreadHostScope(session: session, isApplied: hasHostScope))
      }
      .commandSystem(system)
      .environment(\.appearsActive, true)
      .transaction { $0.disablesAnimations = true }
    }
  }

  /// The agent command scope of a host around its content, or no scope.
  struct SplitViewThreadHostScope: ViewModifier {
    /// The session model of the scope.
    let session: SessionModel

    /// Whether the scope is applied.
    let isApplied: Bool

    func body(content: Content) -> some View {
      if isApplied {
        content.agentCommandScope(session: session)
      } else {
        content
      }
    }
  }

  /// Tests for the accessibility hit test of another process at the composer
  /// editor of a thread in the detail column of a `NavigationSplitView`.
  ///
  /// VoiceOver with the pointer, Hover Text, Voice Control and XCUI ask the
  /// app for the element under a point. For such a request the window asks
  /// the hosting view of the column, SwiftUI answers the scroll area of the
  /// list under the bottom bar, and EditorKit corrects the answer to the
  /// element of the later layer there (`AccessibilityHitTestCorrection`). The
  /// correction reads the layers from the children of a SwiftUI container, so
  /// the list and the bars of a thread must be the children of one. A call of
  /// `NSWindow.accessibilityHitTest(_:)` inside the process takes another
  /// path and found the editor while XCUI could not (CI run 49537573597), so
  /// each test here asks the hosting view of the column, as the window does
  /// for the other process.
  @Suite(.serialized, .hostedSerially) @MainActor struct ThreadBarHitTestInSplitViewHostedTests {
    /// The size of a window that shows the sidebar and the thread whole.
    static let windowSize = CGSize(width: 1100, height: 700)

    /// The start of the type name of a SwiftUI hosting view.
    static let hostingViewPrefix = "NSHostingView"

    /// The selector that an accessibility node answers its parent through.
    static let parentSelector = "accessibilityParent"

    /// The selector that an accessibility node answers its children through.
    static let childrenSelector = "accessibilityChildren"

    /// A thread in a split view, and the text view of its composer editor.
    struct Shown {
      /// The harness that shows the split view.
      let harness: HostedViewHarness<SplitViewThreadHost>

      /// The text view of the composer editor.
      let editor: NSView

      /// The center of the editor on the screen.
      var editorCenter: CGPoint {
        let frame = editor.accessibilityFrame()
        return CGPoint(x: frame.midX, y: frame.midY)
      }
    }

    /// Shows a thread with no message in a split view.
    ///
    /// - Parameter hasHostScope: Whether the host applies the agent command
    ///   scope around the thread.
    /// - Returns: The shown thread.
    /// - Throws: An issue when the window shows no composer editor.
    static func show(hasHostScope: Bool) async throws -> Shown {
      let harness = HostedViewHarness(
        SplitViewThreadHost(
          session: .preview(), system: CommandSystem(), hasHostScope: hasHostScope),
        size: windowSize, styleMask: [.titled, .closable, .resizable, .fullSizeContentView])
      await harness.settle(passes: 3)
      guard
        let editor = views(
          withAccessibilityIdentifier: EditorKitPromptEditor.identifier, in: harness.hostingView
        ).first
      else {
        harness.close()
        throw ShowError.noEditor
      }
      return Shown(harness: harness, editor: editor)
    }

    /// Why ``show(hasHostScope:)`` shows no thread.
    enum ShowError: Error {
      /// The window shows no composer editor.
      case noEditor
    }

    /// The hosting view of the detail column: the nearest SwiftUI hosting
    /// view above `view`.
    ///
    /// - Parameter view: A view in the column.
    /// - Returns: The hosting view, or `nil` when `view` is in none.
    static func columnHostingView(of view: NSView) -> NSView? {
      var ancestor = view.superview
      while let candidate = ancestor {
        if String(describing: type(of: candidate)).hasPrefix(hostingViewPrefix) { return candidate }
        ancestor = candidate.superview
      }
      return nil
    }

    /// The accessibility parent of `node`.
    ///
    /// - Parameter node: An accessibility node.
    /// - Returns: The parent, or `nil` when the node answers none.
    static func parent(of node: NSObject) -> NSObject? {
      let selector = NSSelectorFromString(parentSelector)
      guard node.responds(to: selector) else { return nil }
      return node.perform(selector)?.takeUnretainedValue() as? NSObject
    }

    /// The accessibility children of `node`, in tree order.
    ///
    /// - Parameter node: An accessibility node.
    /// - Returns: The children, or an empty array when the node answers none.
    static func children(of node: NSObject) -> [NSObject] {
      let selector = NSSelectorFromString(childrenSelector)
      guard node.responds(to: selector) else { return [] }
      return node.perform(selector)?.takeUnretainedValue() as? [NSObject] ?? []
    }

    /// What a failed expectation says about `node`.
    ///
    /// - Parameter node: An accessibility node, or `nil`.
    /// - Returns: The type, the role, the identifier and the label of the node.
    static func description(of node: NSObject?) -> String {
      guard let node else { return "no element" }
      return [
        String(describing: type(of: node)), accessibilityRole(of: node) ?? "no role",
        accessibilityIdentifier(of: node) ?? "no identifier",
        accessibilityLabel(of: node) ?? "no label",
      ].joined(separator: ", ")
    }

    /// The hit test that the window makes for another process at the center
    /// of the composer editor answers the text view of the editor, with and
    /// without an agent command scope of the host around the thread.
    @Test(arguments: [true, false])
    func theHitTestOfAnotherProcessAtTheComposerEditorAnswersItsTextView(hasHostScope: Bool)
      async throws
    {
      let shown = try await Self.show(hasHostScope: hasHostScope)
      defer { shown.harness.close() }
      let column = try #require(Self.columnHostingView(of: shown.editor))
      let point = shown.editorCenter

      let answer = AccessibilityHitTestCorrection.element(
        correcting: column.accessibilityHitTest(point) as AnyObject?, at: point)

      #expect(answer === shown.editor, "\(Self.description(of: answer as? NSObject))")
    }

    /// The list and the floating controls of a thread are children of one
    /// SwiftUI accessibility container, the list first, so that the
    /// correction of EditorKit reads the bar as the layer over the list.
    @Test(arguments: [true, false])
    func theListAndTheFloatingControlsAreLayersOfOneContainer(hasHostScope: Bool) async throws {
      let shown = try await Self.show(hasHostScope: hasHostScope)
      defer { shown.harness.close() }
      let column = try #require(Self.columnHostingView(of: shown.editor))
      let controls = try #require(
        accessibilityElements(
          identifiedAs: AgentThreadLayout.floatingControlsIdentifier, under: column
        ).first)

      let container = try #require(Self.parent(of: controls))
      let layers = Self.children(of: container)

      #expect(!(container is NSView), "\(Self.description(of: container))")
      let index = try #require(layers.firstIndex { $0 === controls })
      #expect(index > 0, "\(layers.map { Self.description(of: $0) })")
    }

    /// The hit test of the window inside the process at the center of the
    /// composer editor answers its text view.
    @Test(arguments: [true, false])
    func theHitTestOfTheWindowAtTheComposerEditorAnswersItsTextView(hasHostScope: Bool)
      async throws
    {
      let shown = try await Self.show(hasHostScope: hasHostScope)
      defer { shown.harness.close() }

      let answer = accessibilityHitTest(at: shown.editorCenter, window: shown.harness.window)

      #expect(answer === shown.editor, "\(Self.description(of: answer))")
    }
  }
#endif
