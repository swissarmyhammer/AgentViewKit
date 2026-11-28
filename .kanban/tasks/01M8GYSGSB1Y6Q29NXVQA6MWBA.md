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
- actor: claude-code
  id: 01m8harbd5225qtxqtc48x8kv7
  text: |-
    ### research and code written (build and test wait for GO: a release trace slot runs on the machine)
    - EditorKit API: no gap. EditorKit main (origin 6aeadbe8, 013cd4f7) has `CommandDefinition.isOn` with `checkKind: .choice` (`CommandCheckKind`) and `MenuPlacement(submenu: MenuSubmenu)`. The old pin in the main checkout .build has neither; the worktree resolves EditorKit main fresh (Package.resolved is gitignored).
    - Design: new file `Sources/AgentViewKit/Commands/ConfigValueCommands.swift`: `ConfigValueCommand` (one value of a select option; `commands(for:)`; id `agent.configValue.<option>.<value>`, parts percent-encoded), `ConfigValueCommandPresentation` (title + `MenuPlacement?`; standard = "Session: Set <Option> to <Value>" in the Session menu, one submenu per option), `ConfigValueCommandStyle` + `.configValueCommandStyle(_:)` (host hook for title and menu path), `SetConfigValueCommand` (run = `startSetConfigOption(_:to:.id(value):reporting:)`; isOn reads the current value live, checkKind .choice).
    - `AgentCommandScope` body reads `session.configOptions` and gives `ConfigValueCommand.commands(for:)` and the style to the `Scope` of the mount; `AgentCommandRegistration.register` registers the value definitions and unregisters each value command at the path that is not current; `deregister(at:from:)` removes them too.
    - New group `AgentCommandGroup.config` (changesSession true): a host can turn the value commands off, and a read-only session gets none (`AgentCommandTarget.registersConfigValues`).
    - Accessory: `ThoughtLevelPicker` (menu `ChoiceField`, id `thought-level-picker`) next to `PermissionModePicker`; both are one internal view `ConfigCategoryChoice`; `ConfigOptionFields.firstSelect(of:in:)` is the shared lookup.
    - Small shared refactors: `Availability.threadNotShown` (was the same literal at two sites), `CommandTargetAccess.read(at:absent:_:)` (availability and run go through it).
    - Tests: `Tests/AgentViewKitTests/Config/ConfigOptionCommandsTests.swift` (registry with no window + one scope test in an NSHostingView with no window), `Tests/AgentViewKitTests/Input/ThoughtLevelAccessoryTests.swift` (ControlProbe, window never ordered in). `AgentCommandGroupTests` gets the `config` row.
    - RED plan at GO: stub `commands(for:)` to `[]` and the picker body to nothing, run the new tests (RED), restore, run again (GREEN).
  timestamp: 2026-11-28T15:00:38.949731+00:00
- actor: claude-code
  id: 01m8hccacdvgxh04fyzh46p3rg
  text: |-
    ### implement — changed
    - evidence: commit 144d410f on branch worktree-agent-af9013184c61910c1 (16 files). One build fix after GO: `CommandTargetAccess.read` needs `Value: Sendable`.
    - RED: with `commands(for:)` stubbed to return no commands and the picker stubbed to show nothing, the new tests failed (14 issues in 27 tests). Three absence tests passed with the stubs. They now have a precondition (`#require` that the commands or the field show first), and with the stubs that precondition failed.
    - GREEN: `swift test --filter "ConfigOptionCommandsTests|ThoughtLevelAccessoryTests|AgentCommandGroupTests"`: 27 tests in 3 suites passed. Then 5 runs alone with `--skip-build`: 27/27 passed each time.
    - Root `swift test` one time: exit 0. 2156 tests in 267 suites passed, plus 59 tests in 12 suites. 0 issues. No warning in Sources or Tests of the kit.
    - The two tests that I could not check before GO pass: the menu field gives "Medium" as its accessibility value, and the scope test sees the commands go away after the update and a second layout pass.
    - No IntegrationTests. No push or merge.
    - next: /review
  timestamp: 2026-11-28T15:29:01.837986+00:00
- actor: claude-code
  id: 01m8hcncgtej8grkavk36xwfpr
  text: |-
    ### review — clean
    - evidence: review sha 47c09f3e..144d410f — 0 findings (0 confirmed, 0 refuted); 14 files reviewed; 2 files not reviewed (no validator matches): ARCHITECTURE.md, Sources/AgentViewKit/Resources/Localizable.xcstrings
    - next: none; card moved to done
  timestamp: 2026-11-28T15:33:58.938237+00:00
position_column: done
position_ordinal: ffffffffc280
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