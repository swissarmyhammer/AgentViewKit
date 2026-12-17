---
assignees:
- claude-code
position_column: done
position_ordinal: ffffffffffe480
title: 'Paths gallery and PathPlace table: session list row and session Trash row folder chips'
---
Lane 7 made the session list row show the folder chip (SessionListView.folderIdentifier) when the list is not scoped to one folder (hosted-tested in SessionFolderChipHostedTests, needs an async connection so it is not in PathPlace.all) and removed the raw folder text of the session Trash row (SessionTrashItem.folder; the Trash row shows no folder until EditorKit's TrashListItem has a path/detail slot). Add both rows to the table/gallery with a test connection fixture; for the Trash row name the exact EditorKit slot to editorkit-93 through the coordinator. #paths