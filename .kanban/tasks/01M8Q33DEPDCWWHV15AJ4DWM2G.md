---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8q38t5ejgdysbdqby497zv9
  text: |-
    Research:
    - The thread row is `TranscriptRowElement` -> `ItemRow` (live view) wrapped in the `TranscriptStaticRow` modifier. The static form of a row has two forms: the views of the real row (the content, thus `ItemRow`), or the flat form `TranscriptFlatRow` (one view of pictures) in place of `ItemRow`.
    - Thus the decoration goes in two places: around the body of `ItemRow` (the live row and the static form that keeps the real views), and around `TranscriptFlatRow` in `TranscriptStaticRow` (the still picture). Each row form then has the decoration one time.
    - `TranscriptEntry.itemScopeSegment` (internal, in TranscriptStaticRow.swift) gives the segment of each row kind; `ItemRow.scoped` now gives each kind an item scope of AgentViewKit, so Testudo can use this segment and drop its own `AppScope.chatEntry` scope.
    - `transcriptRowsHaveDefaultLook` reads `hasItemViewOverride`; a new separate environment key keeps it true.
    - Test beds: `StaticRowHost.makeCached` (flat form), `TranscriptRowHeightBed.expectCachedHeightMatchesTheMountedRow` (cached height vs mounted height), `UnorderedWindow.mount` (never ordered in).
  timestamp: 2026-11-30T20:45:16.334307+00:00
- actor: claude-code
  id: 01m8q4a1f1x1qgkz2mq2v2rwve
  text: |-
    ### implement — changed
    - evidence: commit 26f78b77 on branch worktree-agent-a111dcaa0f312af6e (worktree .claude/worktrees/agent-a111dcaa0f312af6e). 8 files: Sources/AgentViewKit/Thread/TranscriptItemDecoration.swift (new), ItemRow.swift, TranscriptStaticRow.swift, TranscriptStaticRowHeights.swift (doc), README.md, Tests/AgentViewKitTests/Thread/TranscriptItemDecorationTests.swift (new), StaticRowHost.swift, TranscriptRowHeightBed.swift.
    - API: `public typealias TranscriptItemDecoration = @MainActor (TranscriptEntry, FocusSegment, AnyView) -> AnyView`; `@Entry public var transcriptItemDecoration: TranscriptItemDecoration?`; `public func transcriptItemDecoration<Decorated: View>(@ViewBuilder _ decorate: @escaping @MainActor (_ entry: TranscriptEntry, _ itemScope: FocusSegment, _ row: AnyView) -> Decorated) -> some View`.
    - where: `TranscriptItemDecorationSlot` wraps the body of `ItemRow` (outermost, after the accessibility identifier) and the `TranscriptFlatRow` branch of `TranscriptStaticRow`. Each form of a row has the decoration one time. The override API did not change.
    - TDD: RED 1 = compile (no API). RED 2 = API only, not wired: 2 behavior tests failed (row of each kind, flat form). GREEN: 6 tests / 17 cases pass.
    - full swift test: 2265 tests in 280 suites, 12 issues, all `profile "small" did not resolve` in DemoAgentTests, RecordedNestedResumeTests, RecordedSessionsAgentTests (also with the sandbox off). Not from this diff: new card ^bdb7yrt. Second run: 58 tests in 12 suites passed. 0 compiler warnings from the change.
    - Testudo: replace the ten overrides of `selectableChatItems()` with `.transcriptItemDecoration { _, segment, row in row.selectableChatItem(segment) }`. `selectableChatEntry` and `AppScope.chatEntry` are not necessary: the kit now gives each row kind its item scope.
    - next: /review.
  timestamp: 2026-11-30T21:03:25.153277+00:00
- actor: claude-code
  id: 01m8q4kadzys5ewmq1kdsmkvnt
  text: |-
    ### review — clean
    - evidence: review sha 26f78b77~1..26f78b77 — 0 findings, 0 confirmed, 1 refuted; 7 files reviewed; README.md not reviewed (no validator matches it).
    - next: none. The card is in done.
  timestamp: 2026-11-30T21:08:29.247188+00:00
position_column: done
position_ordinal: ffffffffd280
title: A row decoration that keeps the fast scroll path (.transcriptItemDecoration)
---
## What
From ^tkd007j (real-host bench, 2026-11-30): Testudo's `selectableChatItems()` (TestudoApp `Sources/SAHKit/Chat/ChatAreaView.swift:230`) replaces the view of each row kind to add selection. Any item view override sets `hasItemViewOverride`, so `transcriptRowsHaveDefaultLook` is false (`Sources/AgentViewKit/Thread/TranscriptStaticRowHeights.swift:374`): the thread has no row height cache and no still pictures of moving rows. In the bench this costs about 1.3 s of main-thread time per 7 flicks and gives 58–75 ms hitches. Testudo agreed this API shape (testudoapp-4f).

Add `public func transcriptItemDecoration<D: View>(_ decorate: @escaping (TranscriptEntry, <item scope segment type>, AnyView) -> D) -> some View` (exact types are your choice; one environment value):
- The kit applies the decoration around the row of each entry kind: the default view, and also the still picture of a moving row, so a selection ring does not blink during a scroll.
- The closure gets the entry and the item scope segment of the row (the existing `itemScopeSegment` of each row kind in `ItemRow.swift` / `TranscriptStaticRow.swift`, `AgentScopeKind`).
- A decoration is NOT a view override: it does not set `hasItemViewOverride`, the height cache and the still pictures stay on. Document that a decoration must not change the size of the row.
- Keep the existing view override API working.

## Acceptance Criteria
- [ ] With only `.transcriptItemDecoration`, `transcriptRowsHaveDefaultLook` is true and the thread has a height cache.
- [ ] The decoration wraps the live row and the still picture of each row kind, with the item scope segment of the row.
- [ ] The cached heights equal the measured heights with a decoration that adds an overlay.
- [ ] The old override API still compiles and works.

## Tests
- [ ] Headless tests in `Tests/AgentViewKitTests/Thread/`: default look true with a decoration; the closure gets each row kind with its segment; the cached height equals the measured height with an overlay decoration; a static (moving) row shows the decoration.
- [ ] `swift test` is green.

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass. #scroll-perf