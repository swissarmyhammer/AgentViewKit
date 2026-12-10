# Dependencies

Status: decided. Source: plan.md §1, §4 and §11 decision 1, and
`Docs/decisions/acp-client-kit.md`.

This file records each direct package dependency, its version requirement,
and the products that AgentViewKit uses.

| Package | URL | Requirement | Products |
|---|---|---|---|
| Stencil | https://github.com/stencilproject/Stencil.git | exact 0.15.1 | `Stencil` |
| EditorKit | git@github.com:swissarmyhammer/EditorKit.git | branch main | `EditorSwiftUI`, `EditorCore`, `EditorText`, `EditorTheme`, `EditorCommands`, `EditorCommandsUI`, `EditorCommandsTestSupport`, `EditorTestSupport`, `EditorComplete`, `EditorDecorations`, `EditorExtensions`, `EditorDiff` |
| FoundationModelsACP | git@github.com:swissarmyhammer/FoundationModelsACP.git | branch main | `FoundationModelsACP` |
| FoundationModelsACPClient | git@github.com:swissarmyhammer/FoundationModelsACPClient.git | branch main | `FoundationModelsACPClient` |

## The ACP packages

- FoundationModelsACPClient holds `ConnectionModel` and `SessionModel`. The
  views bind to these models (`Docs/decisions/acp-client-kit.md`). It also
  holds `InProcessAgent`, the helper that runs an agent in the process of the
  host.
- The kit also lists the `FoundationModelsACP` product, because
  `ClientSideConnection`, `InMemoryTransport` and the ACP v2 schema types are
  in that package.
- FoundationModels, FoundationModelsRouter and FoundationModelsExtras are not
  direct dependencies. FoundationModelsExtras is in the package graph because
  the library target of FoundationModelsACPClient depends on it.
  FoundationModelsRouter and FoundationModelsExtras are also in the graph
  through the demo-only package below. The kit does not import them. The
  unit tests link one product of FoundationModelsExtras (see "The test-only
  packages" below).

## The demo-only package

FoundationModelsACPAgent is a package dependency of `Package.swift`, but it is
not a dependency of the kit. Thus the table above does not list it.

| Package | URL | Requirement | Product | Target that links it |
|---|---|---|---|---|
| FoundationModelsACPAgent | git@github.com:swissarmyhammer/FoundationModelsACPAgent.git | branch main | `FoundationModelsACPAgent` | `AgentViewKitDemoSupport` |

- The ACP tab of the demo app runs the agent in the process of the app with
  the live model (`DemoAgent.makeInProcess(options:environment:)`). The
  Gallery tab runs the agent in the process of the app with the stub model
  over the recorded sessions
  (`DemoAgent.makeInProcess(recordedSessions:)`). The demo app
  starts no agent program and needs no sibling checkout. The tests use the
  stub model or the in-memory demo agent, so no test loads a model.
- Each test agent and the Gallery agent get an `XDG_CONFIG_HOME` in a
  temporary directory through the `environment:` dictionary of
  `ComposedAgent.compose`. The agent then writes its project store (Router
  `ProjectStore`, one markdown file for each project in the `projects`
  folder) there, and not into `~/.config/agentviewkit-demo/` of the home
  directory.
- The committed demo Xcode project,
  `Examples/AgentViewKitDemo/AgentViewKitDemo.xcodeproj`, gets the same
  package as a remote package reference on the `main` branch.
- The kit target does not import `FoundationModelsACPAgent`. A host of the
  kit links only the `AgentViewKit` product, so it does not build the agent.

## The test-only packages

FoundationModelsExtras and swift-log are package dependencies of
`Package.swift` for the unit tests only. No library target links them. Thus
the first table does not list them.

| Package | URL | Requirement | Product | Target that links it |
|---|---|---|---|---|
| FoundationModelsExtras | git@github.com:swissarmyhammer/FoundationModelsExtras.git | branch main | `TelemetryTestSupport` | `AgentViewKitTests` |
| swift-log | https://github.com/apple/swift-log.git | from 1.15.1 | `Logging` | `AgentViewKitTests` |

- `TelemetryTestSupport` is the content-safety check of the telemetry of the
  family (`TelemetryCapture`). A test that proves that a secret goes to no
  log runs in a capture. The capture gets each swift-log record, span and
  metric of the task of the test before the call that writes it returns, and
  records an issue for each place that holds the secret
  (`SensitiveElicitationTests`, ^9kjgjxy).
- The client models of FoundationModelsACPClient log only through swift-log,
  so the capture sees their records. The test does not read the OSLog store:
  the unified log gets an entry asynchronously, so a read of the store just
  after a write can lack the entry.
- The test writes its marker with the swift-log `Logger`, so it links
  `Logging`.
- FoundationModelsACPClient already puts both packages into the graph. The
  URL, the requirement and the floor are the ones of FoundationModelsACPClient.
- The capture bootstraps the swift-log logging system one time for each
  process. No other code of the unit test process bootstraps it.

## Textual and swiftui-math (removed)

- Decision D185 (AVK-9.8, 2026-11-17): EditorKit renders the text of the
  kit. Each Markdown text is a read-only EditorKit `EditorView` in the
  rendered form, with its code blocks and its math (EditorKit typesets the
  math with iosMath). Each plain text is an EditorKit `EditorLabel`.
- The kit does not depend on Textual or on swiftui-math any more. The
  package graph holds neither one.

## Stencil

- User decision of 2026-11-05 (^3b8m474): Stencil is a direct dependency of
  the `AgentViewKit` target, for the text that the kit builds in loops.
  `Docs/decisions/text-templates.md` records which text is a template.
- The URL and the version are the ones of the template engine of
  FoundationModelsExtras (`TemplateEngine`), which the skills use, so the
  package graph holds one Stencil.
- Stencil is a 0.x package, so the pin is `exact`. It brings PathKit with it;
  the kit does not import PathKit.
- `AgentViewKitStyle` does not link it.

## The in-family packages

- Each in-family package uses the SSH URL and `branch: "main"`. This is the form
  that each sibling package uses. A version requirement would conflict for an
  app that also depends on another in-family package.
- EditorKit is pre-1.0 and has no tag (plan.md §4.1).

## Target boundaries

| Target | Can import |
|---|---|
| `AgentViewKit` | EditorKit products, `Stencil`, `FoundationModelsACP`, `FoundationModelsACPClient` |
| `AgentViewKitStyle` | EditorKit products `EditorStyle`, `EditorTheme`, `EditorSwiftUI`, `EditorDiff`, `EditorCommands` |

The package has two library targets and two library products,
`AgentViewKit` and `AgentViewKitStyle` (plan.md §11 decision 1, owner
decision of 2026-10-28). `AgentViewKitStyle` holds the shared look of the
view kits. It links only the EditorKit products `EditorStyle`,
`EditorTheme`, `EditorSwiftUI`, `EditorDiff` and `EditorCommands`. It links
no ACP package. `AgentViewKit` holds the
views and the ACP helpers. It depends on `AgentViewKitStyle`, re-exports it
and keeps no copy of it. SnapshotViewKit and KanbanViewKit link only
`AgentViewKitStyle`.

The forbidden list: no target in `Sources/` imports `FoundationModels`,
`FoundationModelsRouter` or `FoundationModelsExtras` (plan.md §11 decision 1).
