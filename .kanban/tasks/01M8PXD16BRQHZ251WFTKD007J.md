---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8q32ae9hr04ns1dc0m0n3rn
  text: |-
    ### measure — first bench run (2026-11-30 14:33–14:40)
    Testudo bench `ScrollProfileBench` at TestudoApp 9fe7d57, AVK d253fd50, EK 88f7ea89, session "Monday Stocks", window 1400x800, 7 flicks in 15 s. The load rose to 53 after round 1 (the bench starts processes), so rounds 2–6 ran at load 5–30.

    | Variant | scroll ms (r1..r6) | delivered | max hitch |
    |---|---|---|---|
    | full (ChatAreaView as the app) | 4787, 5487, 4064, 5321, 5741, 5591 | 93.1–96.3% | 58–75 ms |
    | bare (ConversationView alone) | 4235, 3998, 4222, 3837, 3995, 3024 | 98.5–99.2% | 25 ms (one 58) |
    | spike (synthetic, 13:01) | 1972–3484 | 98.9–99.8% | 8–25 ms |

    Costs that full adds (full r1 against bare r6, inclusive ms):
    1. Live row views during the scroll: `DisplayList.ViewUpdater.render` +530, `_AppKitAddSubview` +365, `AppKitPlatformViewHost.viewDidMoveToSuperview` +126, NSIS engine +268. Cause: `selectableChatItems()` (TestudoApp `ChatAreaView.swift:230`) replaces the view of each row kind. A view override sets `hasItemViewOverride`, so `transcriptRowsHaveDefaultLook` is false (`TranscriptStaticRowHeights.swift:374`): no height cache and no still pictures of moving rows. Each row is a live view with its `EditorInputTextView`. AVK owns this.
    2. `InspectorMenu.body` builds its rows on each frame (`CommandRegistry.inspectorMenuItems` → `EditorMenuButton.init`, 94 ms; TestudoApp `InspectorAreaView.swift:317`). Testudo owns this.

    Costs that the real transcript adds (bare r6 against spike r5): layer drawing (`CA::Layer::display_if_needed` +364, `NSViewBackingLayer display` +218), live text layout (`EditorInputTextView.layout` +100: rows not covered by the cache, for example blocks that are not text), and display-timing queries (`SLSDisplayStatusQuery` 207, `DisplayTimingsControl::power_state` 228) that the spike does not show.
    - next: AVK card for (1); send (2) to testudoapp-4f; look into the bare costs.
  timestamp: 2026-11-30T20:41:43.625469+00:00
- actor: claude-code
  id: 01m8qy5nknf9drhawrmds3f9d7
  text: |-
    ### measurement — 2026-11-30 22:22
    - Build: Testudo 9412da0 (moving rows get only the selection ring), AVK 2c2b0942 (^gf3m4df), EditorKit b3f5caa2 (^npegwwg, ^bjdw3wq).
    - ScrollProfileBench, 6 rounds each, xctrace main thread, ms per flick:
      - Monday Stocks full 1435–1998 (before 1735–2056); bare 1165–1512. Worst hitch 16.7 ms.
      - jensen full 1639–1952 (before 1806–2121); bare 1376–1595. Worst hitch 58.3 ms in one round at load 34; else 16.7 ms.
    - Each full run is below the 2000 ms target. First bench: 4064–5741 ms.
    - Traces: scratchpad traces/bench-{ms,jn}-{full,bare}-r1..6.
  timestamp: 2026-12-01T04:35:24.917658+00:00
position_column: todo
position_ordinal: '80'
title: Measure the scroll in the real Testudo chat host, and find the gap to the spike
---
## What
The user watched the spike xctrace run (2026-11-30 12:58) and said: "the scrolling in your test looks great. the actual app isn't that fast". The spike (`scratchpad/spike-rest`, `ScrollProfileHarness`, plain `ConversationView` with a synthetic transcript) does not measure what the user feels. Find the gap with evidence (time profile of the real host) before any code change.

The real host differs from the spike in these ways (each is a possible cause):
- `TestudoApp/Sources/SAHKit/Chat/ChatAreaView.swift`: the Testudo chat host with its `selectableChatItems()` overrides (`ChatAreaView.swift:201`, `:230`), the selection ring, the item commands of each row, the chat filters (`.hiddenTranscriptEntries`, `.toolCallOutputHidden`) and the inspector beside the chat.
- Real transcripts, read only: the user's sessions "Monday Stocks" (01M8P5NFGMSC40ZVXSDP5NY2SJ, about 156 KB of transcript) and "jensen". Ask testudoapp-4f where the session files are.
- Markdown answers with tables and code, and long tool calls.

Steps:
1. Ask testudoapp-4f for a Testudo hosted benchmark target (or a launch argument) that opens `ChatAreaView` with a session loaded from a file, flicks it with the same synthetic scroll-wheel path as `ScrollProfileHarness`, and writes the same JSON (frames, harness checks) and POI signposts. Testudo owns that code.
2. Record 6 rounds of the real host and 6 rounds of the spike with the same transcript under xctrace (`scratchpad/spike-ab/run_ab_traces.sh` with its analysis scripts) in one quiet slot (START/END with testudoapp-4f).
3. Compare per-flick main-thread time, hitches, and the leafmost AVK/EditorKit/SAHKit frames (`scratchpad/children.py`, `aggregate_profile.py --avk`). Name each cost that the real host adds, with its ms.
4. Make one card for each cause that AVK or EditorKit owns, and send the Testudo-owned causes to testudoapp-4f.

## Acceptance Criteria
- [ ] A table on this card: per-flick "scroll: N ms" and hitches of the real host and the spike with the same transcript, 6 rounds each, on a quiet machine.
- [ ] A list on this card of the costs the real host adds, each with its ms and the frame that shows it.
- [ ] One follow-up card for each AVK/EditorKit cause; Testudo causes sent to testudoapp-4f.

## Tests
- [ ] The benchmark run is automated: one command records the 6 + 6 rounds and prints the summary table (no manual scroll).
- [ ] Each follow-up fix card has its own failing test first.

## Workflow
- Use `/tdd` for each follow-up fix. This card measures only and changes no product code. #scroll-perf