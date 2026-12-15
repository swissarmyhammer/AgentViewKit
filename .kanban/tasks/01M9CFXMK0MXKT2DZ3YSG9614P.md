---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m9f0jk66yzckczrww2nn0y0g
  text: |-
    Research (lane deck): the demo cannot give the connection deck a scope with the public API of the kit.

    - A card binds Esc/Return only when its nearest scope path ends with its own segment (`RequestCardScope.isOwn`, ElicitationCommands.swift). That segment comes from `agentItemScope` (AgentItemScope.swift), which adds `.commandScope(segment:)` only when the internal environment value `\.agentCommandSystem` is set. With no value, the card gets no scope and binds nothing.
    - `\.agentCommandSystem` is internal. Only internal scopes set it: AgentCommandScope, AgentAttachmentScope, SideCardScope. The one public entry is `View.agentCommandScope(session:)`, which needs a `SessionModel`.
    - `SessionModel` (FoundationModelsACPClient) has no public init, so the demo cannot make a placeholder session for the sign-in time. A placeholder session would also be wrong: it would register the Session menu verbs (Cancel turn, etc.) for a session that does not exist.
    - A demo `.commandScope(segment:)` + `.commandSystem(_:)` (public EditorKit API) does not help: the cards still get no `agentElicitation:<id>` scope, so the nearest path does not end with the card segment.

    Conclusion: a connection-level agent command scope needs a kit change, for example a public `View.agentCommandScope(connection:)` that writes `\.agentCommandSystem` and `\.agentCommandScopeSegment` with a segment of its own (such as `agentConnection:<id>`) and a `.commandScope`, and that does nothing (or nests with no own mount) inside a session scope, so that the connection scope and a session scope never mount the same path. The task says "Demo only — the kit's public API should not need to change; if it must, stop and report", so the lane stopped with no code change.
  timestamp: 2026-12-10T03:39:57.510143+00:00
- actor: claude-code
  id: 01m9f0jmwkjyf6nf3cwb8pawsw
  text: |-
    ### implement — stuck
    - evidence: no files changed. Blocker: the card scope needs internal `\.agentCommandSystem` (AgentItemScope.swift), set only by `agentCommandScope(session:)` in public API; `SessionModel` has no public init. A connection-level scope needs a new public kit API.
    - next: a person decides whether to add `agentCommandScope(connection:)` (or similar) to the kit public API, then the demo applies it while no session is selected.
  timestamp: 2026-12-10T03:39:59.251292+00:00
- actor: claude-code
  id: 01m9f0kkeh0fn55y2fd8wvvjfa
  text: 'Decision (coordinator agentviewkit-0b, AgentViewKit owner): add the kit API. Public `View.agentCommandScope(connection:)` with a stable id (the id type of the connection, else `String`). It sets `\.agentCommandSystem` and `\.agentCommandScopeSegment` with the segment `agentConnection:<id>` and applies `.commandScope`. It registers no session commands; it only gives the request and elicitation cards a parent scope so their own Esc and Return bind. The segment kind differs from the session segment, so no mount conflict. The demo uses the connection scope only while no session is selected. Docs (ASD-STE100) tell a host not to nest the two scopes with the same id; if cheap, a connection scope inside a session scope does nothing (with a test). Tests: a hosted test (Esc and Return through HostedViewHarness.sendKey) and a unit test of the segment or path. README migration note and API docs update. Commit `feat(commands): a connection-level agent command scope for request cards with no session (^sg9614p)`.'
  timestamp: 2026-12-10T03:40:30.545739+00:00
- actor: claude-code
  id: 01m9ft282g8zqc5emwb0az4tmc
  text: |-
    Implementation landed (lane deck), commit 8feee2e7 on branch worktree-agent-af515dba67b4b4bdc (worktree .claude/worktrees/agent-af515dba67b4b4bdc, recreated from 043855c9 after the first worktree was auto-cleaned).

    Discoveries:
    - A landing on an elicitation card with a multi-line field (the default login schema: `code` with no maxLength) leaves the keyboard focus in the EditorInputTextView, so Esc/Return go to the text view. One-line fields are fine (all RequestCardKeysHostedTests use one-line fields). Filed as ^jsjt7y8. The new hosted tests use a one-line sign-in schema through the new `requestedSchema:` parameter of `ScriptedSession.openWithLoginElicitation`.
    - Build pins: IntegrationTests needs the Package.resolved pins of AgentViewKit-screenshot-deps (an unpinned FoundationModelsACPClient fails in SAHGraphQLEndpoint). The root pins of screenshot-deps have FolderWatch at 564c0b9, which has no `TestGate.Entry` (StatusLineWatchTests fails); the lane moved the local, gitignored FolderWatch pin to main 7239247. No pin file is committed.
  timestamp: 2026-12-10T11:05:24.816900+00:00
- actor: claude-code
  id: 01m9ft2bnnpmcwrh0xf2kw3cg2
  text: |-
    ### implement — changed
    - evidence: commit 8feee2e7, 9 files — Sources/AgentViewKit/Commands/AgentConnectionScope.swift (new), Sources/AgentViewKit/Commands/AgentCommandPlacement.swift, Sources/AgentViewKitTestSupport/ScriptedSessionRequests.swift, Examples/AgentViewKitDemo/AgentViewKitDemoFeature/ACPTabView.swift, Examples/AgentViewKitDemo/AgentViewKitDemoFeature/SessionThreadColumn.swift, README.md, ARCHITECTURE.md, Tests/AgentViewKitTests/Commands/AgentConnectionScopeTests.swift (new), IntegrationTests/.../HumanInTheLoop/ConnectionCommandScopeHostedTests.swift (new). Hosted filter ConnectionCommandScopeHostedTests: 3/3 pass (RED seen first: no card scope; nesting test RED before the guard). Demo xcodebuild: BUILD SUCCEEDED. Full unit run (SWIFT_BACKTRACE): 2687 tests / 329 suites pass, plus 61 / 13 pass, no warnings in changed files.
    - next: /review
  timestamp: 2026-12-10T11:05:28.501814+00:00
position_column: done
position_ordinal: ffffffffffa980
title: 'Demo ACP tab: the connection''s request deck gets keys with no session selected'
---
From card 7ppdv6f (895aebeb, 2026-12-09): in the demo's ACP tab, while no session is selected (for example during sign-in), the RequestDeck has no agent command scope, so its cards take no Esc/Return (the buttons still work). Give the connection deck a scope (a connection-level agent command scope) so a sign-in form also gets Esc (Cancel) and Return (Submit Answer). Demo only; hosts are told by the README migration note. #feature