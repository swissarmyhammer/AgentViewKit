---
assignees:
- claude-code
position_column: done
position_ordinal: ffffffffffa280
title: Drop the local Home/End key helper when EditorKit sendKey maps function keys (^z98zhh8)
---
From tnv6mz3 (a6de5c0d, 2026-12-09): the AgentRowList Open bed sends Home/End with a local `pressKeyThroughApplication` (kVK_Home / kVK_End), because EditorKit's `sendKey` had no function-key codes. EditorKit card ^z98zhh8 maps Home, End, Page Up/Down, Forward Delete and the F keys in `sendKey` and `sendKeyToWindow`. When that commit is pinned: replace the local helper with `sendKey(.home)` / `sendKey(.end)` and delete the helper; run the Open hosted suite once. #test #nit