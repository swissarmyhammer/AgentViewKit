---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8vfjq7q309py19wqqmpev2p
  text: |-
    ### implement — stuck
    - evidence: the cause is in EditorKit `Sources/EditorSwiftUI/EditorSymbolImage.swift`: `.symbolRenderingMode(.hierarchical)` with the tone color. On a filled severity symbol the shape is the low-opacity secondary layer, so it is dark on a dark fill. AVK `StatusBar` only passes the tone. AVK banners-dark shows the same fault.
    - blocker: AVK must not push to EditorKit. Report sent to editorkit-a0 on 2026-12-02 with a fix proposal.
    - next: when EditorKit is on main, update the AVK pin, run the gallery in a GO slot, check the dark banners, and close this card.
  timestamp: 2026-12-02T13:37:21.655487+00:00
- actor: claude-code
  id: 01m8vfk3zjc2k3vweqvtgvvm4w
  text: 'EditorKit took the report on its card ^bd2eq15 (same cause: status glyphs, alert icons and spinner with low contrast). An EditorKit agent works on it. editorkit-a0 sends the sha when it is on main with green CI. Then: update the AVK pin, regenerate the gallery in a GO slot, check banners-dark, and close this card.'
  timestamp: 2026-12-02T13:37:34.706864+00:00
- actor: claude-code
  id: 01m8vrh19ga0veaf9nrwk2dr1z
  text: |-
    ### review — clean
    - evidence: AVK on EditorKit 569ca6b8 (with ^bd2eq15 d32815a6). Gallery page regenerated in the GO slot on 2026-12-02; screens/banners-dark.png shows the info disc in full blue, the warning triangle in full orange and the error discs in full red, each with a white glyph, readable on the dark bar fill. No AVK code change was needed.
  timestamp: 2026-12-02T16:13:43.600714+00:00
position_column: done
position_ordinal: ffffffffef80
title: StatusBar severity icon has low contrast in dark mode
---
## What
KanbanViewKit report: in dark mode, the severity icon of the AgentViewKitStyle `StatusBar` has low contrast. The info icon is a dark blue circle with a dim glyph on the dark bar fill. The warning triangle is dark brown. The title and the text read well. The light images are correct.

Seen in the KanbanViewKit gallery: `~/Library/Caches/KanbanViewKit/screenshot-check/snapshots/Board/warning-banner-dark.png`, `refusal-banner-dark.png` and `stream-banner-dark.png`.

Find the icon color of `StatusBar` in `Sources/AgentViewKitStyle/` and use a severity color that has contrast on the dark bar fill.

## Acceptance Criteria
- [ ] In dark mode, the info and warning icons of `StatusBar` have a contrast ratio of 3:1 or more against the bar fill (WCAG 2.2, 1.4.11).
- [ ] The light look does not change.

## Tests
- [ ] A unit test that resolves the icon color and the bar fill in the dark appearance and checks the contrast ratio.
- [ ] `swift test` is green, and the gallery banners look correct in dark mode (window slot from testudoapp-4f).

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass. #bug #a11y #cross-repo #blocked-upstream