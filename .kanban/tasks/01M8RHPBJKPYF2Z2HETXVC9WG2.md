---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m8rj0s5y8877xwzjdnns8d4t
  text: |-
    ### implement — changed
    - RED: `JumpAvailabilityObservationTests.aChangeOfTheRowsInViewDoesNotChangeTheJumpAvailability` failed before the fix (onChange count 1 for both verbs).
    - Fix: `AgentCommandTarget.hasPrompt(in:)` is the availability of both jumps. The reasons "No prompt is below." and "No prompt is above." are now one reason, "The thread has no prompts.".
    - `theJumpCommandsGoToTheNextAndThePreviousTurn` now proves that a jump with no prompt in its direction does not scroll.
    ### test — green
    - swift test: 2285 tests in 284 suites and 58 tests in 12 suites passed.
    ### review — clean
    - review working: 0 findings.
  timestamp: 2026-12-01T10:22:16.254522+00:00
- actor: claude-code
  id: 01m8rpfn84ttfg08x30k885rnp
  text: |-
    ### implement — changed (follow-up from Testudo CI run 46629462826)
    - 32d9cf4c changed the jump availability, and Testudo tests pin the old one (ChatContextMenuHostedTests D108, MenuTests: the context menu showed the jumps with no target).
    - Fix: the old rule is back (a jump is available only when a prompt is in its direction from the first row in view). `jumpTarget(forward:)` reads `ScrollAnchorManager.untrackedVisibleIDs`, an `@ObservationIgnored` copy of `visibleIDs` that its `didSet` writes. The old reasons and the old `theJumpCommandsGoToTheNextAndThePreviousTurn` are back.
    - New test `aJumpIsAvailableOnlyWithAPromptInItsDirectionFromTheFirstRowInView` pins the old rule. The observation test still proves no onChange from `noteVisible`.
    - Known limit: the View menu of the mirror does not update its jump state when only the rows in view change; it updates at its next evaluation for another cause. A key chord and the context menu read the current rows.
    ### test — green
    - swift test: 2285 tests in 284 suites and 58 tests in 12 suites passed.
    ### review — clean
    - review working: 0 findings.
  timestamp: 2026-12-01T11:40:18.052448+00:00
position_column: done
position_ordinal: ffffffffd980
title: The availability of Jump to Next/Previous Prompt does not track the visible rows
---
## What
Testudo (testudoapp-4f) found with lldb in the real app: each burst of `MenuMirrorMenuContent.body` of the EditorKit menu-bar mirror (10 sections, about 33 ms, about 1.2 s for each bench run) comes directly after `ScrollAnchorManager.visibleIDs.setter` (from `noteVisible`) at the start and the end of each flick. Logs: `/private/tmp/claude-501/-Users-wballard-github-swissarmyhammer-TestudoApp/f64cd347-e810-41b9-8949-ad965d4af117/scratchpad/realapp-scroll/ab/`.

The cause: `AgentCommandTarget.isAvailable(_:payload:in:)` (`Sources/AgentViewKit/Commands/AgentCommandTarget.swift`) gives `jumpTarget(forward:) != nil` for `.jumpToNext` and `.jumpToPrevious`. `jumpTarget(forward:)` reads `anchors?.visibleIDs.first`. The menu mirror evaluates the availability in its body, so Observation tracks `visibleIDs`, and each change of the rows in view rebuilds the whole menu bar.

The fix: the availability of the two jumps depends only on whether the transcript has a prompt (a `UserMessageEntry`) and whether the list is shown. The perform still reads `visibleIDs`, and does nothing when no prompt is in that direction.

## Acceptance Criteria
- [ ] A change of `ScrollAnchorManager.visibleIDs` does not invalidate an observed evaluation of the availability of `.jumpToNext` or `.jumpToPrevious`.
- [ ] Both jumps are available when the transcript has a prompt and the list is shown, and unavailable when the transcript has no prompt.
- [ ] A jump with no prompt in its direction does not scroll.

## Tests
- [ ] New test in `Tests/AgentViewKitTests/Commands/JumpAvailabilityObservationTests.swift`: evaluate the availability inside `withObservationTracking`, call `noteVisible(ids:distanceFromBottom:)` with other rows, and expect no `onChange`. It fails before the fix.
- [ ] Update `theJumpCommandsGoToTheNextAndThePreviousTurn` in `Tests/AgentViewKitTests/Commands/AgentCommandsTests.swift` for the new availability rule.
- [ ] `swift test` passes.

## Workflow
- Use `/tdd` — write failing tests first, then implement to make them pass. #bug #perf