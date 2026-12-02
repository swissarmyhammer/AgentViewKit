---
assignees:
- claude-code
position_column: done
position_ordinal: ffffffffec80
title: One height for every item of the composer accessory row
---
## What
User feedback (via testudoapp-4f, 2026-12-02): "the guage is much bigger than the send and microphone buttons so it looks stupid" and "we need all the 'buttons' in the row below the input to be the same height".

`Sources/AgentViewKit/Input/DefaultPromptAccessory.swift` row: the permission mode picker, each `StatusBarItems` item (with the context gauge), the mic, Stop, Send, and the progress view. Each must have the height of the circle action buttons (`Sources/AgentViewKit/Theme/CircleAction.swift`). Define the height one time (one constant or one row modifier), so that a new item gets it too. The context gauge item is a glass circle of that side, with the arc and the "45%" text scaled to fit.

## Acceptance Criteria
- [ ] Every item of the row has the height of a circle action button.
- [ ] The gauge item is a circle of that side, and "100%" fits in it.

## Tests
- [ ] A layout unit test that measures the heights of the row items (`NSHostingView` fitting size, no window shown).
- [ ] Gallery: "Status Bar – Context" shows the full composer row (gauge, mic, Send) in light and dark (GO slot from testudoapp-4f).
- [ ] `swift test` green.

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass. #statusbar #testudo-request #bug