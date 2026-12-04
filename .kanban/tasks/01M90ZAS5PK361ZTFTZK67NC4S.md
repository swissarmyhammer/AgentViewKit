---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m90ztavyb670hj22ehfk1tf7
  text: |-
    Research and discoveries:
    - RED: a fresh clone of HEAD fails: `xcodebuild: error: 'Examples/AgentViewKitDemo/AgentViewKitDemo.xcodeproj' does not exist.`
    - The ignore line `*.xcodeproj` is in the root `.gitignore`. `Examples/AgentViewKitDemo/.gitignore` does not exist. The root `.gitignore` also ignores each `Package.resolved`, so the project pins need a `!` line.
    - The root `Package.resolved` is stale: it pins mlx-swift to branch `jaccl-no-ipv4`, and that branch is gone upstream. A copy of it fails to resolve ("could not find a branch named 'jaccl-no-ipv4'"). The generator path has the same failure. The project pins come from a fresh `xcodebuild -resolvePackageDependencies` (mlx-swift is now on branch `stable`; swift-asn1 1.7.6, swift-nio 2.105.3).
    - Synchronized folders take hidden folders as members. `Tests/.sah/.gitignore` and `Tests/.code-context/.gitignore` gave "Multiple commands produce .../Resources/.gitignore". Each synchronized folder has a membership exception set for `.sah` and `.code-context`.
    - The shared workflow `swissarmyhammer/workflows` swift-ci.yaml still installs the xcodeproj gem. That repo is out of scope for this card.
  timestamp: 2026-12-04T16:57:20.510250+00:00
- actor: claude-code
  id: 01m910m27sz4dv2qv77mv28nfr
  text: |-
    ### implement — changed
    - evidence: added Examples/AgentViewKitDemo/AgentViewKitDemo.xcodeproj/{project.pbxproj, project.xcworkspace/contents.xcworkspacedata, project.xcworkspace/xcshareddata/swiftpm/Package.resolved, xcshareddata/xcschemes/AgentViewKitDemo.xcscheme}; changed .gitignore, Scripts/test-examples.sh, README.md, Docs/decisions/dependencies.md, .github/workflows/ci.yml; deleted Examples/AgentViewKitDemo/Scripts/generate_xcodeproj.rb, Examples/Scripts/xcodeproj_generator.rb.
    - build-for-testing (with -skipMacroValidation -skipPackagePluginValidation -IDEPackageEnablePrebuilts=NO, the flags of test-examples.sh): main tree TEST BUILD SUCCEEDED; fresh clone plus overlay TEST BUILD SUCCEEDED, exit 0, no Ruby step.
    - The exact card command with no flags fails on macro trust: "Macro EditorMacrosPlugin from package EditorKit must be enabled before it can be used" (also MLXHuggingFaceMacros, OperationsMacros). Macro trust is per-user Xcode state, not a project setting.
    - New empty Swift file in AgentViewKitDemoFeature/ compiled (SynchronizedFolderProbe.o) with no project change (pbxproj md5 unchanged).
    - grep for xcodeproj_generator|generate_xcodeproj|gem install xcodeproj outside .kanban/.build: no match. No .rb file in the tree.
    - test-examples.sh --self-test: PASS.
    - What did not work: membershipExceptions with folder names (.sah, .code-context) and EXCLUDED_SOURCE_FILE_NAMES with folder names did not exclude hidden tool files. EXCLUDED_SOURCE_FILE_NAMES = "$(inherited) */.sah/* */.code-context/*" works.
    - Not run: the UI tests (the user runs them) and root swift test.
    - next: user runs Scripts/test-examples.sh, then /review.
  timestamp: 2026-12-04T17:11:23.641432+00:00
position_column: done
position_ordinal: fffffffffa80
title: Commit the Xcode project of the demo app, and remove the Ruby generator
---
The user (through Testudo, 2026-12-04), for all repos: no generated Xcode projects and no Ruby. "like this is 'an app' have an xcode project".

## What

Today `Examples/AgentViewKitDemo/AgentViewKitDemo.xcodeproj` is git-ignored (`Examples/AgentViewKitDemo/.gitignore`: `*.xcodeproj`). `Scripts/test-examples.sh` makes it again before each build with `Examples/AgentViewKitDemo/Scripts/generate_xcodeproj.rb`, which uses `Examples/Scripts/xcodeproj_generator.rb` and the `xcodeproj` gem.

Change:
- [ ] Make `Examples/AgentViewKitDemo/AgentViewKitDemo.xcodeproj` a committed project with synchronized folders (`PBXFileSystemSynchronizedRootGroup`, Xcode 16 and later) for `AgentViewKitDemo/`, `AgentViewKitDemoFeature/`, `../../Sources/AgentViewKitDemoSupport` and `Tests/`, with the same targets, settings and packages that the generator makes: the app target `AgentViewKitDemo` (macOS 27.0, Swift 6.0, strict concurrency complete, default actor isolation MainActor, C++ interop `SWIFT_OBJC_INTEROP_MODE = objcxx`, hardened runtime, ad hoc signing, bundle id `org.agentviewkit.examples.AgentViewKitDemo`, the `RecordedSessions` folder as a resource), the local package `../..` (product `AgentViewKit`), the remote packages FoundationModelsACP, FoundationModelsACPClient, FoundationModelsACPAgent and EditorKit (products as in `generate_xcodeproj.rb`, branch `main`), and the UI test target `AgentViewKitDemoUITests`. Commit one shared scheme `AgentViewKitDemo` (build, run, test). Commit `project.xcworkspace/xcshareddata/swiftpm/Package.resolved`. Ignore `xcuserdata/` only.
- [ ] Delete `Examples/AgentViewKitDemo/Scripts/generate_xcodeproj.rb` and `Examples/Scripts/xcodeproj_generator.rb`.
- [ ] Remove each generator step and each `xcodeproj` gem check from `Scripts/test-examples.sh` (`require_xcodeproj_gem`, the "generate" step).
- [ ] Correct the docs that name the generator or the gem: `README.md` (the demo UI tests paragraph) and `Docs/decisions/dependencies.md`. Write the docs in ASD-STE100.

## Acceptance Criteria

- [ ] `git ls-files` lists `Examples/AgentViewKitDemo/AgentViewKitDemo.xcodeproj/project.pbxproj` and the shared scheme `xcshareddata/xcschemes/AgentViewKitDemo.xcscheme`, and no `xcuserdata`.
- [ ] No file of the repo (out of `.kanban`) names `xcodeproj_generator`, `generate_xcodeproj` or `gem install xcodeproj`, and no `.rb` file is in the repo.
- [ ] A fresh clone builds the app with no Ruby step: `xcodebuild -project Examples/AgentViewKitDemo/AgentViewKitDemo.xcodeproj -scheme AgentViewKitDemo -destination 'platform=macOS' build-for-testing` exits 0.
- [ ] A new source file in a synchronized folder compiles into the target with no project change.

## Tests

- [ ] In a fresh `git clone` of the pushed branch into a temporary directory, run the `xcodebuild ... build-for-testing` command above: it exits 0. Delete the clone after.
- [ ] Run `Scripts/test-examples.sh`: it builds the project with no generate step and runs the demo UI tests (window run, one at a time, under the UI test gate): they pass.
- [ ] Run the root `swift test`: all tests pass.

## Workflow

- Use `/tdd`: write failing tests first, then implement to make them pass. Here the failing check is the fresh-clone build, which fails before the change because the clone has no project.