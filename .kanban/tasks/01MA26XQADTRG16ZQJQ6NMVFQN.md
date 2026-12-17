---
assignees:
- claude-code
position_column: doing
position_ordinal: '8180'
title: 'Witness EditorKit batch 3 (ci-batch3, next head with the abort fixed): unit, picker, SelectOnFocus, AgentRowList, four hosted pieces'
---
Not parked any more (EditorKit's tasks come first). Branch witness-batch3 (bc3c37b0, origin ek-batch3) carries @FocusedCommandPath at 3 sites + AgentRowListFocusReader below the list's own .commandSystem, EditorKit by revision in 4 manifests. Only blocker: EditorKit's next ci-batch3 head with the dealloc abort fixed (a0f9ac93 may already be it: verify). Done so far on a0f9ac93: root + IntegrationTests build green (IntegrationTests needs EditorKit by the new SwiftTreeSitter revision, or --force-resolved-versions), picker 17/17. Left: SelectOnFocus, AgentRowList*, four pieces, unit. Then the pin move is the first job. #editorkit