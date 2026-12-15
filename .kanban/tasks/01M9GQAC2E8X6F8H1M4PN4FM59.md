---
assignees:
- claude-code
position_column: todo
position_ordinal: 9f80
title: 'Review nits of the joined lanes (integ-keys-1): plurals, dead cancel code, wording, missing tests'
---
From the two reviews of integ-keys-1 (2026-12-10); NITs only.
1. Plurals: "Enter at least %lld characters." and "Enter up to %lld characters." (ElicitationValidator.swift:375) need plural variations in the catalog ("1 character").
2. Dead code: `requestCardCancelCommand(card:_:)` and `RequestCardCancelBinding` (ElicitationCommands.swift:351-390) have no caller since the permission card registers its own Cancel Request. Remove them.
3. Wording: the commands say "Choice" (Select Next Choice), but the validator says "options" ("Select one of the options."). Choose one word in Apple style.
4. Tests:
   - The radio-group arrow keys are reached only through `geometry.requestFocus`. Add a hosted test that reaches the group by Tab or a click, and proves the group's commands take the arrows.
   - Retry Message and Edit Message have no test with several messages: check which text was sent and which draft was set.
   - The jump filter has no test of Esc putting back the text.
#test #strings