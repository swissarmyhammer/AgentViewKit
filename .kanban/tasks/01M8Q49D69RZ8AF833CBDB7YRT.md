---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8q4zxz601zs03ht3yx37zvs
  text: |-
    Research (2026-11-30):
    - Cause: FoundationModelsACPAgent eea8b456 (D226) removed the bundled profiles (BundledProfiles, Resources/profiles). The default profiles large, medium, small are now files in the profiles folder of each skills marketplace of tools.skills.marketplaces (ProfileMarketplaces). ComposedAgent.compose calls ProfileMarketplaces.firstModelChoice: it clones a missing git marketplace, then reads the profiles. A marketplace with a snapshot is not fetched again.
    - On this machine and on the self-hosted CI runner, ~/.cache/skills/marketplaces has an old snapshot of swissarmyhammer/skills with no profiles folder. Thus no layer has "small". On a clean machine the tests would clone from the network, which a unit test must not do.
    - RED: swift test --filter "DemoAgentTests|RecordedSessionsAgentTests|RecordedNestedResumeTests": 36 tests, 12 issues, each "profile \"small\" did not resolve".
    - The Examples UI tests fail for the same cause: the Gallery stage (RecordedSessionsStage, product code) has no profile.
    - Pattern of the family: FoundationModelsACPAgent tests and TestudoApp 7c7e827 give a local file:// marketplace folder with profiles/<name>.yaml, named in tools.skills.marketplaces of a config.yaml. This is the product layer (the marketplace layer), with no network.
    - Plan: AgentViewKitDemoSupport gets a local profile marketplace of the demo (profiles/small.yaml with the model and drafter of DemoAgent). RecordedSessionsStage writes it into the stage and names it in its user config.yaml. The ACP tab tests write the same marketplace into their temporary configuration root.
  timestamp: 2026-11-30T21:15:22.470587+00:00
- actor: claude-code
  id: 01m8q5e28gv0dn33efwc9rekcm
  text: |-
    Implementation landed (not committed yet):
    - New Sources/AgentViewKitDemoSupport/DemoProfileMarketplace.swift: a local file:// marketplace folder with profiles/small.yaml (model and drafter of DemoAgent, kvBits 8). configurationText names it as the only marketplace of a config.yaml. writeUserLayerConfiguration(below:after:) writes the user layer config.yaml.
    - RecordedSessionsStage (product, Gallery tab) makes the marketplace in <root>/profile-marketplace and writes "profile: small" plus the tools section into its user layer. The agent reads the profile from the stage and makes no network request (the ~/.cache/skills state.json did not change in the test run).
    - DemoAgentTests.makeACPTabAgent writes the same marketplace into its temporary configuration root. The ACP tab of the app keeps the default git marketplace.
    - DemoAgent.userLayerDirectory(below:) is the one path of the user layer.
    - Docs: DemoAgent.defaultProfileName, the stage docs and Examples/AgentViewKitDemo/RecordedSessions/README.md no longer name a bundled profile.
    - Did not work: a user-layer config.yaml alone does not help, because the default marketplace list still points at the git repository and the old cache snapshot has no profiles folder.
  timestamp: 2026-11-30T21:23:05.616318+00:00
- actor: claude-code
  id: 01m8q5q4fyhhvezq51h9056s7c
  text: |-
    ### implement — changed
    - evidence: commit 9ba5e4cb; 6 files — Sources/AgentViewKitDemoSupport/DemoProfileMarketplace.swift (new), Sources/AgentViewKitDemoSupport/DemoAgent.swift, Sources/AgentViewKitDemoSupport/RecordedSessionsStage.swift, Tests/AgentViewKitTests/ACP/DemoAgentTests.swift, Tests/AgentViewKitTests/ACP/RecordedSessionsStageTests.swift, Examples/AgentViewKitDemo/RecordedSessions/README.md. RED before the fix: 36 tests, 12 issues. With the newest dependencies (no Package.resolved): filter "DemoAgentTests|RecordedSessionsAgentTests|RecordedNestedResumeTests|RecordedSessionsStageTests" 52 passed; full swift test 2260 tests in 279 suites passed plus 58 in 12 suites passed, 0 failures. Examples/AgentViewKitDemo xcodebuild build: BUILD SUCCEEDED (UI tests not run: they need a window).
    - next: /review
  timestamp: 2026-11-30T21:28:02.814813+00:00
- actor: claude-code
  id: 01m8q65w7hv5kmfwev7jhs4as1
  text: |-
    ### review — clean
    - evidence: review sha 9ba5e4cb~1..9ba5e4cb — 0 findings, 0 confirmed, 1 refuted, 7 attempted, 0 failed. 5 files reviewed. No validator matched Examples/AgentViewKitDemo/RecordedSessions/README.md.
    - next: none. The card moved to done.
  timestamp: 2026-11-30T21:36:05.873248+00:00
position_column: done
position_ordinal: ffffffffd380
title: 'Demo agent tests fail: profile "small" did not resolve in a fresh configuration root'
---
## What
Found while doing ^j4dwm2g (2026-11-30), in a new worktree with freshly resolved packages (Package.resolved is not tracked). The headless `swift test` of the main package has 12 failures in `DemoAgentTests`, `RecordedNestedResumeTests` and `RecordedSessionsAgentTests`. Each failure has the same error:

`profile "small" did not resolve: no layer has a file of the profile, and no layer has a file of the fallback profile. The default profiles are in the profiles folder of the skills marketplace (tools.skills.marketplaces), and the agent reads them after the first clone of the marketplace.`

The tests give the agent a temporary `XDG_CONFIG_HOME` (`DemoAgentTests.makeACPTabAgent()`), so the agent has no profile file. The failure is the same with the sandbox off. The diff of ^j4dwm2g changes only row views, so the cause is a change of a dependency (the agent package now reads its profiles from a marketplace clone).

## Acceptance Criteria
- [x] The tests give the agent a profile that resolves with no network and no home directory, or the dependency gives a built-in default profile.
- [x] `swift test` of the main package has 0 failures in these three suites.

## Tests
- [x] Run `swift test --filter "DemoAgentTests|RecordedNestedResumeTests|RecordedSessionsAgentTests"`: 0 failures. #tests