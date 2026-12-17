---
assignees:
- claude-code
position_column: done
position_ordinal: ffffffffffe880
title: 'lane10b: review nits of the Paths places, trailing slash of the inspector folder value, inspector folder icon check'
---
Five review nits (PathPlacesHostedTests eachDeviationOfTheTableIsTrue must record, not skip; PathGalleryFixtures magic numbers + rowHeight into PathPlace; SessionListView magic number; StatusLineView folder chip built once), strip the trailing "/" of InspectionPath.folder's chip value with a test per place, and find out why the Working Directory chips show an outlined folder icon (ours or EditorKit's action surface). Worktree lane10b, hosted run on m5u1 only. #paths