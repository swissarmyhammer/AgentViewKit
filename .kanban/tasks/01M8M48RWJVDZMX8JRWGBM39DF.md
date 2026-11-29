---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8m4qxsbmstbdnsg989ektz6
  text: 'Research: ThreadMinimapView.body reads `session.transcript` and makes ticks, row keys, band and the scrub from that one list. Thus a filter of the list (new `ThreadMinimapView.tickEntries(of:)`) removes the tick and keeps the scrub on the correct row, because the scrub keys come from the same list. ThreadExporter.messageText(of:) gives nil only when no text block is for the user; a white-space text block gives a section with no visible text. A `drawsNoRow` guard there removes the section, and `hasMessageText(in:)` uses the same function, so Copy Thread availability agrees.'
  timestamp: 2026-11-29T17:13:16.843040+00:00
- actor: claude-code
  id: 01m8m53srqr9827wg4b27g8wz3
  text: |-
    ### implement — changed
    - evidence: 3 files — Sources/AgentViewKit/Thread/ThreadMinimapView.swift (new `tickEntries(of:)`, used by `body`), Sources/AgentViewKit/Items/ThreadExporter.swift (`messageText(of:)` skips `drawsNoRow`), Tests/AgentViewKitTests/Thread/BlankAgentMessageMarkTests.swift (4 tests; RED 4 failed, GREEN 4 passed). Full headless `swift test`: 2225 tests in 275 suites and 58 tests in 12 suites passed, 0 failures, no warnings from the kit sources. Commit b717d4cd on branch worktree-agent-ae0d5097415cb43da (not pushed, not merged).
    - next: /review
  timestamp: 2026-11-29T17:19:45.943545+00:00
- actor: claude-code
  id: 01m8m5dc2h4sgefhw0hywagg7p
  text: |-
    ### review — stuck
    - evidence: `review sha 11c78d21..b717d4cd` — counts findings 0, confirmed 0, refuted 1, attempted 7, failed 0, skipped 0. Five `code-hygiene` tool rules (disallowed-constructs-swift, function-length-swift, idioms-swift, magic-numbers-swift, missing-docs-swift) found no file at Tests/AgentViewKitTests/Thread/BlankAgentMessageMarkTests.swift. The `sah` server reads the main checkout, not the worktree agent-ae0d5097415cb43da. A `repo` and a `cwd` argument did not change this.
    - next: A person merges b717d4cd into the main checkout (or opens a session in the worktree) and runs `/review ^gbm39df 11c78d21..b717d4cd` again. The card stays in review.
  timestamp: 2026-11-29T17:24:59.601635+00:00
- actor: claude-code
  id: 01m8m5sf8p418j3mx10nh1pj7e
  text: |-
    ### review — clean
    - evidence: review sha 11c78d21..b717d4cd from the main checkout (b717d4cd is merged). 3 files reviewed, 0 not reviewed. 7 attempted, 0 failed, 0 skipped. 0 findings, 0 confirmed, 0 refuted. No tool rule declined a file. The Blocker item is ticked.
    - next: none. The task is in done.
  timestamp: 2026-11-29T17:31:36.086745+00:00
position_column: done
position_ordinal: ffffffffce80
title: No minimap tick and no copy section for an agent message with no text
---
## What

^q7kf9yw makes an agent message with no text for the user draw no row (`TranscriptEntry.drawsNoRow`). Two other views still show such a message:

- `ThreadMinimapView` draws one tick for each transcript entry, so a usage-only message has a tick with no row.
- `ThreadExporter` (Copy Thread) can write an empty Assistant section for a message of white space.

## Acceptance Criteria

- [x] The minimap shows no tick for an entry that draws no row, and the scrub still goes to the correct row.
- [x] Copy Thread writes no section for an agent message with no text.

## Tests

- Unit tests of the tick list and of the exported text, headless.

## Workflow

- TDD. Headless `swift test` only.

## Review Findings (2026-11-29 11:20)

> Scope: `review sha 11c78d21..b717d4cd` — reviewed the diffs only — lines this change added or modified. 3 file(s) reviewed, 0 not reviewed.

> ⚠️ tool rule 'code-hygiene/disallowed-constructs-swift' declined an item — it judged the rest of the code, and this it could not judge:
> disallowed-constructs-swift found no file at Tests/AgentViewKitTests/Thread/BlankAgentMessageMarkTests.swift, so its constructs are unread

> ⚠️ tool rule 'code-hygiene/function-length-swift' declined an item — it judged the rest of the code, and this it could not judge:
> function-length-swift found no file at Tests/AgentViewKitTests/Thread/BlankAgentMessageMarkTests.swift, so its bodies are unread

> ⚠️ tool rule 'code-hygiene/idioms-swift' declined an item — it judged the rest of the code, and this it could not judge:
> idioms-swift found no file at Tests/AgentViewKitTests/Thread/BlankAgentMessageMarkTests.swift, so its declarations are unread

> ⚠️ tool rule 'code-hygiene/magic-numbers-swift' declined an item — it judged the rest of the code, and this it could not judge:
> magic-numbers-swift found no file at Tests/AgentViewKitTests/Thread/BlankAgentMessageMarkTests.swift, so its literals are unread

> ⚠️ tool rule 'code-hygiene/missing-docs-swift' declined an item — it judged the rest of the code, and this it could not judge:
> missing-docs-swift found no file at Tests/AgentViewKitTests/Thread/BlankAgentMessageMarkTests.swift, so its declarations are unread

### Blocker (2026-11-29 11:22)

- [x] The review engine did not run from the worktree `.claude/worktrees/agent-ae0d5097415cb43da`. The `sah` MCP server reads files from the main checkout. The commit b717d4cd is not in the main checkout. Thus five `code-hygiene` tool rules did not read `Tests/AgentViewKitTests/Thread/BlankAgentMessageMarkTests.swift`, and the tool rules read the old text of `ThreadExporter.swift` and `ThreadMinimapView.swift`. The review is not complete. A person must decide: merge b717d4cd into the main checkout and run the review again, or run the review from a session that has its root in the worktree.