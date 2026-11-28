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
position_column: todo
position_ordinal: '8880'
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