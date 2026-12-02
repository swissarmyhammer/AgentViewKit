---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8vmha6x34bvkvbz9fzyg7g7
  text: |-
    ### implement — changed
    - evidence: moved 4 files (6 suites) to IntegrationTests and renamed them *HostedTests: Thread/ConversationBottomBarHostedTests, ConversationFirstLayoutHostedTests, ConversationShortListHostedTests; Sessions/SessionBreadcrumbHostedTests (SessionBreadcrumb, ToolCallOpenSession, SessionStatus). The shared helper PendingRunLoopBlocks moved to Sources/AgentViewKitTestSupport (public). No file under Tests/ uses HostedViewHarness or makeHostedWindow; the 3 other NSWindows in Tests are never ordered in. Root swift test with no skip: 2360 passed. IntegrationTests builds.
    - next: commit and push; run the moved suites in IntegrationTests after the GO at 10:00, then close the card.
  timestamp: 2026-12-02T15:03:58.429943+00:00
- actor: claude-code
  id: 01m8vrh457sa7bs2vqxm7t8mmj
  text: |-
    ### test — green
    - evidence: in the GO slot on 2026-12-02, IntegrationTests `swift test --filter` for the six moved suites: 30 tests in 6 suites passed. Root swift test (no skip): 2360 passed and opens no hosted window.
  timestamp: 2026-12-02T16:13:46.535123+00:00
position_column: done
position_ordinal: fffffffff080
title: Move the unit test suites that open a window into IntegrationTests
---
## What
The user (2026-12-02, via testudoapp-4f): "tests that steal focus and do UI must be INTEGRATION tests, just don't run those now". The root package `swift test` runs only the unit tests. A suite that opens a window (EditorKit `HostedViewHarness` or `makeHostedWindow`) is in the wrong package.

Root suites that open a window today:
- `ConversationBottomBarTests`, `ConversationFirstLayoutTests`, `ConversationShortListTests` (in `Tests/AgentViewKitTests/Thread/`)
- `SessionBreadcrumbTests`, `SessionStatusTests`, `ToolCallOpenSessionTests` (in the files of `Tests/AgentViewKitTests/` that use `HostedViewHarness`)

Move each suite to `IntegrationTests/Tests/IntegrationTests/` (same tests, same names, with a `HostedTests` name where that is the package style). Move a helper only it uses with it. Keep the tests that need no window in the root package. `ControlProbe` (a window that is never ordered in) is not a hosted window and stays in the unit tests.

No new SwiftPM targets.

## Acceptance Criteria
- [ ] No file under `Tests/` uses `HostedViewHarness` or `makeHostedWindow`.
- [ ] The moved tests run in IntegrationTests and pass (needs a GO window slot from testudoapp-4f).
- [ ] The root `swift test` passes with no `--skip`.

## Tests
- [ ] `swift test` in the root package: green.
- [ ] `cd IntegrationTests && swift build --build-tests`: builds. The run waits for a GO slot.

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass. #test #refactor