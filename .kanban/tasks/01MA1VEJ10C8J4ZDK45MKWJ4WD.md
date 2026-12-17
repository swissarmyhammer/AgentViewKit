---
assignees:
- claude-code
position_column: done
position_ordinal: ffffffffffe180
title: 'Hosted tests for select-on-focus and the resting field: composer, inspector fields, session rename'
---
EditorKit batch 2 (editorFieldLoading(.onFocus), select-on-focus): one click places the caret, a drag selects, Shift-click extends. No AVK hosted test covers it today: composer (PromptEditorHeightHostedTests, ComposerDraftHostedTests, PromptJumpFocusHostedTests only check the caret at end of a draft), inspector fields (ClientModelInspectionHostedTests, InspectorPanelHostedTests), session rename (AgentRowListRenameHostedTests: Return/Escape/arrows/Cmd-O; add what is selected when the rename field takes focus). Add one hosted suite with a test per field and per gesture; write them after the a7207280 / EditorKit main pin lands. #tests #editorkit