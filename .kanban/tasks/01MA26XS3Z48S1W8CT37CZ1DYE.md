---
assignees:
- claude-code
position_column: done
position_ordinal: ffffffffffe680
title: 'Witness EditorKit ci-click ae80ed67: SelectOnFocusHostedTests and the composer click/drag/Shift-click tests'
---
be41aac0 was green (13/13 SelectOnFocus, picker 17/17, the wholeView rename row works). ci-click moved to ae80ed67 (a single click inside a selection made by double-click collapses to a caret at the click): rerun SelectOnFocusHostedTests and the composer tests once on it, result to editorkit-93 and the coordinator. Runs after the batch 3 branch move. #editorkit #tests