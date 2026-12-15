---
assignees:
- claude-code
position_column: todo
position_ordinal: af80
title: 'HIG: remove a tooltip that only repeats a title the person can already read in full'
---
From testudoapp-30 (2026-12-11), with D259 and the tooltip decision of 2026-12-11 06:25 in DECISIONS.md: a tooltip that names a control stays; a tooltip that D169, D176, D177, D207, D211 (e), D212 or D228 names stays; one that only repeats a visible title is a HIG finding.

For each kit tooltip on main, find if its text is already on screen in full (never cut off, at any width). Remove only those. A tooltip that shows the full form of cut-off text stays, as does the name of an icon-only control. Candidates to check first: StateBanner (title and explanation), OutputChrome, RowHeader, ErrorView title, SessionMessageView participants. When the key audit of ^r35tfdm is on main, change its `help` allow counts also.

^zs51pw4 closed as not needed: no tooltip tells a person what to do. This card did not come from that check. #hig #strings