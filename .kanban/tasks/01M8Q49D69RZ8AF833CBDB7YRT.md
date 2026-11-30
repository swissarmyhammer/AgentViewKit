---
assignees:
- claude-code
position_column: doing
position_ordinal: '8280'
title: 'Demo agent tests fail: profile "small" did not resolve in a fresh configuration root'
---
## What
Found while doing ^j4dwm2g (2026-11-30), in a new worktree with freshly resolved packages (Package.resolved is not tracked). The headless `swift test` of the main package has 12 failures in `DemoAgentTests`, `RecordedNestedResumeTests` and `RecordedSessionsAgentTests`. Each failure has the same error:

`profile "small" did not resolve: no layer has a file of the profile, and no layer has a file of the fallback profile. The default profiles are in the profiles folder of the skills marketplace (tools.skills.marketplaces), and the agent reads them after the first clone of the marketplace.`

The tests give the agent a temporary `XDG_CONFIG_HOME` (`DemoAgentTests.makeACPTabAgent()`), so the agent has no profile file. The failure is the same with the sandbox off. The diff of ^j4dwm2g changes only row views, so the cause is a change of a dependency (the agent package now reads its profiles from a marketplace clone).

## Acceptance Criteria
- [ ] The tests give the agent a profile that resolves with no network and no home directory, or the dependency gives a built-in default profile.
- [ ] `swift test` of the main package has 0 failures in these three suites.

## Tests
- [ ] Run `swift test --filter "DemoAgentTests|RecordedNestedResumeTests|RecordedSessionsAgentTests"`: 0 failures. #tests