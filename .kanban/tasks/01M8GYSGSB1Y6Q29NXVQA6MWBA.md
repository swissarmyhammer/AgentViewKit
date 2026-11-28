---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8gyz0ff96dzqpfdxsvbfa88
  text: |-
    ### brief update — item 3 (TestudoApp D218, 2026-11-28)
    Source: /Users/wballard/github/swissarmyhammer/.briefs/effort/AgentViewKit-config-option-commands.md, item 3.
    - The host chooses the menu path and the title of the value commands. Example: Testudo puts them in Model > Reasoning Effort as "Model: Use the <Level> Effort". AgentViewKit gives a default title ("Session: Set <Option> to <Value>") and a host hook for path and title.
    - Each value command is a choice: its isOn is true for the current value, so the menu shows a checkmark. A config_option_update that changes the current value moves the checkmark.
    - EditorKit gives the submenus (brief at editorkit-8f).
    Added acceptance: [ ] a host can set the menu path and the title of each value command; [ ] the command of the current value has isOn true and the others false, and a value change moves it (unit test).
  timestamp: 2026-11-28T11:34:34.223732+00:00
position_column: todo
position_ordinal: '8980'
title: 'Session config options: one EditorKit command for each select value, and the thought level in the composer accessory'
---
## What

From the TestudoApp brief `/Users/wballard/github/swissarmyhammer/.briefs/effort/AgentViewKit-config-option-commands.md` (Testudo decision D218, 2026-11-28). Not urgent: the agent side (a `thought_level` option) comes later.

`ConfigOptionsView` (`Sources/AgentViewKit/Config/ConfigOptionsView.swift`, the "Thought Level" section at line 85) and `ConfigOptionFields` (`Sources/AgentViewKit/Config/ConfigOptionFields.swift`) show session config options. Each change calls `SessionModel.setConfigOption(_:)`, which sends `session/set_config_option`. No command sets a config option. In Testudo each UI action is an EditorKit command (D108), so a picker with no command is not complete.

1. For each `select` config option of a session, register one EditorKit command for each value, for example "Session: Set Reasoning Effort to low". The command runs `SessionModel.setConfigOption(_:)` with that value. Put the commands with the session commands of the kit (see `Sources/AgentViewKit/Commands/AgentCommandScope.swift`, `AgentScopeMount.swift`). The commands follow the options: a `config_option_update` adds and removes them, and an option that the session does not have gives no command.
2. The composer accessory (`Sources/AgentViewKit/Input/DefaultPromptAccessory.swift`) shows the `thought_level` option as an EditorKit `ChoiceField`, next to the other session controls, when the session has that option. When the session has no such option, nothing shows.

## Acceptance Criteria

- [ ] A session with a `thought_level` select of three values has exactly three commands, one for each value, with the option name and the value in the title.
- [ ] A run of one of these commands sends `session/set_config_option` with that option id and value.
- [ ] After a `config_option_update` with no `thought_level` option, those commands are gone, and the accessory shows no field.
- [ ] With the option, the accessory shows one `ChoiceField` with the current value, and a choice in it sends `session/set_config_option`.

## Tests

- [ ] Unit test, for example `Tests/AgentViewKitTests/Config/ConfigOptionCommandsTests.swift`: a session model with a `thought_level` select of three values; check the three commands, run one and check the sent request (scripted client, no sleep, poll, retry or clock); then a `config_option_update` with no such option, and check that the commands are gone.
- [ ] Unit test of the accessory in a window that is never ordered in: the field shows with the option and not without it.
- [ ] `swift test` in the root passes with 0 issues.

## Workflow

- Use `/tdd`: write failing tests first, then implement to make them pass. #commands