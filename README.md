# AgentViewKit

The SwiftUI view kit for the UI of an ACP client on macOS 27.

AgentViewKit gives the surfaces that an agent UI needs: streaming responses,
reasoning, tool calls, terminals, diffs, plans, citations, permissions,
elicitation, artifacts, config options, and context usage. An ACP v2 agent
streams to FoundationModelsACPClient. The client keeps the observable models
`ConnectionModel` and `SessionModel`, and each view binds directly to them: a
view shows what the model holds, and it calls the methods of the model. The
kit keeps no copy of the model data and no logic that tracks the prompts
([`Docs/decisions/acp-client-kit.md`](Docs/decisions/acp-client-kit.md)). A
FoundationModels agent and a FoundationModelsRouter agent reach the kit as an
ACP agent, through FoundationModelsACPAgent.

There are two levels of use. `AgentThreadView(session:connection:)` shows
the whole thread, and `RequestDeck` shows the requests next to it. The
primitives below them give full control. To start, use one of the two quick
starts: [an ACP agent](#an-acp-agent) program, or
[an agent in this process](#an-agent-in-this-process).

The direct dependencies are:

- FoundationModelsACPClient: the observable models `ConnectionModel` and
  `SessionModel`, and the in-process helper `InProcessAgent`.
- FoundationModelsACP: the ACP v2 schema types, `ClientSideConnection` and
  `InMemoryTransport`.
- EditorKit: the Markdown of an answer with its code blocks, math and
  citation chips, the plain text that the user can select, diffs, the
  composer editor, the commands, and the theme of the kit.
- Stencil: the text that the kit builds in loops, such as the Markdown
  export of a thread.

[`Docs/decisions/dependencies.md`](Docs/decisions/dependencies.md) gives the
versions and the products.

## Install

The package is pre-1.0 and has no tag. Depend on the `main` branch:

```swift
.package(url: "git@github.com:swissarmyhammer/AgentViewKit.git", branch: "main")
```

Then link the kit. The package has two library products. `AgentViewKit`
holds the views and the ACP helpers, and re-exports `AgentViewKitStyle`.
`AgentViewKitStyle` holds only the shared look and links only EditorKit. An
app links `AgentViewKit`:

```swift
.target(
  name: "MyApp",
  dependencies: [
    .product(name: "AgentViewKit", package: "AgentViewKit"),
  ]
)
```

The package needs the Swift 6.2 tools, the Swift 6 language mode, and macOS 27
or later. There is no back-deployment. The in-family dependencies (EditorKit,
FoundationModelsACP, and FoundationModelsACPClient) also come from their `main`
branches, over SSH.

## Quick start

### An ACP agent

`ConnectionModel` of FoundationModelsACPClient connects to the agent and holds
the state of the connection. `ConnectionModel.newSession(_:)` opens a session
and gives its `SessionModel`. The session model holds the transcript, the
agent state, and the pending permission and elicitation requests. The views
of the kit bind to the two models directly. The kit keeps no copy of their
state.

For an agent program, the transport is the `transport` of an `AgentProcess`.

```swift
import AgentViewKit
import EditorStyle
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI

/// Connects a connection model to an ACP v2 agent and opens one session.
@MainActor
enum ACPQuickStart {
  /// The name and the version of the app in its `initialize` request.
  static let appInfo = Implementation(name: "MyApp", version: "1.0.0")

  /// Connects `connection` over `transport` and opens one session.
  static func connect(
    _ connection: ConnectionModel, over transport: any ACPTransport, cwd: AbsolutePath
  ) async throws -> SessionModel {
    _ = await connection.connect(over: transport)
    return try await openSession(on: connection, cwd: cwd)
  }

  /// Sends `initialize` and `session/new` on a connected model.
  static func openSession(on connection: ConnectionModel, cwd: AbsolutePath) async throws -> SessionModel {
    // The request advertises only the capabilities that the kit views show.
    // An agent that speaks ACP v1 makes this call throw. The kit speaks v2 only.
    _ = try await connection.initialize(InitializeRequest.makeAgentViewKitRequest(info: appInfo))
    return try await connection.newSession(NewSessionRequest(cwd: cwd))
  }
}

/// Shows one session. The view gets the two models and keeps nothing else.
struct ACPThread: View {
  let connection: ConnectionModel
  let session: SessionModel

  /// The text of the composer.
  @State private var draft = AttributedString()

  var body: some View {
    // The session views send the prompts, the cancel, and the answers to the
    // permission and elicitation cards through the two models. The host gives
    // only the work that no model does: a terminal sign-in runner with
    // `.terminalAuthRunner(_:)`, and a reconnect with `.agentReconnect(_:)`.
    // The composer slot shows in the bottom bar below the state banner and
    // the scroll-to-bottom pill, in one glass container, and the
    // conversation scrolls under the bar. The thread view gives the
    // slot its two models and its focus scope, so that the VoiceOver focus
    // goes from an answered card back to the composer. With no slot, the
    // thread view shows a default composer.
    AgentThreadView(session: session, connection: connection) {
      // The questions of the session, such as a permission request. The
      // thread view shows no card. The deck takes no space while no question
      // waits and no notice of a withdrawn question shows.
      RequestDeck(session: session)
      PromptInputView(text: $draft) {}
    }
    // The thread puts no padding around its bars. The host pads them where
    // it mounts the thread, with the bar inset of the style.
    .barInsets()
  }
}
```

The kit speaks ACP protocol version 2 only
([`Docs/decisions/acp-version.md`](Docs/decisions/acp-version.md)). The agents
that are available today (Claude Code, Codex, and Gemini CLI) speak version 1.
The kit refuses such an agent: `initialize` throws, and no session opens.
The first agent of the kit is FoundationModelsACPAgent, which speaks version
2. The demo app runs FoundationModelsACPAgent in its process, and its UI
tests use an in-memory agent that speaks version 2.

### An agent in this process

`InProcessAgent.makeConnection(serving:)` of FoundationModelsACPClient runs an
ACP agent in the process of the app. It pairs an `InMemoryTransport`, serves
the agent on one end with an `AgentSideConnection`, and connects a new
`ConnectionModel` on the other end. The two sides speak the real ACP wire.
The helper returns the connection model and keeps no state of its own. The kit
does not import an agent: the app gives it. With FoundationModelsACPAgent, the
app composes the agent with the public `ComposedAgent`, binds it with
`ComposedAgent.agent(boundTo:)`, and calls
`ComposedAgent.waitForConnectionTeardown()` after the connection closes.
To stop the agent, call `ConnectionModel.disconnect()`: the model stops the read
of its end of the pair, the pair then ends the input of the agent side, and the
agent stops. When the agent closes its connection first,
`ConnectionModel.state` becomes `.disconnected`.

```swift
import AgentViewKit
import FoundationModelsACP
import FoundationModelsACPClient

/// Runs an ACP agent in this process and opens one session on it.
@MainActor
enum InProcessQuickStart {
  /// Starts the agent that `makeAgent` makes, and opens one session.
  ///
  /// With FoundationModelsACPAgent, its public `ComposedAgent` gives the
  /// agent in three steps:
  ///
  /// ```swift
  /// // 1. Compose the agent one time, before the connection opens.
  /// let composed = try await ComposedAgent.compose(
  ///   name: try DotfolderName("my-host"), workingDirectory: projectDirectory,
  ///   home: .makeCustom(synced: syncedFolder, local: localFolder))
  /// // 2. Bind the agent to the agent side of the connection.
  /// let (connection, session) = try await InProcessQuickStart.start(cwd: cwd) { agentConnection in
  ///   composed.agent(boundTo: agentConnection)
  /// }
  /// // 3. Close the connection. Then let the agent close its sessions.
  /// await connection.disconnect()
  /// await composed.waitForConnectionTeardown()
  /// ```
  ///
  /// The kit does not import FoundationModelsACPAgent, so this example is a
  /// comment.
  ///
  /// Show the session with `ACPThread(connection:session:)` of the quick
  /// start above.
  static func start(
    cwd: AbsolutePath, serving makeAgent: @Sendable (AgentSideConnection) -> any Agent
  ) async throws -> (connection: ConnectionModel, session: SessionModel) {
    let connection = await InProcessAgent.makeConnection(serving: makeAgent)
    return (connection, try await ACPQuickStart.openSession(on: connection, cwd: cwd))
  }
}
```

## The host app

Four things belong in the host. Call `GrammarBundle.register()` at launch, so
that the first code block does not wait for the grammars to load. Put a
`RequestDeck(connection:)` at the window level, so that the questions of a
connection request, such as a sign-in form of `auth/login`, show. Give the
folder watcher of the process to the views. Add the typed modifiers for the
item kinds that your app shows in its own way.

The host makes ONE `FolderWatcher` (of the FolderWatch package) for the
process, and gives it to each package that watches folders, so that one
FSEvents stream watches the folders of all the packages. AgentViewKit makes
no watcher of its own. Add the FolderWatch package
(`git@github.com:swissarmyhammer/FolderWatch.git`, branch `main`) to the
dependencies of the host, to import `FolderWatch`. Give the watcher to the status line and the status bar
with `.statusLineFolderWatcher(_:)` on the content of the window, and to a
`StatusLineModel` that you make with its initializer
(`StatusLineModel(folderWatcher:)`). With no watcher, the line does not watch
the folder: it reads the folder only at the end of each turn, and the process
logs one warning that names the fix.

The line watches only what it shows live: the branch and the change counts of
a repository. It watches the repository root (and the git folder of a linked
work tree or a submodule), and reads the git state at most one time a second
while files change. When the repository is rooted at `/`, at the home folder or
above it, the line watches only the git folder. Outside a repository it watches
nothing. The files and the languages are read when the line follows a folder
and at the end of each turn.

The environment of SwiftUI does not go from one scene to a different scene.
Thus each scene that shows a status line or a status bar needs its own
`.statusLineFolderWatcher(_:)` with the same watcher: each `WindowGroup`,
each `Window` and the `Settings` scene.

A `StatusLineModel` that you make with a watcher and give to a view takes the
watcher of `.statusLineFolderWatcher(_:)` when that watcher is a different
one. A `StatusLineModel(folderWatcher: nil)` keeps no watcher: it does not
take the watcher of the environment. When the environment value changes to
`nil`, a line keeps the watcher that it has, so a moment with no value does
not stop a live watch.

The status bar of the composer has two presets of the `statusbar` setting.
`default` shows the context gauge with the used percentage to its right.
`minimal` hides the text, so the item is a round button with the gauge in its
center. Decode the setting with `StatusBarSetting.resolve(_:)` and give the
definition to the views with `.statusBar(_:)`.

Migration for hosts: `StatusLineModel(folderWatcher:)` has no default; pass
the host's watcher (TestudoApp: `HostFolderWatcher.shared` or its own one);
`.statusLineFolderWatcher(_:)` is required for a watched status line.
`StatusLineModel.defaultFolderWatcher` is removed. `nil` stays allowed and
means "no watch": the line reads at the end of each turn.

Migration for hosts: `AgentAttachmentVerb.menu` is now `MenuPlacement?`. It
is `nil` for Copy (`copyAttachment`), which the Copy row of the Edit menu
runs, so a host that reads the property unwraps it. A save of several
attachments writes each file in the chosen folder under its own name. An
Open of several files that fail shows one alert for all of them.

Esc and Return on a request card are keymap commands (migration: the cards
have no `.onExitCommand` and no `.keyboardShortcut(.defaultAction)`). A host
that shows `PermissionView`, `ElicitationView`, `ElicitationURLConsentView`
or a `RequestDeck` needs three things in the window for these keys: an
EditorKit command system (`.commandSystem(_:)`), the agent command scope of
the session around the deck (`.agentCommandScope(session:)`, or an
`AgentThreadView` that holds the deck in its composer slot), and the key
router (`.commandKeyRouting()`). In the agent command scope, the deck gives
each card its own scope (`agentRequest:<id>`, `agentElicitation:<id>`). Esc
is Cancel (`edit.cancel`) of the card, and Return is Send Answer
(`agent.submitElicitation`) of a complete form, the default action of the
card (EditorKit `StandardRole.defaultAction`). While the form is not
complete, Return goes on to the default action of an enclosing scope. A card
out of the scope of its own card binds no key, and its buttons stay.

While no session shows, for example during the sign-in of `auth/login`,
put the connection deck (`RequestDeck(connection:)`) in the agent command
scope of the connection (`.agentCommandScope(connection: "<id>")`). This
scope adds the segment `agentConnection:<id>` and registers no command, so
no verb of a session shows in the menus. In an agent command scope of a
session, it does nothing. Use one id for each connection in a window, and
while a session shows, use the scope of the session in place of it, as the
sample below does. Do not put the scope of a session (or an
`AgentThreadView`, which applies one) in the scope of a connection: the path
of a session scope must start at the root (`agentThread:<sessionId>`).

The keys of an `AgentRowList` and of the session list (the arrows, Home
and End, Return, ⌘O, ⌘↓ and Space, and Move to Trash with ⌘⌫ and Delete) need
the same two things at the root of the window: a command system and the
key router (`.commandKeyRouting()`). The list reads no key itself. While a
field in a row is in edit, such as a rename field, the router gives Return,
Esc, the arrow keys and the typed characters to the field. The router gets
only the keys of the window that it is in, so a list in a sheet, a popover
or another window needs a `.commandKeyRouting()` of its own on that content.
A list with no
command system above it uses a system of its own: a click and VoiceOver
still select a row, but its keys do nothing.

```swift
import AgentViewKit
import FolderWatch
import FoundationModelsACPClient
import SwiftUI
import UniformTypeIdentifiers

// Add `@main` to make this the entry point of your app.
struct HostApp: App {
  /// The connection to the agent. Connect it and open a session with a quick
  /// start above.
  @State private var connection = ConnectionModel()

  /// The one folder watcher of the process. Give the same watcher to each
  /// package that watches folders. A static value is one value for each
  /// process, also when SwiftUI makes the app value again.
  private static let folderWatcher = FolderWatcher()

  init() {
    // Loads the bundled grammars now, so that the first code block does not wait.
    GrammarBundle.register()
  }

  var body: some Scene {
    WindowGroup {
      Group {
        // The window shows an open session of the connection model. The
        // content is in one agent command scope: the scope of the session
        // while a session shows, else the scope of the connection. Do not
        // put the scope of a session in the scope of the connection: the
        // path of a session scope starts at the root. The deck of the
        // connection shows the questions of a connection request, such as a
        // sign-in form. It takes no space while no question waits and no
        // notice of a withdrawn question shows.
        if let session = connection.openSessions.first {
          VStack(spacing: 0) {
            RequestDeck(connection: connection)
            HostThread(connection: connection, session: session)
          }
          .agentCommandScope(session: session)
        } else {
          VStack(spacing: 0) {
            RequestDeck(connection: connection)
            ContentUnavailableView("No session", systemImage: "bubble.left.and.bubble.right")
          }
          .agentCommandScope(connection: "agent")
        }
      }
      // Each status line and status bar in the window watches its folder
      // with the one watcher of the process.
      .statusLineFolderWatcher(Self.folderWatcher)
    }
  }
}

struct HostThread: View {
  let connection: ConnectionModel
  let session: SessionModel

  var body: some View {
    ACPThread(connection: connection, session: session)
      // One typed modifier for each transcript entry case. The closure gets
      // the entry object of the session model.
      .toolCallView { call in Text(call.title ?? "") }
      .reasoningView { _ in EmptyView() }
      // The open-ended kinds take a key: a block kind or a type.
      .contentBlockView(for: .resourceLink) { block in
        if case .resourceLink(let link) = block { Text(link.name) }
      }
      .attachmentView(for: .pdf) { url in Text(url.lastPathComponent) }
      // The footer slot of each message entry.
      .messageFooter { entry in MessageActions(entry: entry) }
      // Below each row: when the entry started, and how long it took.
      .transcriptTiming()
      // The Markdown that shows while the transcript has no entry.
      .conversationEmptyState(
        title: "Welcome",
        markdown: """
          Ask the agent about your **code**:

          - Explain a file
          - Fix a failed test
          """)
  }
}
```

### The empty state

While the transcript has no entry, `ConversationView` shows a
`ConversationEmptyState`. To show your own Markdown text in the drop-in
`AgentThreadView`, use `.conversationEmptyState(title:systemImage:markdown:)`,
as in the example above. The text shows the same as the text of an agent
message: headings, lists, links, and code blocks. The EditorKit theme applies.
The title and the symbol are optional. When you set no content, the empty
state shows "No Messages".

To show the text in a `ConversationView` with a custom slot, give
`ConversationEmptyState(title:systemImage:markdown:)` to the `emptyState`
closure.

### Message timing

The time of an entry is a decorator. The message views do not show a time by
themselves. `UserMessageView`, `AssistantMessageView` and `MessageHeader` take
no date. Add `.transcriptTiming()` to an `AgentThreadView` or a
`ConversationView`, as in the example above. Each row then shows an
`EntryTimingView` below the entry: when the entry started, and how long it
took when it ended. The default is no time.

To put the time below one view of your own, such as an override, use
`.entryTiming(_:)` with the transcript entry:

```swift
MyToolCallRow(call: call)
  .entryTiming(.toolCall(call))
```

The times come from the `EntryTiming` of each entry of the client model
(`startedAt`, `endedAt`, and `duration`). The kit records no time. A replayed
entry has no time, so its row shows none. A thought shows "Thought for N
seconds" from the `duration` of the thought entry. The row shows the start
time of the day and the abbreviated duration, such as "6:13 AM · 1m 15s", in
the locale and the time zone of the environment, and VoiceOver reads the time
in words after the entry. The font comes from the EditorKit theme, and the spacing comes from
the EditorKit `EditorStyle`. There is no time for the work of a prompt: the
client model does not put the entries in groups by prompt.

### The theme

The kit has one theme: the EditorKit `Theme`. Set it with `.editorTheme(_:)`.
Every color of the kit views comes from this theme. This includes the accent,
the status colors, the diff colors, the terminal palette, and the bars. The
EditorKit views draw no background of their own, so the content behind them
shows through. Each font also comes from this theme, one face for each
EditorKit font role: `uiFace` for the chrome, `displayFace` for the prose,
the composer and the text fields, and `codeFace` for the code. The chrome
draws its captions and headlines in the `uiFace` too, so a theme that names a
UI font family changes all of the chrome. When you set no
theme, EditorKit gives `SystemTheme`. `SystemTheme` follows the system
appearance and the accent color of the user. EditorKit can also import a Zed,
VS Code, or tmTheme file.

The layout tokens of the kit come from the shared style of EditorKit,
`EditorStyle`: the spacing, the corner radius scale, the symbol weight, and the
density. Each rounded shape of the kit takes its radius from that scale. The
theme gives a style (`Theme.style`), and `.editorTheme(_:)` sets it. A
`.editorStyle(_:)` closer to the content sets a different style. The floating
glass is always `.regular`. The Clear and Tinted looks are system settings, so
a theme does not select the glass.

The cards of the kit draw no fill: a thin separator stroke
(`.inlineEdge(radius:)` of `EditorStyle`) marks the edge of a card. A host that
wants a fill behind the cards sets it with `.inlineFill(_:)`.

To import the theme modules, add the EditorKit products `EditorSwiftUI`,
`EditorTheme`, and `EditorStyle` to the host target.

```swift
import AgentViewKit
import EditorStyle
import EditorSwiftUI
import EditorTheme
import SwiftUI

/// Gives the kit views in `content` one theme.
struct ThemedHost<Content: View>: View {
  /// The kit views to theme.
  @ViewBuilder let content: Content

  var body: some View {
    content
      // The layout tokens of the kit: spacing, radii, symbol weight, density.
      // The theme gives a style too. This one is closer to the content, so it
      // wins.
      .editorStyle(.default)
      // Every color and each font of the kit views come from this
      // EditorKit theme. `.system` follows the system appearance.
      .editorTheme(.system)
  }
}
```

### The attachment inspector

A click on an attachment or an image in `AgentThreadView` shows the file in an
inspector. The thread selects files as an EditorKit list does: a click selects
one file, a Command-click adds a file or takes it out, and a Shift-click adds
each file from the anchor to the clicked one, in transcript order. Each file
view has the accessibility actions Select, Toggle Selection and Extend
Selection, which do the same. By default (`.builtIn`), the thread view shows the
files in its own trailing `.inspector`. Do not use the default in a window that has its own
inspector, such as a `NavigationSplitView` with an inspector: two inspectors in
one window can make AppKit stop the app.

Such a window applies `.agentAttachmentInspector(.host($selection))` one time
at its root. Then the thread views apply no inspector. The binding holds a list
of `AgentAttachmentSelection` values in selection order: each one is a file and
the `sessionId` of the thread that the user pressed. Thus more than one thread
view can share one binding. A click replaces the list; a Command-click or a
Shift-click changes only the files of its thread. Show the files in your
inspector, for example with
`AttachmentInspector`, an EditorKit `InspectorView` of the file with its
preview, whose actions Open, Reveal in Finder, Share and Save work
in each mode. `AttachmentInspector([files])` shows one full block for each
file, in selection order: each block has the name, the actions and the preview
of its file, as the inspector of one file has, and each action of a block runs
on the file of that block only. Each action is an EditorKit command of the
scope of the attachment, so the context menu and the command palette run it
too. The context menu and the keys of the selected files in a thread view run
each action on every selected file. A write of an empty list closes the
inspector.

```swift
import AgentViewKit
import EditorStyle
import FoundationModelsACPClient
import SwiftUI

/// A window with a sidebar, a thread, and its own inspector.
struct InspectorWindow: View {
  let connection: ConnectionModel
  let session: SessionModel

  /// The files that the inspector of the window shows, in selection order.
  @State private var selection: [AgentAttachmentSelection] = []

  var body: some View {
    NavigationSplitView {
      Text("Threads")
    } detail: {
      AgentThreadView(session: session, connection: connection)
        .barInsets()
    }
    .inspector(isPresented: isInspectorPresented) {
      if !selection.isEmpty {
        AttachmentInspector(selection.map(\.attachment))
      }
    }
    // One time at the root of the window: the thread views apply no
    // inspector, and a click writes the file and its session to `selection`.
    .agentAttachmentInspector(.host($selection))
  }

  /// `true` while the window has a selection. The close of the inspector
  /// writes `false`, and that removes the selection.
  private var isInspectorPresented: Binding<Bool> {
    Binding(get: { !selection.isEmpty }, set: { if !$0 { selection = [] } })
  }
}
```

### Override modifiers

`AgentThreadView(session:connection:)` switches over `TranscriptEntry` inside.
To replace the view of one case, chain the typed modifier of that case. The
closure gets the observable entry object of the session model, so the view
that it makes shows each change of the model. An inner modifier wins over an
outer modifier for the same case.

| Modifier | The closure gets |
|---|---|
| `.userMessageView { entry in }` | `UserMessageEntry` |
| `.assistantMessageView { entry in }` | `AgentMessageEntry` |
| `.reasoningView { entry in }` | `ThoughtEntry` |
| `.toolCallView { entry in }` | `ToolCallEntry` |
| `.terminalView { entry in }` | `TerminalEntry` |
| `.planView { entry in }` | `PlanTranscriptEntry` |
| `.errorView { entry in }` | `ErrorEntry` |
| `.unknownItemView { entry in }` | `UnknownEntry` |
| `.compactionEntryView { entry in }` | `CompactionEntry` |

An item view override ends the default look of the rows. Thus the thread has
no row height cache and no still pictures of the moving rows. To add a view
around each row, such as a selection ring, item commands, a context menu or a
click action, use a decoration and not an override:

```swift
ACPThread(connection: connection, session: session)
  .transcriptItemDecoration { entry, itemScope, row in
    row.overlay { SelectionRing(segment: itemScope) }
  }
```

The closure gets the entry, the segment of the item scope of the row
(`AgentScopeKind`) and the row view. The kit applies it around the row of
each entry kind, and around the still picture of a moving row. A decoration
must not change the size of the row: use an overlay, a background, a
gesture, a command or a context menu, and not a padding or a frame.

The open-ended kinds take a key:

| Modifier | The closure gets |
|---|---|
| `.contentBlockView(for: .kind) { block in }` | the ACP `ContentBlock` of the entry, for one block kind |
| `.attachmentView(for: .pdf) { url in }` | `URL`, for one uniform type and its subtypes |
| `.messageFooter { entry in }` | `MessageEntry`, the user or agent message entry, for the footer slot of each message |
| `.diffRenderer { patch, file in }` | the patch and the file, in place of the EditorKit diff view |

A uniform type with no registration falls to the nearest supertype, and then
to the file chip. Nothing is dropped.

### Sub-agent sessions

A sub-agent is a child session, a root is a session with no parent, and the model is parent and child all the way down; the kit has no rule for a number of levels. `AgentThreadView` shows the root session that you give it, and the user moves in the tree:

- **The path.** `AgentInfoHeader` shows a crumb for each session from the root to the shown one. Each crumb is a dropdown with its siblings (title, state, open questions), and a mark when a session at or below it needs the user. A last dropdown lists the children of the shown session. When the path does not fit the width, the middle crumbs collapse into a "..." dropdown.
- **Commands.** Go to Parent Session (←), Open Child Session (→), Previous and Next Sibling Session (↑ and ↓) while a crumb of the path has the focus, and Jump to Session (⇧⌘O, the Open Quickly key of Xcode), a filtered list of the ancestors and descendants with their paths. In the list, Go to Session (`agent.jumpToSession`) is the default action: Return and ⌘↩ in the filter field show the selected session, or the first one that matches, and a click on a row shows its session. Esc in the field is Cancel Edit: it puts back the text that the filter had when the edit started, and moves the focus from the field to the list. A second Esc is Close Jump List (`edit.cancel`). The list registers the `nav.*` commands of EditorKit at its own scope, because its sheet is a window of its own: the arrow keys move from row to row there.
- **Banners.** A banner tells when another session needs the user, with a button that jumps to it. A child with an unknown state, or one that failed to restore, has its own text, and a child has no composer.
- **The view state.** Which session a window shows is state of the view. The root shows again after a resume, and a child that needs the user does not take the focus.
- **The removal rule.** The client removes a finished child when the tool call that started it has a final status (the link is `_meta.sah.agentRun`). The `agents` tool row jumps to the child while it exists, and shows "Finished" after it. A shown child that the client removes gives way to its parent.
- **The break of the API.** `sessionTitle` is gone from `AgentThreadView` and `AgentInfoHeader`: the header reads the session model.

`DemoNestedSession` is a scripted session with a child that needs the user, a child that failed to restore and a child that finishes and disappears; the Gallery of the demo app lists it. See `Docs/decisions/sub-agent-sessions.md`.

## Components

The list follows the inventory of [`plan.md`](plan.md) §9.

**Thread**

- `AgentThreadView`: the drop-in view. It binds a `SessionModel`, and the `ConnectionModel` when the host gives it, and shows the whole surface except the request cards. Its top bar (`.safeAreaBar(edge: .top)`) holds, from the top, the `AgentInfoHeader` and the `AgentConnectionBanner` when the host gives the connection model, the `SessionNoticeBanner` and the `SessionStreamBanner`, with no background. The `AgentInfoHeader` floats on `.regular` glass, the same as the conversation header in Messages. The banners float over the conversation on the same glass, in one glass container with the header, so the text of the conversation does not show through them (TestudoApp D213). The header shows the path from the agent to the shown session, with a dropdown of the siblings at each level, and the view moves between the sessions of the tree (a crumb, the banner of a waiting child, or the row of an `agents` call). Give `sessionTitle:`, such as the title of a tab, to show it on the first crumb in place of the title of the session; the header follows each change of it. Give `headerContextMenuPath:` (a `FocusPath` of a host command scope) to show the EditorKit context menu of that path on a right click on the header, with no command that is not available there. The conversation scrolls under the bar and the toolbar, with the system scroll edge effect. AppKit makes that effect as tall as the whole stack of bars above the list, so the rows under the stack are washed out, and the fade is gradual only near the top of the list. Its bottom bar (`.safeAreaBar(edge: .bottom)`) holds, from the top, the `StateBanner`, the sign-in card when the agent asks for a sign-in and the composer slot, in one glass container with the scroll-to-bottom pill; the conversation scrolls under the bar. The pill floats over the list above the bar and takes no space in it, so the bottom inset of the list does not change when the pill shows. The `StateBanner` floats on the same glass as the composer, so its button takes the bordered style on that glass. The sign-in card also floats over the conversation, so it is on the same glass, and its buttons take the bordered style there. In the settings of a host, the card is content with no glass. A host gives its own floating notes the look of the banners with `.statusBarPlacement(.floating)` on its `StatusBar`s, in the glass container of the composer or of the header where they touch, and a card of its own that is not a `StatusBar` gets the same surface with `.statusBarPlacementSurface(radius:)`; a `StatusBar` in content keeps no glass. The default slot is a `DefaultThreadComposer`. Put a `RequestDeck` in the slot above the composer, or next to the view.
- `ConversationView`: the container with auto-scroll, the scroll-to-bottom pill, the empty state with Markdown text from the host, and the `StateBanner` in its own bottom bar, which the list scrolls under.
- `MessageActions`: copy, copy thread, export, fork (when the host gives `.onForkFromHere`), retry, and edit, in the message footer.
- `ThreadMinimapView`: the rail of the transcript entries, with the tool call status. A drag moves the thread.
- `StateBanner`: shows `requiresAction`, an idle session with a pending request, and a stop reason that needs attention, also the extension stop reasons.
- `SessionStreamBanner`: the replay marker, the missed-updates banner with Reload, the reload-failed banner with the error of the reload and Reload, and the closed state.
- `SessionNoticeBanner`: one banner for each notice of the session model.
- `SessionListView`: the sessions of `ConnectionModel.sessions`, with cursor paging. When an open session that is not the `currentSession` has open requests, its row shows a `PendingRequestCountBadge` with the number of the requests, and the row label adds the count text, such as "2 open questions". The badge is visual only and is hidden from VoiceOver, so VoiceOver reads the count one time.

**Entry views**

- `UserMessageView` and `AssistantMessageView`: the content blocks of a message, with the footer slot.
- `CompactionEntryView`: marks a context compaction at its position, with its status and its summary.
- `UnknownItemView`: the collapsible raw view of an unknown entry or block.
- `ErrorView`: the card of an error entry, with its JSON-RPC code, its message, and its data.
- `ContentBlockView`: the block family: text, image, audio, resource link, resource, and unknown.

**Streaming content**

- `ResponseView`: the Markdown of an answer in one read-only EditorKit model, in the rendered form, with its code blocks, its math and its citation chips. A streamed chunk adds only the new end of the text.
- `CodeBlockView`: a read-only EditorKit editor with copy, filename, and language.
- `ReasoningView`: the collapsible view of a thought entry.
- `ActivityIndicator` and `ShimmerView`: the in-progress effects.

**Agent activity**

- `ToolCallView`: title, kind icon, status, locations, raw input and output, and collapsible content.
- `TerminalView`: an agent-owned terminal with command, cwd, exit status, and ANSI output.
- `DiffView`: the per-file list with counts, accept or reject per hunk, and attach lines to the prompt, over the EditorKit diff view.
- `TaskListView`: the checklist of a plan entry, with priority and status.
- `ActivityTimeline`: thoughts, tool calls, terminals, and errors in transcript order.
- `SourcesView` and `InlineCitation`: the sources of a message and the citation pills in the text.
- `ContextUsageView`: the context usage meter from `SessionModel.usage`, with the cost.
- `AgentGraphView`: the multi-agent canvas. This view is not in v1.

**Infrastructure**

- `ScrollAnchorManager`, `ExpandedBlocksStore`: the scroll anchors, and the expanded state of the blocks.
- `AgentCommands`: the kit verbs as EditorKit commands (`AgentCommandVerb`) with the default keymap (`AgentKeymap`). Each attachment chip, image, artifact file and attachment inspector is a scope (`agentAttachment:<id>`) with the attachment verbs Open, Reveal in Finder, Quick Look, Share…, Save…, Inspect and Copy (`AgentAttachmentVerb`; Inspect writes the file to the inspector selection, D191); the buttons of the inspector, the context menu and the palette run the same commands. The kit uses the standard Mac keys (decision of the user, 2026-12-07): Open is ⌘O and ⌘↓, Reveal in Finder is ⇧⌘R, Quick Look is ⌘Y (Space stays Press), Save… is ⇧⌘S and Inspect is ⌘I; Share… has no key. A save of several files shows one folder panel, and an Open or a Share… that cannot start shows an alert. File chips and images drag out as files. Expand All is ⌥⇧⌘→, the Expand All key of Notes; its title is Collapse All when each row is expanded. A navigation key moves the focus in the list that has the focus, with the EditorKit key of the keymap in use (an arrow in CUA, a letter in Vim, an Emacs motion key): each key comes from a role table of EditorKit `StandardChords`. In the transcript, ↑ ↓ and Home End stay the previous, the next, the first and the last item, Previous and Next Prompt are the previous and the next group (⌥↑ and ⌥↓, { and } in Vim, Meta-{ and Meta-} in Emacs), and Scroll to Top and Scroll to Bottom have no key (Scroll to Top goes to the first loaded item, and does not load the earlier pages); in the request deck, Previous and Next Request are ← and →; in the crumbs of the session path, ← and → move the focus to the previous and the next crumb, and Return shows the session of the crumb; Go to Parent, Open Child and Previous and Next Sibling Session have no key and stay in the menus and the palette. The copy commands have no key: Edit > Copy (⌘C) copies the focused item (a message, a tool call, a request card, a crumb of the session path or a file), or the thread when no item can copy, and a text view keeps ⌘C for its text. Copy Thread stays a command of its own. A side card closes with Esc or ⌘W; Open of a side card has no key, because ⌘O is Open of a file chip in the card. A row of an `AgentRowList` opens with Return, ⌘O or ⌘↓. In the composer, Return is Send Message (`agent.send`, the default action of the composer), ⌘↩ is Send Now (`agent.sendNow`) while a turn runs and Send Message while no turn runs, ⌘. is Stop, ⇧↩ makes a new line, and Esc is Leave Composer (`agent.leaveComposer`), which leaves the composer and keeps the draft: Esc is Stop only outside a text input (D137). A key keeps its text meaning in a text field. The thread verbs Jump to Session and Expand All set `CommandDefinition.keysYieldToTextInput`: while an editable text view has the focus, their keys go to the text view first, and the verbs stay available, so a menu click and the palette run them while the composer has the focus. Each other command with a key is not available while a text input in its scope has the focus, so the key goes to the text input. The verbs are in nine groups (`AgentCommandGroup`: `agent.compose`, `agent.control`, `agent.navigate`, `agent.clipboard`, `agent.export`, `agent.fork`, `agent.find`, `agent.attachment`, `agent.sideCard`). Find Next (⌘G), Find Previous (⇧⌘G) and Clear Search Hits (Esc) are in `agent.find`, in a find group of the Edit menu and in the palette (TestudoApp D207 (f)). Find Next and Find Previous go through the search hits of `.transcriptSearchHits(_:)` in the order of the transcript, and after the last hit they wrap with the system beep. ⌘G and ⇧⌘G are the find keys of the Mac (D137 (a)). The three verbs are not available while a text input has the focus, where ⌘G stays the find of the editor (D133) and Esc stays the Esc of the text input. Clear Search Hits (`agent.clearSearchHits`) removes the hits: the kit sets the binding of the host to `nil`. It is available only while the thread has hits and no text input has the focus, and the Edit menu and the palette show it only then, so they show no disabled row. With no hits, Esc stops the agent as before. With hits while the agent runs, the first Esc removes the hits and the second Esc stops the agent. The thread registers no EditorKit Cancel (`edit.cancel`), so the Edit menu shows no "Cancel" row from the thread. VoiceOver announces each current hit with its place and the author of its entry, such as "Hit 2 of 7, You". Export as Markdown… is in `agent.export` and not in `agent.clipboard`, because it writes a file and does not use the pasteboard. Fork from Here (`agent.fork`, D205) gives one message to the fork action of the host: `.onForkFromHere(unavailableReason:_:)` gets a `ForkFromHereRequest` with the `MessageId`, the side (`.after` for an agent message, `.before` and the text for a user message). With no host action, the verb is not in the registry. With a reason, the verb is disabled with that reason. A host turns off a group with `.agentCommandGroups(off:)`, and then its verbs are not in the menus, the context menus or the palette, and their keys do nothing.
- `GrammarBundle`: the TextMate grammars of the languages that agents write most.

**Input**

- `PromptInputView`: the composer on EditorKit, with slash commands, `@file`, attachments, tool toggles, and the mic. Give the composer the prefix-completion routes of the host with one modifier, `.composerCompletions([PrefixCompletionRoute])` from EditorKit `EditorComplete`, on the thread view or on the composer: for example `@` to files, `^` to tasks, `#` to tags and `/` to commands. Typing a sigil lists the rows of its route in a popup at the caret, above the field. Return and Tab accept the selected row, as one entry of the window undo stack. A `/` route replaces the slash commands of the agent, and an `@` route replaces the `@file` references.
- `ConfigOptionsView`: the picker of `configOptions`, grouped by category: a menu, or the rows of an EditorKit `InspectorView` (`.form`).
- Inspection: `SessionModel`, `ConnectionModel`, `MCPServerItem` and each transcript entry conform to EditorKit's `Inspectable`, so `InspectorView(model)` shows any of them. The inspector of a session, a tool call or a terminal shows the names of its rows, as a row of System Settings does: apply `.inspectorFieldLabels(.visible)` to it, for example `InspectorView(session).inspectorFieldLabels(.visible)`. The other inspectors keep the default, where the name of a field is the placeholder of an empty value and is in its tooltip. A selection of several models of one type shows one block for each model, and the name row of each block tells its model: a tool call by its title, a terminal by its command, a session by its title or its id, a message by its author and its time (a message between two sessions, such as `child-1 · 6:15 AM`) or by the first words of its text, a plan by its current step, a compaction by its summary or its status, an error by its message, an unknown update by its type, a connection by its agent or its state, and an MCP server or an attachment by its name. A value that is empty or only spaces is not a name: the block takes the next choice, or the title of its type.
- `SuggestionsView` and `SpeechInputButton`: the suggestion chips and the speech input.

**Human in the loop**

- `PermissionView`: a pending permission request of a `SessionModel`, with its options, its subject, and a comment field.
- `PermissionModePicker`: the `mode` config option as a segmented control.
- `RequestDeck`: the deck of the pending requests of a `SessionModel`, or of the request-scoped elicitations of a `ConnectionModel`. It is a component of its own, next to the thread view and the composer. When an elicitation request has an agent path or a source, its card shows who asks: the root label, the agent path and the source, for example "root › reviewer · runCode". A permission card shows no such line. Set the root label with the `elicitationRootAgentLabel` environment value. The default is "root". When the agent withdraws a request, the deck shows a notice above the cards, for example "Your name? was withdrawn: The run ended.", and VoiceOver reads the notice one time. The notice stays until the user presses its Dismiss button.

**Connections and authorization**

- `AgentConnectionBanner`: the banner of `ConnectionModel.state`.
- `AgentInfoHeader`: the name and the version of the agent from its `initialize` answer, and one crumb for each session of the path from the root to the shown session, each a dropdown of its siblings. VoiceOver reads the path, "Path: Agent, then Reviewer, then Linter".
- `AgentAuthView`: the auth methods of an ACP agent, with sign-out.
- `ConnectionsView`, `ConnectionRow`: the MCP servers of a session, and one row with the status of its server as EditorKit's `EditorStatusLabel`.
- `AuthorizationPresenter`: opens an authorization URL in `ASWebAuthenticationSession`.

**Elicitation**

- `ElicitationView`: the form of an elicitation request, with the `ElicitationFieldView` family and `ElicitationURLConsentView` for URL mode.

**Artifacts and attachments**

- `AttachmentView`, `AttachmentInspector`, `ArtifactView`, `CommandOutputView`, `LinkView`, `ImageView`, `AudioPlayerView`: the attachment chip, the attachment inspector, the artifact card, the command output, and the link, image, and audio blocks.

## The demo app

[`Examples/AgentViewKitDemo`](Examples/AgentViewKitDemo) is a macOS app with
two tabs:

- The ACP tab runs FoundationModelsACPAgent in the process of the app,
  through the package and with its live model
  (`ComposedAgent.compose(modelSource: .live)`). It shows the sessions of the
  agent in a sidebar, and shows the thread after the session binds. It starts
  no agent program and needs no sibling checkout. The live model downloads
  and loads the model of the agent profile at the first start.
- The Gallery tab shows recorded sessions of FoundationModelsACPAgent, so that
  you can see how the views look with real session data. It runs
  FoundationModelsACPAgent in the process of the app, through the package and
  with its stub model, over a temporary copy of
  [`Examples/AgentViewKitDemo/RecordedSessions/`](Examples/AgentViewKitDemo/RecordedSessions).
  It starts no agent program and needs no sibling checkout. It lists the
  sessions with `session/list`, and opens one with `session/resume`.
  The agent restores the session, and the views bind to its models. The
  recorded sessions do not have each entry kind and each state of the views,
  so the sidebar also lists the scripted sessions of the in-memory agent
  (`DemoGallery`) and the connection and sign-in states
  (`DemoConnectionState`). They show permission requests, form and URL
  elicitations, plans, compactions, notices, errors, attachments, the other
  stop reasons, and the sign-in and connection states. The popover of the
  Look button sets the EditorKit theme (`SystemTheme`, `DefaultTheme.light`,
  `DefaultTheme.dark`), the appearance, the density, and the text size.

The launch arguments are in
[`Sources/AgentViewKitDemoSupport/DemoLaunchOptions.swift`](Sources/AgentViewKitDemoSupport/DemoLaunchOptions.swift):

- `--in-memory-agent`: the ACP tab runs the scripted in-memory agent in place of FoundationModelsACPAgent, so that no model loads. The UI tests use this argument.
- `--cwd <path>`: the working directory of each session of the ACP tab. The default is the home directory.
- `--tab <name>`: the tab that the window opens on, `acp` or `gallery`. The default is `acp`.

### Replace the recorded sessions

The recorded sessions come from the SWE-bench runs in
`../FoundationModelsACPAgent/bench/preds.<run>.transcripts/`, and from one
run of the stub model of the agent (the steps are in
[`RecordedSessions/README.md`](Examples/AgentViewKitDemo/RecordedSessions/README.md)).
They are replaced over time, and no test reads their content. To replace them:

1. Remove the directories in `Examples/AgentViewKitDemo/RecordedSessions/` that you replace.
2. Copy whole instance directories from `preds.<run>.transcripts/` into that directory, as they are. Do not trim or change a file.
3. Change the table in [`RecordedSessions/README.md`](Examples/AgentViewKitDemo/RecordedSessions/README.md).
4. Build the demo app again.

The Gallery tab copies the recordings to a temporary directory at each
start, and gives that copy to the agent in code as its transcript location
(`ComposedAgent.compose(transcriptLocation: .path(...))`). It writes no
configuration file. A restore thus never changes the files in the repository.

The demo UI tests are in
[`Examples/AgentViewKitDemo/Tests/`](Examples/AgentViewKitDemo/Tests). Run
them with `Scripts/test-examples.sh`. The script builds the app from the
committed Xcode project
[`Examples/AgentViewKitDemo/AgentViewKitDemo.xcodeproj`](Examples/AgentViewKitDemo/AgentViewKitDemo.xcodeproj),
and runs the UI tests. The source folders of the project are synchronized
folders, so a new source file needs no project change. The script needs Xcode
and macOS UI Automation Mode. Without automation mode, the test runner waits
and gives no output. The UI test step holds EditorKit's UI test gate of the
Mac through `ui-test-gate`, so a UI test run of Testudo or EditorKit and this
one never bring an app to the front at the same time. While another run holds
the gate, the script waits and names the holder.

## Tests and gates

```bash
swift test                                    # the unit tests: no window, no capture
swift test --package-path IntegrationTests    # the hosted tests: no capture
swift test --package-path ScreenshotTests     # the review gallery: local only
Scripts/test-examples.sh                      # the demo UI tests
```

The tiers follow EditorKit's
[View kit conventions](../EditorKit/ARCHITECTURE.md#view-kit-conventions).
`swift test` at the root runs the unit tests only: the models, the commands,
the wire and the scripted agents, with no window and no capture. Run it on each
change. No test of the root package reads the source or the docs as text: review
holds the rules of EditorKit `style.md`. The nested `IntegrationTests/` package
holds each test that mounts a view in EditorKit's `HostedViewHarness`, and runs
once per batch of work and in the integration job of CI. It captures nothing
and needs no Screen Recording permission. The nested `ScreenshotTests/` package
holds the review gallery. It runs locally by hand on `m5u2`, where the user grants Screen Recording, and no CI job and no runner Mac runs it; its one test of text, `NoOffscreenCaptureTests`, keeps offscreen capture out of the package. Each nested
package depends on the root package by path and has its own `.build`. Use
`--filter` to run one test.

The pins of the dependencies are tracked: `Package.resolved` and
`IntegrationTests/Package.resolved` hold the versions that the tests passed
with, while `Package.swift` follows `branch: "main"`. A pin move is a commit
after its tests: run `swift package update <name>` in both packages, run the
tests, and commit the two files with the same pins.

### The test rule

A test does not wait on a clock: no sleep, no poll, no time limit, and no
run of the run loop for a time. After a change on the main actor, a hosted
test calls `HostedViewHarness.render()` and reads the accessibility tree.
After a change that comes from asynchronous work, the test waits for its
event with `render(when:)` or `ObservationWait.until(_:)`, and then checks
the result with an expectation. A hosted suite runs under the
`.hostedSerially` trait of EditorKit, which holds the key window gate of the
test process for each test, so no two hosted tests and no capture of the
process run at once. A test whose effects reach past its process, such as a
real input event or a write to the shared defaults, runs under
`.machineSerially` instead, which first holds the shared UI test lock of the
Mac. A wait has no time limit, so each hosted wait must be for an event that
is certain to come.

### The review gallery

Each run of `swift test --package-path ScreenshotTests` writes the review
gallery, `~/Library/Caches/AgentViewKit/screenshot-check/index.html`, with
EditorKit's `ReviewGallery` helper (EditorKit `style.md` "Review gallery"):
first the key screens of the kit, in light and dark, with dated notes, then
the other images, light and dark side by side, in the sections and the order
of `ReviewGallerySection`, from "01 Thread" to "10 Inspectors". The images come
from two suites:

- `HostedSnapshotTests`: each view of the kit, such as the thread, the
  composer, the cards and the banners.
- `GlassSnapshotTests`: the glass parts over the text of a transcript: the
  thread header, the composer, the request deck in the bar and the floating
  controls.

Each image is a capture of the real view in a real key window, from the window
server, with no activation of the test process: it shows what the app shows,
with the AppKit views, Liquid Glass and the scroll edge effect. Each view has
fixed data and fixed dates, and no test flips a system setting. The user
reviews the page. There is no manual check.

The process that runs the package needs the Screen Recording permission: allow
the terminal or Xcode that runs it in System Settings › Privacy & Security ›
Screen & System Audio Recording. Without it, each capture fails with
`WindowCaptureError.screenRecordingNotAllowed`, which names the process; no
test skips. The other tiers capture nothing, so they need no permission.

No reference image is stored in the repository, and no test compares a capture
with an earlier one. No test reads or measures the pixels of a capture: a
capture exists only so that a person can look at it. Hosted tests check layout,
focus and state without capturing.

## Design documents

- [`plan.md`](plan.md): the architecture, the component inventory, and the decisions.
- [`Docs/decisions/`](Docs/decisions): one file for each decision, such as the ACP version, the diff renderer, the connection states, and the scope and the binding rule of the ACP client kit.
