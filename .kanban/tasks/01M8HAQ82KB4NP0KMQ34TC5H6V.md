---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8haqy5v80kqhp8ngsy8sf03
  text: 'EditorKit took the code work on its own card ^ejdff4s (editorkit-8f, 2026-11-28): one corner enum on the one selection code path (.step(radius), .points, .capsule, .concentric(minimumRadius:)), the palette row moves to .concentric, every other site keeps its exact corners. This card closes when EK lands it and the AgentViewKit gallery shows no change except where AVK uses the palette.'
  timestamp: 2026-11-28T15:00:25.403380+00:00
- actor: claude-code
  id: 01m8harn4pq5ey0tbg7ctdvjn9
  text: 'AVK side, after EK ^ejdff4s lands: AVK has its own radius wrapper `SurfaceCorners` (Sources/AgentViewKitStyle/Theme/SelectableSurface.swift: cases rounded(EditorStyle.Radius), square; statics card = .rounded(.large), pathChip = .rounded(.medium); radius(in:) gives a CGFloat that goes to EK''s raw cornerRadius forms at lines 272 and 335). For ONE decorator: remove SurfaceCorners.radius(in:) and the raw-radius calls, and pass EK''s new corner enum straight through (SurfaceCorners deleted or a typealias of the EK enum). Uses to move: .card 4, .pathChip 2, .rounded(step) 4 (ElicitationTabChip.swift:50, DiffView.swift:252, AgentRowList, ...). Then AVK root suite, IntegrationTests, and the gallery the same to the pixel except palette images.'
  timestamp: 2026-11-28T15:00:48.918487+00:00
- actor: claude-code
  id: 01m8hhqej0fb67fs3j24mhvr9y
  text: |-
    AVK migration to EK b10d886f (one corner enum `EditorStyle.SelectionCorners`). Findings and decisions:
    - EK `SelectionCorners.resolved(in:)` is `package`, so AVK cannot get a CGFloat from a SelectionCorners value. A copy of that resolve in AVK would be a second radius path. Thus the non-selection uses that need a number take a step (`EditorStyle.Radius`) and read `editorStyle.radii[step]`: `.surfaceFocusRing(_:)` now takes a step and calls EK `.scopeFocusRing(radius:)`; `AgentItemFocusLook.ring` and `AgentControlCorners.surface` take a step; `.changeHighlightEdge(corners:)` is removed (only `radius:` stays); AttachmentChip and ArtifactView keep a `radius` step; PermissionView and TranscriptSearchMarks read `radii[.large]`.
    - Removed: `SurfaceCorners` (with `.card`, `.pathChip`, `radius(in:)`), AVK `.selectionSurface(_:corners:)` (same name and type as EK's, so the call sites now use EK's), and AVK `.selectableSurface(_:radius:)` (a second radius form). The selection paths (`.selectableSurface`, `SelectableSurface`, `InspectorSelectable`, `AgentItemFocusLook.fill`, `AttachmentSurfaceCornersKey`) take `EditorStyle.SelectionCorners`.
    - AVK's removed `.selectionSurface` also set `.contentShape([.interaction, .focusEffect])` in the rounded shape; EK's public `.selectionSurface` sets no hit shape. Its two callers are buttons (EditorPlainButton tab chip, PathChip file chip) that already set their own hit shape and turn off the system focus effect, so the look does not change.
    - Hosts break on this change, and a typealias does not help (the members `.card`, `.rounded`, `.radius(in:)` go away): KanbanViewKit uses `SurfaceCorners.card.radius(in:)` (BoardDragDrop, BoardTaskPane, ColumnView, BoardView, BoardCardStatusEdge, BoardSurfaces) and `.changeHighlightEdge(corners: .card, ...)` (BoardSurfaces); SnapshotViewKit uses `.selectableSurface(_:isFocused:corners: .rounded(Self.radius))` (CheckpointRowSlot, CheckpointFileSlot). Testudo has no use.
  timestamp: 2026-11-28T17:02:29.440933+00:00
