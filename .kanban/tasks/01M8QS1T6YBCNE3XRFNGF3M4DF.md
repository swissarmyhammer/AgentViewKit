---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8qsc7ah3mmee5dr4pshygqm
  text: 'Research: `TranscriptItemDecorationSlot` is applied in two places. `ItemRow` applies it to the real row. `TranscriptStaticRow` applies it to `TranscriptFlatRow`, inside `.environment(\.transcriptSlotForm, slotForm)`. An `ItemRow` can also show inside a static row that keeps its real views, and then the environment slot form is `.still`. The card says that real rows (`ItemRow`) get `decorate`, so the slot gets its form as a stored property (ItemRow gives `.real`, the flat row gives its slot form), not from the environment. Plan: keep the public key `transcriptItemDecoration` (type unchanged) as a computed property over one internal entry that holds the two closures. A set of the public key sets both closures, so an inner one-closure modifier replaces an outer two-closure modifier. Tests: new file TranscriptMovingItemDecorationTests.swift; StaticRowHost gets `hostModifiers` so a test can apply the public modifiers inside the host environment.'
  timestamp: 2026-12-01T03:11:36.785994+00:00
- actor: claude-code
  id: 01m8qtd8j6bfg8xrt9bdfdpzmv
  text: 'Implementation: TDD. RED was a compile failure of the new tests: "extra trailing closure passed in call" (no overload yet). GREEN: TranscriptMovingItemDecorationTests passes, 5 tests (17 cases). Design: internal `TranscriptItemDecorations { full, moving }` in the environment (`transcriptItemDecorations`). The public `transcriptItemDecoration` key keeps its type and is now a computed property: get gives `full`, set gives the same closure for both forms, so an inner one-closure modifier replaces an outer two-closure modifier (test anInnerOneClosureDecorationReplacesTheMovingDecorationOfAnOuterOne). `TranscriptItemDecorationSlot` gets a `form`: `ItemRow` gives `.real` (also inside a static row that keeps its real views), the flat row gives its slot form. StaticRowHost gets `hostModifiers`, applied inside the host environment values, so tests use the public modifiers. Full `swift test`: 2278 tests in 282 suites passed, and 58 tests in 12 suites passed; no warnings from the package sources (only the mlx C++ and build-system warnings of dependencies). Commit 1618710cc324009d318826dfa3ce895468b516d9 on branch worktree-agent-a0db7685d4272db68.'
  timestamp: 2026-12-01T03:29:39.398674+00:00
- actor: claude-code
  id: 01m8qtdd68fjh047d446hk7fw2
  text: |-
    ### implement — changed
    - evidence: 5 files — Sources/AgentViewKit/Thread/TranscriptItemDecoration.swift, Sources/AgentViewKit/Thread/ItemRow.swift, Sources/AgentViewKit/Thread/TranscriptStaticRow.swift, Tests/AgentViewKitTests/Thread/StaticRowHost.swift, Tests/AgentViewKitTests/Thread/TranscriptMovingItemDecorationTests.swift; commit 1618710cc324009d318826dfa3ce895468b516d9; swift test: 2278 tests in 282 suites passed, 58 tests in 12 suites passed, no warnings
    - next: /review
  timestamp: 2026-12-01T03:29:44.136626+00:00
- actor: claude-code
  id: 01m8qth5dwae9wh4dhqg2g7407
  text: |-
    ### review — clean
    - evidence: review sha 659c1d0e..1618710c — 5 files reviewed, 0 not reviewed; counts: findings 0, confirmed 0, refuted 0, attempted 7, failed 0, skipped 0.
    - note: 5 tool rules (code-hygiene/disallowed-constructs-swift, function-length-swift, idioms-swift, magic-numbers-swift, missing-docs-swift) did not read Tests/AgentViewKitTests/Thread/TranscriptMovingItemDecorationTests.swift. The tool rules look for the file in the main checkout, not in the worktree. The file is new in this change, so it is not in the main checkout yet. The other validators reviewed the file.
    - next: none. The task is in done.
  timestamp: 2026-12-01T03:31:47.260593+00:00
position_column: done
position_ordinal: ffffffffd680
title: 'transcriptItemDecoration(_:moving:): a light decoration for the still pictures of moving rows'
---
## What
The real Testudo chat scrolls at 1928–2142 ms per flick (bench ScrollProfileBench, full, "Monday Stocks"). A local cut test shows that the row decoration (Testudo `selectableChatItem`: ring, focus click, three `.commandClick`, context menu, item commands) on the still pictures of moving rows costs about 400 ms per flick: with no decoration on the `.still` flat rows only, the figure is 1534–1805 ms. The decoration on real rows costs almost nothing.

Add an additive overload in `Sources/AgentViewKit/Thread/TranscriptItemDecoration.swift`:

```swift
public func transcriptItemDecoration<Decorated: View, Moving: View>(
  @ViewBuilder _ decorate: @escaping @MainActor (TranscriptEntry, FocusSegment, AnyView) -> Decorated,
  @ViewBuilder moving: @escaping @MainActor (TranscriptEntry, FocusSegment, AnyView) -> Moving
) -> some View
```

- `moving` decorates the flat row of `TranscriptStaticRow` (`Sources/AgentViewKit/Thread/TranscriptStaticRow.swift`) only while its slot form is `.still` (the rows move).
- `decorate` decorates the real rows (`ItemRow`) and the flat rows in the `.waiting` form (at rest, a press makes the row real), so a row at rest keeps all its commands.
- The one-closure form keeps its behavior: the same closure for all forms.
- Store the two closures in the environment (one value with two closures, or two keys). `TranscriptItemDecorationSlot` picks the closure from the slot form of the row.
- Update the DocC of both overloads: a moving picture takes no click while it moves; a press stops the scroll and the row comes to rest with the full decoration.

## Acceptance Criteria
- [ ] With the overload, a `.still` flat row shows only the `moving` decoration, and a `.waiting` flat row and a real row show only the `decorate` decoration.
- [ ] With the one-closure form, all three forms show the one decoration (no change).
- [ ] The public API docs name the two closures and when each applies.

## Tests
- [ ] New tests in `Tests/AgentViewKitTests/` (next to the existing decoration tests of ^j4dwm2g): a hosted thread with a decoration that adds a marker view or trait per closure; force the `.still` form and the `.waiting` form, and check which marker each row has. RED first.
- [ ] A test that the one-closure form still decorates the `.still` flat row.
- [ ] `swift test` in the package: green, no warnings.

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass.
#perf