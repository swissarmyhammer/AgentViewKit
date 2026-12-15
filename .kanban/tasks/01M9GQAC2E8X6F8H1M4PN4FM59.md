---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m9w2htmmzhhf6mf4yaymy1mc
  text: |-
    ### implement — changed (item 4a open)
    Commit 14c2c6d4 (pushed by the coordinator): 1 plurals (one/other forms of "Enter at least/up to N characters."), 2 dead code removed (requestCardCancelCommand, RequestCardCancelBinding), 3 wording: Select Next Option / Select Previous Option (ids unchanged), 4b Retry Message and Edit Message in a two-exchange conversation (3 hosted cases), 4c Esc in the jump filter puts the text back. Unit and hosted runs pass.
    Open: 4a, the radio group reached by Tab or a click. In the harness, Tab presses leave the focus at the card scope (12 presses), and a click on the group (`windowCenter(of: radioGroupIdentifier)`) leaves the focused path at the card too, so the group scope never takes the arrows after a click. This may be a real finding (a click on a radio option does not move the focus to the group scope) or a harness limit (the window is not key). Needs a look at how EditorKit's radio group takes the focus on a click.
  timestamp: 2026-12-15T05:24:37.140151+00:00
- actor: claude-code
  id: 01m9wn7ep1nhny97mhqw50p64w
  text: 'Item 4 (radio-group arrow keys reached by a click): hosted test written and removed (commit d8ed47d6). After a click on a radio button the focus stays on the card scope: focusesScopeOnClick (a SwiftUI tap) never sees the AppKit radio click, and a requestFocus on the answer change returned true but the focus did not land on the group within 30 s. The real-app behaviour (arrows after a click on a radio) is unconfirmed. Other items of this card untouched.'
  timestamp: 2026-12-15T10:51:00.161911+00:00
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