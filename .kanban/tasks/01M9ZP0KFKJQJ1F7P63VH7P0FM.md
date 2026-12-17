---
assignees:
- claude-code
depends_on:
- 01M9ZNXVBQDXGYS3P2P0Y54M2A
position_column: done
position_ordinal: ffffffffffd280
title: 'Paths: a source with a file URL shows as a web link card'
---
## Where

- `Sources/AgentViewKit/Citations/SourcesView.swift:215-236` (`SourceLink`): each source becomes a `ResourceLink` and shows as `LinkView(link:)`.
- `Sources/AgentViewKit/Content/Blocks/LinkView.swift:48-73`: an `LPLinkView` card for a URI that is a URL; for a URI that is not a URL, the name and the raw URI as two lines of text (`:65-70`).
- For comparison, `Sources/AgentViewKit/Content/ContentBlockView.swift:87-92`: a `resource_link` block with a `file:` URL does not go to `LinkView`; it shows as an `AttachmentView` (`ResourceLink.fileAttachment`, `:129-137`).

## What shows today

A citation source whose URL is a local file (`CitationSource.url`, `Citations/CitationPayload.swift:35`) shows the link mark and a system link card with the title; a press opens the URL through `openURL`. It has no file icon, no folder, no inspector selection, no file context menu. The same file as a content block of a message shows as a file. So a local file is a "link" in the sources list and a "file" in the message.

The text fallback of `LinkView` (`:65-70`) shows a raw URI in caption text with no line limit; a path that is not a valid URL lands there and wraps.

## What it should be

- In `SourceLink`: a source with a `file:` URL shows the path chip of the file after the source number, in place of the link mark and the card. A press selects the file for the inspector, as a location chip does. A source on the web keeps the card.
- In `LinkView`: a URI that is an absolute path or a `file:` URL shows the path chip, also in the fallback branch. Other text URIs keep the fallback.

Gallery images to record again: the sources of `thread`, and a new source row with a local file.

## Test that proves it

`Tests/AgentViewKitTests/Citations/` and a hosted test of `SourcesView` with one web source and one `file:` source: the row of the file source holds a path chip whose accessibility value is the path of the file and holds no element with `LinkView.cardIdentifier`; the web row still holds the card. A press on the chip calls the attachment select action of the environment with the file.

#paths