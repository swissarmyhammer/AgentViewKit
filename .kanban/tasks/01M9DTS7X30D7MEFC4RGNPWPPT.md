---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m9dxhvnfjscck765dv08jrw4
  text: 'Result (2026-12-09): cause = ACPAgent main 63c8168a does not build against Marketplaces main 91deae02 (ee3c3ab8 added a 4th field `cause` to MarketplaceEvent.failed; MarketplaceLaunchSync.swift:228, :279 still match 3); ScreenshotTests had no Package.resolved so it took both mains. Told ACPAgent. Local fix in worktree AgentViewKit-screenshot-deps: ScreenshotTests and the demo take the IntegrationTests pins (gitignored, not committed): ScreenshotTests builds (148 s), the demo xcodebuild SUCCEEDS on main. LEFT: (1) the gallery render needs macOS Screen Recording permission for swiftpm-testing-helper (only a person can grant it; then run `lockf /tmp/swissarmyhammer-window.lock /tmp/sah-build swift test --skip-build --filter HostedSnapshotTests/theTitleLinesOfTheBars` in that worktree and check the two-button bar + 640 pt height); (2) the demo build on branch shared-watcher (hand-added FolderWatch reference); (3) decide whether pins of ScreenshotTests/demo go into git; root Skills pin 91fcbca05 vs IntegrationTests b2f682dc2.'
  timestamp: 2026-12-09T17:27:53.263353+00:00
- actor: claude-code
  id: 01m9w13es4mpkbqvvvxz3js2rv
  text: |-
    ### implement — changed
    - commit e3c4af54: ScreenshotTests/Package.resolved is tracked (the same pins as IntegrationTests, every family package at its main: ACPAgent d0685016, Marketplaces 861e683f, ...), .gitignore no longer ignores it. `swift build --build-tests --package-path ScreenshotTests` builds (only warnings from the swift-libgit2 C++ headers, none of the kit). The cause was as found earlier: no pins, so ACPAgent and Marketplaces came as two mismatched mains; now they match.
    - Left for a person: the gallery render (HostedSnapshotTests/theTitleLinesOfTheBars) needs Screen Recording access for swiftpm-testing-helper, and the demo xcodebuild (Examples/AgentViewKitDemo) was not run in this pass.
  timestamp: 2026-12-15T04:59:17.668358+00:00
position_column: done
position_ordinal: ffffffffffcd80
title: 'ScreenshotTests does not build: resolve its dependency versions (ACPAgent MarketplaceLaunchSync tuple)'
---
Found by 0sy2ajs (2026-12-09): the ScreenshotTests package fails to build in a dependency checkout: FoundationModelsACPAgent/.../MarketplaceLaunchSync.swift:228 and :279 read a failure tuple with three fields, but it now has a fourth (`cause: MarketplaceSyncFailureCause`). Likely the ScreenshotTests package resolves its own (mismatched) versions of ACPAgent and its dependencies. Work: resolve ScreenshotTests to a consistent set (the same pins as the root/IntegrationTests), build it, then render and check the new StatusBar two-button gallery bar of c47fbc79 (status-bar-title-lines, 640 pt height was a guess). Also the demo Xcode project (Examples/AgentViewKitDemo) fails in the same dependency; check whether the same fix applies. #test #bug