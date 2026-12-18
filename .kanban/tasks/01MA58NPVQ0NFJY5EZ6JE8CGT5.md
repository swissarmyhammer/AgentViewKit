---
assignees:
- claude-code
position_column: done
position_ordinal: fffffffffff180
title: 'Real-window UI test: a second click on the next request card makes Approve Request answer that card'
---
The only proof in the real app window for the stacked request deck. The hosted twin (RequestCardSecondClickMenuHostedTests) passes plain on EditorKit 23ab8e31; this UI test would run it in the demo with the session gallery-two-permissions (Sources/AgentViewKitDemoSupport/DemoGallery.swift): press card A's title, Next, press card B's title, then the Session menu's Approve answers B and A stays pending.

Known: the demo open was flaky twice ("The session shows no card for Edit Greeting.swift", DemoTestValues.swift:176); the cards stand one over the other (deck, inset 12). The old plain version is tagged archive/avk-second-click-witness (c1c2923b). FocusProbe (identifier focus-probe) reports first responder, registry path, published path in failure messages.

Blocked: needs a Mac where XCUITest signs and starts. m5u1: disk low and keychain; m5u2: keychain refuses under SSH. The coordinator says when one is back. Run with scripts/test-examples.sh and EXAMPLE_ONLY_TESTING.