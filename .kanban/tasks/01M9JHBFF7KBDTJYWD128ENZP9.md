---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m9vrbhh455jj3yv1r9sj5k2v
  text: |-
    Audit of each `.help(` in Sources, with the rule of the card:
    - Removed: the menu item of a config option with no description (ConfigOptionControl) showed its name as a tooltip; the menu shows the name in full. Now `ConfigOptionFields.menuTooltip(of:)`: empty with no description, name then description otherwise (the description is not on screen). Commit 252dcd33.
    - Stay, text cut off: RowTitle (one line, middle truncation) used by ErrorView title, SessionMessageView participants, TerminalView command; RowDetail cwd (head truncation); StateBanner capsule title (one line, tail truncation; the tooltip also adds the explanation); status line directory.
    - Stay, name an icon-only control or mark: StatusSymbol (status glyph), OutputExitLabel glyph, RowHeader tool button, EditorSymbolImage symbolHelp of the banners, attachment not-accepted mark, MessageActions row buttons (captions hidden), PlanEntryRow (adds status and priority, which show as glyphs).
    - Stay, add text that is not on screen: OutputExitCode ("Exit code 1" for "1"), UsageRingView (the other form of the usage), context gauge, status line sign reasons, ConfigCategoryChoice (segmented picker; the name is not shown), config option descriptions.
    - Not in this card: the multi-choice description tooltip (^wpvq9v2) and AttachmentView "Show in the inspector" (a help sentence; it goes with the key audit of ^r35tfdm, which is not on main).
    The key audit ^r35tfdm is not on main, so no `help` allow counts to change. Tests: ConfigOptionFieldsTests 10 passed (RED: build failed, menuTooltip missing).
  timestamp: 2026-12-15T02:26:25.444558+00:00
position_column: done
position_ordinal: ffffffffffc180
title: 'HIG: remove a tooltip that only repeats a title the person can already read in full'
---
From testudoapp-30 (2026-12-11), with D259 and the tooltip decision of 2026-12-11 06:25 in DECISIONS.md: a tooltip that names a control stays; a tooltip that D169, D176, D177, D207, D211 (e), D212 or D228 names stays; one that only repeats a visible title is a HIG finding.

For each kit tooltip on main, find if its text is already on screen in full (never cut off, at any width). Remove only those. A tooltip that shows the full form of cut-off text stays, as does the name of an icon-only control. Candidates to check first: StateBanner (title and explanation), OutputChrome, RowHeader, ErrorView title, SessionMessageView participants. When the key audit of ^r35tfdm is on main, change its `help` allow counts also.

^zs51pw4 closed as not needed: no tooltip tells a person what to do. This card did not come from that check. #hig #strings