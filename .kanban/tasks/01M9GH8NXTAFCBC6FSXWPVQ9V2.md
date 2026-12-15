---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m9gh9e01wkt238sxxj0zmcky
  text: The EditorKit card for ChoiceField option descriptions is ^468y77x (editorkit-29).
  timestamp: 2026-12-10T17:51:17.505585+00:00
- actor: claude-code
  id: 01m9gw25vcb01sj176n2a75m2j
  text: 'EditorKit ^468y77x is on main at 1d385848. `ChoiceOption(value, label:, symbol: nil, description: String? = nil, section: nil)`: ChoiceField shows the description as a second line under the label (secondary style, `ui` font role at subheadline size, no line limit), and VoiceOver reads it once as the option''s hint. There is no tooltip. For the elicitation radio group: `ChoiceOption(value, label: title, description: option.description)` in `ChoiceField(...).pickerStyle(.radioGroup)`. Part (1) of this card is now unblocked. Part (3), Press on Space, is on EditorKit main 9584cd07; pin 1d385848 or newer for both.'
  timestamp: 2026-12-10T20:59:34.124912+00:00
- actor: claude-code
  id: 01m9hks7nz6kx83hec84p2ew4q
  text: |-
    Research (implement), pinned EditorKit 2007556f (contains 1d385848 and 9584cd07):
    - Part (1): `ChoiceOption(_:label:symbol:description:section:)` exists. `ChoiceOptionLabel` shows the description as a second line (`SecondaryLine`: `ui` font role at subheadline, `\.placedSecondary`, no line limit) and gives it as the accessibility hint. EditorKit tests it in IntegrationTests/.../ChoiceOptionDescriptionHostedTests.swift (radio button `hint`, no second element, label frame taller). The AgentViewKit change is one line in `ElicitationSingleChoiceField.radioGroup(_:)` and in `menu(_:)`: pass `description: $0.description`. The single-choice field has no `.help` now.
    - Part (2): `ElicitationMultiChoiceField.checkboxes` uses `ToggleField(choice.title, isOn:)` and `.help(Self.tooltip(of: choice))`. EditorKit `ToggleField` has only `init(_ title:isOn:)`: no description, no label view. `SecondaryLine` is internal. The checkbox title starts after the AppKit box, the box-to-title gap, and the focus-ring inset of `FieldControlTheme` (`SingleLineField.focusRingTextInset(in:)`, internal). AgentViewKit cannot put a second line under the checkbox TITLE without a copy of these EditorKit internals (a hard-coded indent) or a second title outside `ToggleField` (a click on that title does not press, and the focus ring does not include it).
    - Part (3): `ToggleField` already binds `control.press` at its own scope `toggle:<title>` (`leafControlScope(segment:press:)`), and Space is a key of it (`StandardChords.pressKeys`). So each checkbox already has Space -> Press; it needs only a test. `ChoiceField` has no scope and no Press. The radio group of AgentViewKit is the scope `agentElicitationChoices:<name>` (ElicitationChoiceCommands.swift). AgentViewKit can bind Press there with the public `CommandRegistry.bindPress(CommandDefinition.press(.press(<option title>)) { ... }, at:)`: it selects the selected option, or the first option when none is selected, as an AppKit radio group does.
  timestamp: 2026-12-11T03:54:06.911968+00:00
- actor: claude-code
  id: 01m9hkscxx6arv8bx1zc8gb0gg
  text: |-
    ### implement — stuck
    - evidence: no files changed. Blocker on part (2): EditorKit `ToggleField` (pinned 2007556f) has no description. A second line under the checkbox title, in the `SecondaryLine` look, with the VoiceOver hint, needs EditorKit. A custom view in AgentViewKit adds a new bug that only EditorKit can fix: the second line does not align with the title (the indent of the title is internal to EditorKit and AppKit), or a click on a copied title does not press and the focus ring does not include it. It also copies `SecondaryLine`, which is internal.
    - needed in EditorKit: `ToggleField(_ title:, description: String? = nil, isOn:)` (the same contract as `ChoiceOption(description:)`): the check box title with the description as a second line under it (`SecondaryLine`, `\.placedSecondary`, no line limit), the description as the accessibility hint of the toggle, read one time, and no tooltip. Then pin it here.
    - next: a person files the EditorKit card and pins it. After the pin, parts (1), (2) and (3) can be done in one pass. Parts (1) and (3) have no blocker (see the research comment), but I did not start them, so the main checkout stays clean.
  timestamp: 2026-12-11T03:54:12.285496+00:00
