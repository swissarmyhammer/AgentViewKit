---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8pcjrr2nt0n3ce9z4ms52rh
  text: |-
    Research done. Discoveries:
    - The header of a tool call is `ToolCallToggle` (an EditorKit `EditorPlainButton` around the kind symbol, the title, the status symbol and the disclosure symbol). The live row (`ToolCallHeader`) and the flat form of a static row (`TranscriptChromeLine.view`, case `.toolCallHeader`) both show it.
    - The chrome rule of a tool call (`TranscriptRowChrome.toolCall`) takes the height of the header as the largest of the button text, the kind symbol, the status symbol and the disclosure symbol.
    - `TranscriptRowContent.toolCall` gives a body only when the call is expanded. `TranscriptRowHeights.copy` makes the content with the `isExpanded` of the store and the message footer of the cache.
    - `TranscriptRowCacheSetup` holds the environment values that make a new cache. A new field there makes a change of the value make a new cache, so the heights are measured again.
    Plan: a public `EnvironmentValues.toolCallOutputHidden` and `View.toolCallOutputHidden(_:)`. `TranscriptToolCallHeader` gets `isExpandable`. A header that cannot expand shows its content with no button and no disclosure symbol, in the caption font of the button tokens, so its height stays the height of the chrome rule. The cache takes the value through `makeCache`, `TranscriptRowHeights.init` and `TranscriptRowContent.init`.
  timestamp: 2026-11-30T14:08:45.314314+00:00
- actor: claude-code
  id: 01m8pdht3gj8dedkyzkpqpeyed
  text: |-
    ### implement — changed
    - evidence: commit a1b09bb0 on branch worktree-agent-a9ad85f1141e8baf3 (worktree .claude/worktrees/agent-a9ad85f1141e8baf3). 14 files: Sources/AgentViewKit/Items/ToolCallView.swift, Sources/AgentViewKit/Thread/{TranscriptFlatRow,TranscriptRowChrome,TranscriptRowContent,TranscriptRowHeights,TranscriptRowNode,TranscriptStaticRowHeights}.swift, Tests/AgentViewKitTests/Items/ToolCallOutputHiddenTests.swift (new), Tests/AgentViewKitTests/Thread/ToolCallOutputHiddenHeightTests.swift (new), Tests/AgentViewKitTests/Thread/{TranscriptFlatRowTests,TranscriptRowCacheSetupTests,TranscriptRowHeightBed,TranscriptRowHeightsTests,TranscriptRowMeasureTests}.swift.
    - RED: the new tests did not compile (no member `toolCallOutputHidden`). GREEN: `swift test --filter "ToolCallOutputHiddenTests|ToolCallOutputHiddenHeightTests|TranscriptRowCacheSetupTests"` gave 8 tests in 3 suites passed. Full `swift test`: 2245 tests in 278 suites passed, and 58 tests in 12 suites passed. 0 failures. No warnings in Sources or Tests.
    - Public API: `EnvironmentValues.toolCallOutputHidden: Bool` (default false) and `View.toolCallOutputHidden(_ hidden: Bool) -> some View`. `TranscriptRowContent.init` has a new `toolCallOutputHidden: Bool = false` argument, and `TranscriptRowHeights.init` has a new `toolCallOutputHidden: Bool = false` argument.
    - Design: `TranscriptToolCallHeader.isExpandable`. A header that cannot expand is `ToolCallStillHeader`: the label with no button and no disclosure symbol, in the font and tint of the button tokens, so its height is the height of the chrome rule (the height test passes with exact tolerance). The change to TranscriptStaticRowHeights.swift is small: one setup field, one makeCache argument and one environment read.
    - next: /review.
  timestamp: 2026-11-30T14:25:42.512810+00:00
- actor: claude-code
  id: 01m8pds3n06q3y1qn48wcmayeg
  text: |-
    ### review — findings
    - evidence: review sha 6ad1dec0..a1b09bb0; 4 findings (4 confirmed, 3 refuted) — Sources/AgentViewKit/Items/ToolCallView.swift:396, Sources/AgentViewKit/Items/ToolCallView.swift:474, Sources/AgentViewKit/Thread/TranscriptFlatRow.swift:536, Sources/AgentViewKit/Thread/TranscriptRowNode.swift:121
    - next: correct the 4 findings in the dated Review Findings section, then review again.
  timestamp: 2026-11-30T14:29:41.664923+00:00
