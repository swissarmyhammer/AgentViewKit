---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01ma0pb9x198prtqh74v030stp
  text: 'Fixed on branch lane8-timing, commit b6ca1f4c (not merged; window verification still to run). Cause: the flat-form plan did not count the time line, so no row with a time had a flat form, and each row that came in during a flick built its real row views (50 turns, 150 steps: times on 10 real rows / 0 flat; times off 0 real / 13 flat). The line has no tick or clock. Now the line is a chrome-tree node and a flat-row leaf.'
  timestamp: 2026-12-17T00:27:32.641580+00:00
- actor: claude-code
  id: 01ma0rdakd8c735h8c4139mk3z
  text: 'Verified on m5u1, release, commit b6ca1f4c, 2000 rows. Dropped frames per 1,000 steps / longest freeze. Rest 10 s: off 12 / 51.5 ms, on 7 / 90.6 ms (before: off 14 / 57, on 60 / 70). Rest 0 s: off 47 / 77.4 ms, on 37 / 45.4 ms. Dropped frames with times on are no worse than off (goal 1.2x met; before 4x). The 90.6 ms longest freeze is one spike; at rest 0 s it is the reverse (45 vs 77 ms).'
  timestamp: 2026-12-17T01:03:36.045463+00:00
position_column: done
position_ordinal: ffffffffffdd80
title: Show Times still scrolls ~4x worse after the height cache settles; profile the live time line per row
---
From lane 3 (c8cef1d8): 2,000 rows, release, rest 10 s: times off 14 dropped frames/1,000 steps, times on (cache on) 60, longest freeze 57 vs 70 ms. The cache now stays on with times; the remaining cost is probably the live time-line view in each row (not profiled). Measure with `SAH_REMOTE_WINDOW=1 /tmp/sah-build-remote /usr/bin/timeout 3000 swift test -c release --package-path PerformanceTests --filter TranscriptTimingScrollHostedTests`.