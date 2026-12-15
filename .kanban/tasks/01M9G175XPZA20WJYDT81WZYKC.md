---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m9g18et1fjywn7f38h3ndcdt
  text: 'Correction (the user''s standing rule, through the coordinator, 2026-12-10): ASD-STE100 is for what we write to each other (cards, messages, shared files). Text that a PERSON reads in the app is Apple style: Apple''s Style Guide and the HIG writing pages, which ask for short, plain words, the word that Mac apps use. So the line ""necessary" stays (ASD-STE100)" is wrong. For the validation strings, choose each word by Apple''s style: a field that must be filled is commonly marked "Required". Cite the Apple source for each word on this card.'
  timestamp: 2026-12-10T13:11:08.353317+00:00
- actor: claude-code
  id: 01m9ggp0mdd4aeeq18cbdvxmwm
  text: 'Research (form lane): EditorKit dd619bb5 has no `control.press` and no radio-group commands; StepperField already has Increment/Decrement commands (↑/↓). ChoiceField + `.pickerStyle(.radioGroup)` gives the real AppKit radio group (AXRadioGroup, each option a named accessibility action). EditorCommitReason (.focusLoss/.submit/.submitNow) gives the leave signal for typed fields. Apple sources for the validation words: HIG Entering data ("the required data"), HIG Writing (instruct how to fix; example "name@example.com"), Apple Style Guide "enter" (Use enter, not type) and "URL" (In most user materials, use internet address or web address, not URL). Plan: headline = message; button "Send Answer" (command Submit Answer stays); tabs only 2..6 fields (default threshold 6, never more than six tabs); checkbox with title; ChoiceField radio group + Select Next/Previous Choice commands at an own scope `agentElicitationChoices:<name>`; stepper for bounded numbers; Apple-style messages ("Required"); typed fields show errors on leave; no tooltip that repeats a title.'
  timestamp: 2026-12-10T17:40:41.229110+00:00
- actor: claude-code
  id: 01m9gh7d6vzrsejxz613kfkyb1
  text: |-
    ### implement — changed (not yet run; waiting for the coordinator's "go" for the remote unit and hosted runs)
    - evidence: local builds green: `/tmp/sah-build swift build --build-tests` (exit 0, no warning from kit sources) and the same with `--package-path IntegrationTests` (exit 0).
    - files: Elicitation/ElicitationView.swift (headline = message, card label = message, errors on leave), ElicitationCommands.swift ("Send Answer" button title), ElicitationLayout.swift (maximumTabCount 6, default threshold 6), ElicitationFieldViews.swift (checkbox with title + ElicitationRequiredMark, ChoiceField `.radioGroup`, stepper for bounded numbers, no title tooltip, endsEdit on commit), new ElicitationChoiceCommands.swift (Select Next Choice `agent.selectNextChoice` ↓, Select Previous Choice `agent.selectPreviousChoice` ↑ at scope `agentElicitationChoices:<name>`), ElicitationFieldContext.swift (`endEdit`, `endsEdit(on:)`), ElicitationValidator.swift (Apple-style messages), Localizable.xcstrings (only the changed keys), Items/AgentSymbol.swift (dead `selected` symbol removed), ARCHITECTURE.md (radio group keys).
    - not done as the card words it: "Space runs Press" — EditorKit dd619bb5 has no `control.press` command; Space presses a focused checkbox or radio button as the platform's own key. The radio group scope's beacon takes no Space. Choice descriptions no longer show as tooltips in the radio group (ChoiceField has no per-option help); the checkboxes of a multi-choice field keep the description tooltip.
    - next: unit run + hosted run (Elicitation, RequestCardFieldKeys, FontRole).
  timestamp: 2026-12-10T17:50:11.163373+00:00
- actor: claude-code
  id: 01m9gjrz30nz65n9jfhxptaa9e
  text: |-
    ### test — red
    - The command title is now "Send Answer" (the id `agent.submitElicitation` stays). The definition has no separate button title. The docs and tests that named "Submit Answer" now say "Send Answer".
    - evidence: full unit run `SWIFT_BACKTRACE=enable=yes,interactive=no,threads=all /tmp/sah-build-remote swift test`: 2745 tests, 1 issue. `ScrollViewControlTests.theScrollViewOfTheViewDrawsNoSystemFocusRing(elicitationTabs)` (ScrollViewControlTests.swift:31). The sample builds ElicitationLayout with `defaultTabThreshold`, which is now 6, so its 6-field form shows no tabs and no scroll view.
    - fix (applied, local build exit 0, not yet run): the sample uses `tabThreshold: 1`, so it again shows one tab for each of its six fields.
    - next: a unit run again, then the hosted filter.
  timestamp: 2026-12-10T18:17:15.104351+00:00
- actor: claude-code
  id: 01m9gjt29c9eqzktjr4nq5wx49
  text: |-
    ### commit — changed
    - evidence: c88c2c31 on branch worktree-agent-af5e4fc23250c4637 (39 files; also holds ^mwd4cwb). Includes the fix of the ScrollViewControlTests sample (tabThreshold: 1).
    - next: remote re-run (full unit, then hosted filter Elicitation|RequestCardFieldKeys|RequestCardKeys|FontRole) when the coordinator sends "go".
  timestamp: 2026-12-10T18:17:51.148653+00:00