- actor: claude-code
  id: 01m8hjj8rmc93w39y6ndc59rx4
  text: |-
    ### implement — changed
    - evidence: commit 449e6150 (27 files: SelectableSurface.swift, ChangeHighlightEdge.swift, AgentViewKitStyle.docc, ARCHITECTURE.md, Docs/decisions/focus-audit.md, 18 AgentViewKit sources, 2 unit tests, 2 integration tests). EditorKit pins at b10d886f in root, IntegrationTests, ScreenshotTests. `swift build --build-tests` complete in root, IntegrationTests and ScreenshotTests. Root `swift test`: 2156 tests in 267 suites passed, and 58 tests in 12 suites passed, 0 issues.
    - next: the parent runs IntegrationTests and the gallery. KanbanViewKit and SnapshotViewKit must move off `SurfaceCorners` (see the comment before this one).
  timestamp: 2026-11-28T17:17:08.244128+00:00
- actor: claude-code
  id: 01m8hq2pwx8h8chtjjj8504s1q
  text: |-
    ### Acceptance evidence (AVK move to the one EditorKit selection decorator)
    - EditorKit b10d886f (card ^ejdff4s) has one decorator with only the corner enum and the concentric palette row.
    - AVK IntegrationTests: 1098 passed (5 known). Gallery: 47 passed. Root: 2156 + 58 passed.
    - AVK gallery against the earlier gallery: 379 PNGs are the same, 7 are different. No different image is a selection image (3 glass scroller-strip images, 4 thread/inspector screens with other changes).
    - Testudo 3baea0f, KanbanViewKit ebce553 and SnapshotViewKit 700fb57 use the new API.
  timestamp: 2026-11-28T18:36:01.309834+00:00
- actor: claude-code
  id: 01m8hq2rwckfffb36p4egdd4fj
  text: |-
    ### review — findings
    - evidence: review sha 95627ced..449e6150; 1 finding (1 confirmed, 0 refuted) — Sources/AgentViewKitStyle/Theme/SelectableSurface.swift:71 reuse/reuse
    - next: remove the second overload selectableSurface(_:isFocused:corners:); give selectableSurface(_:corners:) the parameter isFocused: Bool = false. The card stays in review.
  timestamp: 2026-11-28T18:36:03.340941+00:00
- actor: claude-code
  id: 01m8hr893e0dy5f1am8597xnrs
  text: |-
    ### implement — changed
    - evidence: commit b5f18094. 5 files: Sources/AgentViewKitStyle/Theme/SelectableSurface.swift (one `selectableSurface(_ isSelected: Bool, isFocused: Bool = false, corners:)`; the overload `selectableSurface(_:corners:)` is removed), AgentViewKitStyle.docc/AgentViewKitStyle.md (symbol links), Sources/AgentViewKit/Lists/AgentRowList.swift (comment), Docs/decisions/focus-audit.md, ARCHITECTURE.md. Review finding SelectableSurface.swift:71 reuse is checked. `swift build --build-tests` passes in root, IntegrationTests and ScreenshotTests (after `swift package update EditorKit`; no change to Package.resolved). Root `swift test`: 2156 tests in 267 suites pass, 58 tests in 12 suites pass, 0 issues. SnapshotViewKit calls `.selectableSurface(isSelected, isFocused: isFocused, corners:)`, and this call shape is the same. No IntegrationTests run.
    - note: a kanban `update task` on this card returned the full board plan (188,625 characters), and the tool put it in a file. This is tool friction.
    - next: review
  timestamp: 2026-11-28T18:56:32.366348+00:00
- actor: claude-code
  id: 01m8hrbyp8wsggdydsf1w2hdxy
  text: |-
    ### review — clean
    - evidence: review sha c0d35fff..b5f18094: 0 findings, 0 confirmed, 0 refuted (7 attempted, 0 failed); 2 files reviewed, 3 Markdown files have no validator. The one earlier finding (SelectableSurface.swift:71 reuse/reuse) is checked.
    - next: none. The card is in done.
  timestamp: 2026-11-28T18:58:32.776943+00:00
position_column: done
position_ordinal: ffffffffc780
title: 'EditorKit: one selection surface with only an enum radius, and a concentric radius so the palette row follows the palette panel'
---
## What

