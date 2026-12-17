---
assignees:
- claude-code
depends_on:
- 01M9ZNXVBQDXGYS3P2P0Y54M2A
position_column: done
position_ordinal: ffffffffffd580
title: 'Paths: session lists show the folder as raw text in the Trash and not at all in the session list'
---
## 1. The Trash of sessions

Where: `Sources/AgentViewKit/Sessions/SessionTrashView.swift:32-33,59` (`detail = session.info.cwd.rawValue`). EditorKit draws it: `EditorKit/Sources/EditorTrash/TrashList.swift:346-347` (`secondary(item.detail)`), and `TrashListItem.detail` is a `String` (`TrashListItem.swift:17`).

Today: each row shows the raw absolute working directory (no `~`, no icon) as a secondary line of text under the title. No tooltip, no press.

Should be: the folder path chip of the kit in the detail line: icon, folder name, parent with `~`; icon alone when the row is narrow; whole path in the tooltip.

Work: `TrashListItem` has only a text detail. This repository does not change EditorKit: report an EditorKit request to the coordinator (a path detail, or a view slot for the detail line of a `TrashList` row). Then use it here.

## 2. The session list

Where: `Sources/AgentViewKit/Sessions/SessionListView.swift:419-430` (`summary(of:)`) and `:562-568` (`sessions(in:matching:)`).

Today: a row shows the title and the relative time. It shows no folder. But the search field matches the working directory (`info.cwd.rawValue`, line 566), so a query can keep a row for a text that the row does not show.

Design question: should a row show its folder? Recommendation: yes, the folder path chip on the second line beside the time, when the list is not for one folder (`cwd == nil`, `SessionListView.swift:174`). A list for one folder shows the chip once, in its header, or not at all. Then a search match on the folder is a match on something the person sees. Gallery images: `session-jump-list`, `session-jump-list-narrow`, the session list of `ReviewGalleryScreen.swift:468`.

Not in this card: `SessionJumpList` and `SessionBreadcrumb` show session paths (parent session › child session), which are not file paths.

## Test that proves it

`Tests/AgentViewKitTests/Sessions/SessionTrashTests.swift`: the item of a trashed session carries its folder as a path, not as detail text. A hosted test of `SessionTrashView` and of `SessionListView` at a narrow width: each row holds one path chip with the accessibility value of the cwd of its session, no static text holds the raw path, and each row has the same height for a short and a long folder.

#paths #cross-repo #design