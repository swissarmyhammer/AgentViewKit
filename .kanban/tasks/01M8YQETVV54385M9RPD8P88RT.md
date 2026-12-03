---
assignees:
- claude-code
position_column: done
position_ordinal: fffffffff580
title: A width step of the thread does not read the height of each row in the row stack
---
Testudo measured the Show Inspector command (Debug Time Profiler, InspectorOpenBench). In the 400 ms of the width animation of the inspector column, `TranscriptRowStack.body` is 11% of the main-thread samples (38 of 336), and the stack sizing of SwiftUI is 8%. This occurs after a20aee3c.

Cause: the stack keeps its width in a `@State`, and its body reads the width. Each frame of the width animation thus evaluates the body. Each body computes the geometry of the stack, and it reads the height of each shown row (`targetGeometry`): about 10 dictionary reads and observable reads for each row.

Fix: a width step reads again only the heights of the rows whose height can change with the width. The geometry of the other rows stays.

Test: a thread of many rows in a window that is never ordered in. Do N width steps. The count of the height reads of the stack (`TranscriptRowStack.heightReadCounterKey`) must be much less than N × the number of rows.

Send the sha to testudoapp-4f.