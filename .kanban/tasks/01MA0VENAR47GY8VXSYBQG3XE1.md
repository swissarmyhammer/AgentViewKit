---
assignees:
- claude-code
position_column: done
position_ordinal: ffffffffffe380
title: 'Paths gallery and PathPlace table: inspector Working Directory and Locations rows'
---
Lane 6 moved the Working Directory row to EditorKit's paths-row chip (InspectionPath.workingDirectory is a [URL] paths field). It has no row in PathPlace.all and no picture. Add rows for the Working Directory row and the Locations row (terminal and session inspector, tool call inspector), picture them wide and narrow in the Paths gallery, and check by the rule (same chip, icon alone without room, tooltip, whole path as value). If EditorInspector's chip lacks something (icon source, tooltip), name the slot for editorkit-93 through the coordinator. #paths #inspector