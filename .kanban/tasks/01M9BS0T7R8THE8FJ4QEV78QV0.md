---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m9bzr7fakh5zdhvfvmv3e50h
  text: 'Started 2026-12-08: Multitool step 3b is on its main 16d99eb3. Worktree FoundationModelsMultitool-help-9zgj20x, branch help/9zgj20x, Multitool''s main pins (Extras 4aec169). One deviation from the card''s wording, by the accepted design of ^bf78wn5: "not watched" is logged once with its reason and does NOT end the feed (notWatched(nil) is normal until the proof; notWatched(error) still delivers events); only a start failure ends the feed with a coded error.'
  timestamp: 2026-12-08T23:27:50.250246+00:00
position_column: doing
position_ordinal: '80'
title: 'Help lane for Multitool: FolderTreeWatch moves onto FolderWatch (after its step 3b)'
---
Coordinator decision 2026-12-08, agreed by Multitool: Multitool's own FolderTreeWatch moves onto FolderWatch (the root chmod marker as the proof, .live once per proved stream, .eventsLost, "not watched" with its reason). Multitool's card for it: ^9zgj20x (it lists the files and tests). START only when foundationmodelsmultitool-29 says that its step 3b (files GraphQL group) is on its main. Use its main pins file (/private/tmp/claude-501/-Users-wballard-github-swissarmyhammer-FoundationModelsMultitool/b1f51bbc-1ed3-4d80-9608-d1c55844b4e4/scratchpad/main-pins.Package.resolved). Rules: its lane rules (same folder, lane-rules.md), own worktree beside its repo on a `help/` branch from its origin/main, builds on the remote Macs, filtered tests, a review, push only the branch, the id to foundationmodelsmultitool-29. Old card: ^bf78wn5 (met; no branch).