- actor: claude-code
  id: 01m9hksz0kbwhnzejygepqyh56
  text: |-
    ### finish iteration 1 — stuck (waits for EditorKit)
    - implement: stuck — no files changed. Part (2) needs `ToggleField(_:description:isOn:)` in EditorKit; the pinned 2007556f has none, and `SecondaryLine` is internal.
    - asked editorkit-29 on 2026-12-10 for `ToggleField(_ title:, description: String? = nil, isOn:)` (second line under the title, VoiceOver hint, no tooltip).
    - when it is on EditorKit main: pin it, then do parts (1), (2) and (3) in one pass (see the implement comment: ChoiceOption description in radioGroup and menu; ToggleField description; a hosted Space test for checkboxes; `bindPress` at the scope `agentElicitationChoices:<name>` for the radio group).
  timestamp: 2026-12-11T03:54:30.803527+00:00
- actor: claude-code
  id: 01m9hktft02kfnyv5p3agppjyh
  text: 'EditorKit took the ToggleField request (editorkit-29, 2026-12-10): `ToggleField(_ title:, description: String? = nil, isOn:)`. The line is inside the control (a click on it toggles, the focus ring includes it), VoiceOver reads the hint once, no tooltip. It is in the same EditorKit lane as ^67yvwr4. Both commits come in one message, so one pin step serves ^t68hsxt, ^t1ftgpv and this card.'
  timestamp: 2026-12-11T03:54:48.000057+00:00
- actor: claude-code
  id: 01m9hwfzbsvv18fx2f2y159afb
  text: 'EditorKit ^aj76wwm is on EditorKit main at 498548e8 (editorkit-29, 2026-12-11); it also contains d76dfec7 (StepperField `from:`), so one pin to 498548e8 covers this card, ^t68hsxt and ^t1ftgpv. API: `ToggleField(_ title:, description: String? = nil, isOn:)` (a LocalizedStringResource title, or a StringProtocol title shown as written; the description is shown as written). The description is a second line under the title (shared SecondaryLine, secondary style, no line limit), inside the toggle''s label (the accessibility element and the focus ring cover it); VoiceOver reads it once as the hint; no tooltip; nil gives no hint. EditorKit cannot test a mouse click on the line yet (no harness click toggles a SwiftUI toggle; its own card); test the hint, the line under the title, and an accessibility press here.'
  timestamp: 2026-12-11T06:26:20.665008+00:00
- actor: claude-code
  id: 01m9vt7cqcg5jgzsy2wgyrya44
  text: 'Done (d43e419e). The pin c78b87c8 contains EditorKit 1d385848, 9584cd07 and 498548e8 (ToggleField description), so no pin change. (1) Single choice: `ChoiceOption(..., description: $0.description)` in the radio group and in the menu. (2) Multiple choice: `ToggleField(title, description:, isOn:)`; the `.help` and `ElicitationMultiChoiceField.tooltip(of:)` are removed, with the test that named it. (3) Space: each checkbox already binds Press in `ToggleField`; the radio group now binds Press (`bindPress` at the scope `agentElicitationChoices:<name>`, the palette title names the field): with no selected option it selects the first option, with a selection it keeps it. Tests: unit ElicitationChoiceCommandsTests (Space with no answer selects the first; Space with an answer keeps it; deregister removes Press) and ElicitationFieldControlTests: 29 passed; hosted ElicitationFieldViewsHostedTests (hint of a described checkbox, no hint with no description, hint of a described radio button) and RequestCardFieldKeysHostedTests.spaceOnAFocusedCheckBoxTurnsItOn: passed with the 97 hosted tests. Note: the Press unit tests were written before the code, but I did not watch them fail before the code was in.'
  timestamp: 2026-12-15T02:59:06.604785+00:00
depends_on:
- 01M9H1J7FHX6SGV048KGJKM73W
position_column: done
position_ordinal: ffffffffffc580
title: 'Elicitation choices: each choice''s description as a second line (no tooltips), and Space runs Press (after EditorKit)'
---
From ^81wzykc. The user's rule (via EditorKit, 2026-12-10): no help text in the UI, so no tooltips on controls. The MCP description of an option is DATA, so it shows as content: a second line under the option's label (the macOS pattern for radio options with explanatory text), and the option's VoiceOver hint.
(1) Single choice (EditorKit ChoiceField, radio-group style): EditorKit's card "ChoiceField options carry a description" adds the second line and the hint. When it is pinned, pass each option's description.
(2) Multiple choice (checkboxes) still shows each description as a TOOLTIP. That is against the rule: show it as a second line under the checkbox's title, and as the accessibility hint.
(3) Space on a focused option runs `control.press` (EditorKit's Press card).
Pin EditorKit, then add tests (the second line shows, no tooltip, the VoiceOver hint, and Space presses). #elicitation #editorkit