- actor: claude-code
  id: 01m8pe3ddykxfv9p7mhqtzdta0
  text: |-
    ### implement — changed
    - evidence: commit 6b21a0535af78bd5ae81521a517efde2c9b304ac on worktree-agent-a9ad85f1141e8baf3. All 4 review findings are corrected, and I ticked them:
      - TranscriptRowNode.swift: `TranscriptToolCallHeader.Disclosure` (hidden, collapsed, expanded) replaces the two Bools isExpanded and isExpandable.
      - The one rule `Disclosure(isExpanded:outputHidden:)` is called by ToolCallView and by TranscriptRowContent.
      - `ToolCallHeaderControl(header:title:identifier:action:)` holds the one choice between ToolCallToggle and ToolCallStillHeader. ToolCallHeader and TranscriptChromeLine.view call it, and the copy in TranscriptFlatRow.swift is deleted.
    - RED: the new Disclosure tests did not compile. GREEN: 7 tests in 2 suites passed. Full `swift test`: 2247 tests in 278 suites passed, and 58 tests in 12 suites passed. 0 failures, no warnings in Sources or Tests.
    - next: /review.
  timestamp: 2026-11-30T14:35:19.358914+00:00
- actor: claude-code
  id: 01m8pek919ynbm2vwfpmxdz5qr
  text: |-
    ### review — clean
    - evidence: review sha a1b09bb0..6b21a053 — 0 findings, 0 confirmed, 3 refuted; 7 files reviewed. All 4 prior findings are ticked.
    - next: none. The card is in done.
  timestamp: 2026-11-30T14:43:59.145452+00:00
position_column: done
position_ordinal: ffffffffd080
title: Tool call rows with no output (.toolCallOutputHidden)
---
## What
Brief: /Users/wballard/github/swissarmyhammer/.briefs/chat-filters/AgentViewKit-chat-filters-2026-11-30.md, item 2 (from TestudoApp ^5pmy2f6).

Add `public func toolCallOutputHidden(_ hidden: Bool) -> some View` with an environment value.
- `Sources/AgentViewKit/Items/ToolCallView.swift`: when the value is true, the row shows the header (title, kind symbol, status) and its waiting status only. No `ToolCallBody`, no expand control.
- `Sources/AgentViewKit/Thread/TranscriptStaticRowHeights.swift`: the value goes into the chrome rules of the height cache, so the heights stay exact.

## Acceptance Criteria
- [ ] With `.toolCallOutputHidden(true)`, an expanded tool call row shows no body and no expand control.
- [ ] The static height of such a row equals its measured height.

## Tests
- [ ] Headless tests in `Tests/AgentViewKitTests/Items/`: no body and no expand control when hidden; the default still shows the body.
- [ ] A height cache test: the cached height equals the measured height with the value true.
- [ ] `swift test` is green.

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass. #chat-filters

## Review Findings (2026-11-30 08:26)

> Scope: `review sha 6ad1dec0..a1b09bb0` — reviewed the diffs only — lines this change added or modified. 14 file(s) reviewed, 0 not reviewed.

- [x] `Sources/AgentViewKit/Items/ToolCallView.swift:396` `duplication/duplication` — The rule that a call with hidden output is never expanded is written twice: here, and in the row content rule. The height cache reads the same value through the row content. If one copy changes, the live row and the measured height can disagree. Add one shared function, for example `ToolCallView.shownExpanded(_ expanded: Bool, outputHidden: Bool) -> Bool`, or a property on TranscriptToolCallHeader. Call it from both sites so the rule exists in one place.
- [x] `Sources/AgentViewKit/Items/ToolCallView.swift:474` `duplication/duplication` — The choice between the expandable button and the static header is written twice: here, and in the flat-row picture of the header. Both branches pick ToolCallToggle when the header can expand and ToolCallStillHeader when it cannot. If one site changes, the live row and the flat-form picture can disagree. Add one shared view, for example `ToolCallHeaderControl(header:title:action:)`, that holds this branch. Call it from ToolCallHeader here and from TranscriptChromeLine.view in TranscriptFlatRow.swift. Keep the action as a parameter, so the live row passes the store toggle and the picture passes an empty closure.
- [x] `Sources/AgentViewKit/Thread/TranscriptFlatRow.swift:536` `duplication/duplication` — The same expandable or static header choice is repeated here. It copies the branch in ToolCallHeader, so a change to one copy may not reach the other. Replace this branch with the shared header control proposed for ToolCallView.swift, so both sites call one function. Delete this copy.
- [x] `Sources/AgentViewKit/Thread/TranscriptRowNode.swift:121` `swift/state-modeling` — TranscriptToolCallHeader holds two Bool flags, isExpanded and isExpandable. The pair can hold a state the code never means: isExpanded true with isExpandable false. The header has no valid meaning for that pair, yet the type can hold it. Derive the expanded state from the expandable state, so no impossible pair can be built. For example, store an enum such as `enum Disclosure { case hidden, collapsed, expanded }` in place of the two Bools, or compute isExpanded as `isExpandable && expandedFlag` inside the header. Keep the one source of truth for each state.