User request (2026-11-28), on `/Users/wballard/Library/Caches/EditorKit/screenshot-check/screens/command-palette-light.png`: the selection background of the command palette row ("Add Card") has a smaller corner radius than the palette panel and the search field (near capsule), so the selection does not follow the radius of the palette. The user: "our selection background needs to be ONE shared decorator, and have an enum option for it's radius. please god do not make duplicate code to make this right i do not want you breaking other selections."

The code is in the EditorKit repo (`/Users/wballard/github/swissarmyhammer/EditorKit`, owner session editorkit-8f). It already has one shared decorator, `selectionSurface` in `Sources/EditorStyle/SelectionSurface.swift`, but with two radius forms:
- `.selectionSurface(_:radius: EditorStyle.Radius)` (line 141), enum `EditorStyle.Radius` in `Sources/EditorStyle/EditorStyle.swift:180` with `small`, `medium`, `large`, `window`;
- `.selectionSurface(_:cornerRadius: CGFloat)` (line 160), and the same pair in `.selectableItem(isSelected:radius:)` / `.selectableItem(isSelected:cornerRadius:)` and `selectableItemSurface(isSelected:isFocused:cornerRadius:)` of `EditorCommandsUI` (about 10 call sites with a raw `cornerRadius`).
The palette row uses `radius: .large` (`Sources/EditorSwiftUI/PaletteComponents.swift:526`, `:589`); the panel has a larger radius, so the corners do not nest.

Change:
1. Keep ONE decorator and ONE radius parameter: the enum. Remove the raw `cornerRadius: CGFloat` forms, and move their call sites to enum cases (add a case only where no case gives the same value today, for example `.none` for 0).
2. Add an enum case for a radius that follows its container: concentric with the container radius minus the inset of the row (for example `.concentric(container: EditorStyle.Radius, inset: CGFloat)` or a value that reads the container shape from the environment). The palette row uses it, so its corners nest in the palette panel.
3. No other selection changes its look. No new copy of the selection drawing.

## Acceptance Criteria

- [ ] `SelectionSurface.swift` and `EditorCommandsUI` have no selection API that takes a raw `CGFloat` radius; every call site uses an `EditorStyle.Radius` case.
- [ ] The palette row selection has the concentric radius: its corners nest in the palette panel in the gallery image, light and dark.
- [ ] Every other gallery image of EditorKit and of AgentViewKit is the same to the pixel as before (only the palette images change).

## Tests

- [ ] EditorKit unit test: the concentric case resolves to the container radius minus the inset (and to 0 when the inset is larger), for each container case.
- [ ] EditorKit unit test: the palette row's selection shape has the concentric radius of the panel.
- [ ] EditorKit gallery before and after: only the command palette images change; AgentViewKit gallery the same to the pixel.
- [ ] EditorKit `swift test` and the AgentViewKit root `swift test` pass with 0 issues.

## Workflow

- Use `/tdd`: write failing tests first, then implement to make them pass. #editorkit

## Review Findings (2026-11-28 12:32)

> Scope: `review sha 95627ced..449e6150` — reviewed the diffs only — lines this change added or modified. 24 file(s) reviewed, 3 not reviewed.

> 3 file(s) not reviewed — no validator matched:
> - `ARCHITECTURE.md` — no validator matches this file
> - `Docs/decisions/focus-audit.md` — no validator matches this file
> - `Sources/AgentViewKitStyle/AgentViewKitStyle.docc/AgentViewKitStyle.md` — no validator matches this file

- [x] `Sources/AgentViewKitStyle/Theme/SelectableSurface.swift:71` `reuse/reuse` — The new `selectableSurface(_:isFocused:corners:)` overload repeats the body of the existing `selectableSurface(_:corners:)` overload and differs only by one argument. `SelectableSurface.init` already defaults `isFocused` to `false`, so the existing function could take `isFocused: Bool = false` and forward it. A second public entry point duplicates the capability and must be kept in step with the first. Extend the existing function instead of adding a parallel one: `public func selectableSurface(_ isSelected: Bool, isFocused: Bool = false, corners: EditorStyle.SelectionCorners) -> some View`. Remove the second overload, and keep the call sites that pass `isFocused:` working through the default argument.
