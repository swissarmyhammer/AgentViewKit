---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8sya2hf559xsm6e66twksvj
  text: |-
    ### implement — changed
    - evidence: RED first: the two new tests failed (value nil). A probe showed that a group element of macOS keeps no accessibility value: it goes to the value description. Fix: the item adds the static text trait and sets `.accessibilityValue` from `StatusBarItems.accessibilityValue(of:)`. The old tests now read `value`, not `valueDescription`.
    - test: green — swift test, 2353 tests passed; IntegrationTests StatusBarAccessoryHostedTests 4 of 4 passed (GO from testudoapp-4f).
    - next: commit and push.
  timestamp: 2026-12-01T23:16:18.095433+00:00
position_column: done
position_ordinal: ffffffffe980
title: Status bar item gives the gauge value as its accessibility value
---
## What
Testudo UI run (D228): the composer bar item in `Sources/AgentViewKit/StatusLine/StatusBarItems.swift` uses `.accessibilityElement(children: .combine)`. The value of the child `StatusLineGauge` goes only to the value description. The accessibility value of the combined item is empty. XCUITest reads `value` and gets nothing.

Fix: add `StatusBarItems.accessibilityValue(of:)`. It joins the `StatusLineSpan.accessibilityValue` of each run of the piece, or uses `piece.help`. Set `.accessibilityValue` on the combined item from it.

## Acceptance Criteria
- [ ] The `accessibilityValue` of the context item is "0% of context used" for a session with no usage.
- [ ] An item with no gauge and no help keeps no value.

## Tests
- [ ] `Tests/AgentViewKitTests/StatusLine/StatusBarGaugeViewTests.swift`: read the `accessibilityValue` selector of the context item through `ControlProbe` (RED first).
- [ ] `Tests/AgentViewKitTests/StatusLine/StatusBarItemsTests.swift`: unit test of `accessibilityValue(of:)`.
- [ ] `swift test --filter StatusBar` is green, then `swift test` is green.

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass. #statusbar #a11y #testudo-request #bug