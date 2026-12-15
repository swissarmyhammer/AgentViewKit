---
assignees:
- claude-code
position_column: done
position_ordinal: ffffffffff9b80
title: Previous/Next Prompt move the focus to the prompt (EditorKit group role)
---
After lane B (^s888941): Previous/Next Prompt use the EditorKit role previous/next GROUP (⌥↑/⌥↓, { }, M-{ M-}). EditorKit's nav.previousGroup/nextGroup move the focus into the group, but the kit's verbs (AgentCommandTarget.jump(forward:)) only scroll, from the top visible row, and the focus stays. Make them start from the focused row and move the focus to the prompt row when its beacon is live (the row is lazy: wait for the mount, as AgentRowList's NavScroller reveal does). Nits from the lane B review to do here: ScopedNavigationKeysTests.theKeyOfAVerbThatIsNotAvailableGoesOnToNav covers only CUA and no .childrenOnly fixture (add Vim { and Emacs M-{ and a children-only scope); no test that ⌥↑ in the composer moves the caret; document that Edit > Copy at a non-message item (tool call, chip, request card, crumb) copies the whole thread. #feature