- actor: claude-code
  id: 01m9gmbcpgps810ynkcs5ccdzf
  text: |-
    ### test — green (filtered, local)
    - evidence: `/tmp/sah-build swift test --filter 'Elicitation|ScrollViewControl'` on this Mac (194 GiB free) at c88c2c31: 162 tests in 23 suites passed, 0 issues. These include ScrollViewControlTests (the earlier red), ElicitationDefaultActionTests, ElicitationCancelRequestTests, ElicitationButtonTitleTests, ElicitationChoiceCommandsTests, ElicitationErrorTimingTests, ElicitationLayoutTabsTests and ElicitationFieldControlTests.
    - next: full unit run and hosted filter, both remote, when the coordinator sends "go".
  timestamp: 2026-12-10T18:44:47.440399+00:00
- actor: claude-code
  id: 01m9gp8hnndnqq55mzvpjk9gw4
  text: |-
    ### commit — changed
    - Rebased onto main 5d6c493d, which tracks the pin files. I deleted my untracked pin copies before the rebase and did not change the pins.
    - The one conflict was Localizable.xcstrings. I took main's file and added this lane's key changes back with the same script (only the keys of this lane). No source on main names a removed key.
    - evidence: head 9ddd9e33. Local `/tmp/sah-build swift build --build-tests` exit 0, and the same with `--package-path IntegrationTests` exit 0.
    - The coordinator stopped the remote runs, because one integration branch gets one full unit run and one hosted run. I stopped my full unit run (it had no result yet). No remote run of this lane is running now.
  timestamp: 2026-12-10T19:18:11.381688+00:00
- actor: claude-code
  id: 01m9gvqn44g06dcs06ey7fbq0m
  text: 'Joined hosted run fixes (details on ^mwd4cwb): Cancel Request context-menu order 2 tied with Copy Request (order 2, same group) and lost the tie by id; now 1.5, so the menu is Send Answer, Decline Request, Cancel Request, Copy Request. ElicitationViewHostedTests and SqueezedButtonHostedTests expected the old "Submit" title; the code ("Send Answer") is right, the tests now say "Send Answer". Leftover "Submit"/"Submit Answer" names of the button in doc comments now say Send Answer.'
  timestamp: 2026-12-10T20:53:49.316315+00:00
- actor: claude-code
  id: 01m9gvqt7akt6n4gtb3z89dfc0
  text: |-
    ### implement — changed
    - evidence: 14 files — Sources/AgentViewKit/Elicitation/{ElicitationCommands,ElicitationView,ElicitationFieldViews,ElicitationValidator}.swift, Sources/AgentViewKit/Commands/AgentCommandPlacement.swift, Sources/AgentViewKit/Items/AgentSymbol.swift, Sources/AgentViewKit/Infrastructure/PreviewFixtures.swift, Tests/AgentViewKitTests/Elicitation/{ElicitationCancelRequestTests,ElicitationDefaultActionTests,ElicitationIssueTextTests}.swift, Tests/AgentViewKitTests/Items/SymbolConceptTests.swift, IntegrationTests/.../HumanInTheLoop/RequestCardKeysHostedTests.swift, IntegrationTests/.../Elicitation/ElicitationViewHostedTests.swift, IntegrationTests/.../Buttons/SqueezedButtonHostedTests.swift. `/tmp/sah-build swift test --force-resolved-versions --filter 'Elicitation|RequestCard|SymbolConcept|AgentCommandPlacement'`: 186 tests in 24 suites passed. `swift build --build-tests --package-path IntegrationTests`: exit 0, no warnings.
    - next: hosted re-run of RequestCardKeysHostedTests, ElicitationViewHostedTests, SqueezedButtonHostedTests; then /review.
  timestamp: 2026-12-10T20:53:54.538514+00:00
position_column: done
position_ordinal: ffffffffffb480
title: Elicitation card text and form controls (HIG review 3.3)
---
HIG review 3.3, checked against the HIG text (higcheck lane 2026-12-10; quotes in scratchpad/higcheck-3.3.md of session 9c5b79d5). The supported parts only:
- The headline is always "The agent asks for input" (ElicitationView.swift:511-514). HIG Alerts: "Write a title that clearly and succinctly describes the situation." Make the request's question the headline.
- The positive button "Submit" does not say the result. Keep the three answers that MCP requires (accept, decline, cancel), but give each button a title that says the result. Submit Answer stays the default action (^jsjt7y8).
- Tabs: one tab for each field, with no limit (ElicitationLayout.swift:92, defaultTabThreshold = 1). HIG Tab views: "Avoid providing more than six tabs". Show the fields in one form up to a limit with that source.
- Yes/no field: a switch (ElicitationFieldViews.swift:681-690). A checkbox with the field title is the Mac form control (HIG Toggles).
- Single choice: plain buttons with circle symbols (:914-927). Make it a radio group, with its role and arrow keys.
- Bounded number: always a slider (:476-483). The exact value cannot be typed. Use a stepper field (HIG Steppers).
- Validation text uses technical words: "URI", "RFC 3339", "pattern" (ElicitationValidator.swift:330-341). Use plain words. "necessary" stays (ASD-STE100).
- Low: an error shows on the first typed character (ElicitationView.swift:309-318); a choice with no description gets a tooltip that repeats its title (:922, :1030).
#hig