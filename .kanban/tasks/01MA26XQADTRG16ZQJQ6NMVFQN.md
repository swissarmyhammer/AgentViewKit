---
assignees:
- claude-code
position_column: done
position_ordinal: ffffffffffea80
title: Witness EditorKit batch 3 on ci-batch3 eb654175 (lane 20, evidence branch witness-batch3b, never main)
---
Not parked any more (EditorKit's tasks come first). Branch witness-batch3 (bc3c37b0, origin ek-batch3) carries @FocusedCommandPath at 3 sites + AgentRowListFocusReader below the list's own .commandSystem, EditorKit by revision in 4 manifests. Only blocker: EditorKit's next ci-batch3 head with the dealloc abort fixed (a0f9ac93 may already be it: verify). Done so far on a0f9ac93: root + IntegrationTests build green (IntegrationTests needs EditorKit by the new SwiftTreeSitter revision, or --force-resolved-versions), picker 17/17. Left: SelectOnFocus, AgentRowList*, four pieces, unit. Then the pin move is the first job. #editorkit