---
assignees:
- claude-code
position_column: todo
position_ordinal: '9080'
title: An unknown unit test of AgentViewKitTests fails some of the time
---
2026-12-08, worktree AgentViewKit-revert-field (main 34b0b8c7 + a test-only change): one unit run ended "Test run with 2553 tests in 317 suites failed after 131.324 seconds with 1 issue" (exit 1); the next run with no change passed (2553 / 317). The output filter hid the name of the failing test. The changed code was not in the unit suite, so the failure is an existing test that does not always give the same result. Rule: no repeat runs to find it. Next step: each unit run keeps its full log (no filter that hides `✘ Test` lines with the name and the `recorded an issue at` line); when it fails again, read the test, find the race or the clock or the order it depends on, and make it deterministic with a seam or a gate. #bug #test