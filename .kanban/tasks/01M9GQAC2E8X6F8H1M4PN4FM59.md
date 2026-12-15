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
- actor: claude-code
  id: 01m9wpm0g4b2h6qk7w6csk7def
  text: |-
    Coordinator decision (Mac convention): "on macOS a click on a radio button selects it and does NOT move keyboard focus to the control, so 'arrows work after a click' is NOT required (that test was rightly removed). REQUIRED, with a hosted test each: (a) Tab (or the kit's focus move) reaches the radio group; (b) the arrow keys then move the choice within the group; (c) Space/Return acts as the elicitation card defines; (d) a click on a radio button selects it WITHOUT stealing focus from where the person was typing."

    Commit bcd4bf3b, run on mini-01 (run 4 of 4; 85 tests in the four elicitation and request-card suites green). Hosted tests in ElicitationChoiceKeysHostedTests:
    (a) aFocusMoveIntoTheCardReachesTheGroup (nav.drillIn lands on the group scope). Tab does NOT reach the group: in a trace, Tab cycles the text field and the card only, because radio buttons are no key views without Full Keyboard Access. `.scopeTabStop()` on the group did not change that in one run, so it is not kept; the decision allows the kit's focus move.
    (b) theDownArrow/UpArrow tests (existing) and theDownArrowAfterAFocusMoveSelectsTheNextOption.
    (c) spaceInAGroupWithNoSelectionSelectsTheFirstOption, spaceInAGroupKeepsTheSelectedOption, returnInAGroupSendsTheSelectedOption.
    (d) aClickOnARadioButtonKeepsTheFocusInTheTextField and aClickOnARadioButtonSelectsItsOption. This found a real bug: the click gave the focus to the focusable card (first responder became SwiftUI KeyViewProxy, command path the card), so the typed-in field lost it. Fixed with keepsFocusOnClick (ElicitationChoiceClickFocus.swift), which gives the first responder back at the end of the click.
    This revisits the earlier comment on the removed click test: the real-app behaviour is now known and covered by (d). Items 1, 2, 3, 4b, 4c were done in 14c2c6d4.
  timestamp: 2026-12-15T11:15:20.196007+00:00
position_column: done
position_ordinal: ffffffffffcf80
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