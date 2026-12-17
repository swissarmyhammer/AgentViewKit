---
assignees:
- claude-code
position_column: doing
position_ordinal: '8180'
title: 'Witness EditorKit ci-batch3 (a0f9ac93): unit, picker, SelectOnFocus, AgentRowList, four hosted pieces'
---
Branch ek-batch3 (bc3c37b0) carries @FocusedCommandPath at 3 sites + AgentRowListFocusReader below the list's own .commandSystem, EditorKit by revision in 4 manifests. Blocked earlier on EditorKit's dealloc-abort fix (340f1f33 aborted a window dealloc); now on a0f9ac93. IntegrationTests builds only with --force-resolved-versions (SwiftTreeSitter 0.25.0 tag gone). Picker 17/17 green so far. Remaining: SelectOnFocus, AgentRowList*, four pieces, unit. Evidence only: the final pin on main waits for EditorKit's new main sha. #editorkit