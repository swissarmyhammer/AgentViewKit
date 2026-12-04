---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m917kg35b10v2g2zrjt142y4
  text: |-
    ### Blocker: two requirements of the card conflict

    Research done. No code changed. No test written.

    The card tells the internals to change:
    - `AgentRowListTarget` keeps `rowSegments: [FocusSegment]` in place of `rowKind` and `rowIDs`, and Return opens the item of a segment.
    - `AgentRowListEntry.row` carries the `FocusSegment` of the row in place of the id string.

    The card also tells: "All existing tests of `Tests/AgentViewKitTests/Lists/` ... pass with no change." Two of these tests use the internals (`@testable`), not the public API:
    1. `Tests/AgentViewKitTests/Lists/AgentRowListKeysTests.swift` (`KeysBed.init`) writes `target.rowKind = ...`, `target.rowIDs = ...`, and `target.open = { id in self?.opened.append(id) }` with `opened: [String]`, and expects `opened == ["second"]`. With `rowSegments` and an open action by segment, this file does not compile.
    2. `Tests/AgentViewKitTests/Lists/AgentRowSectionHeaderTests.swift` calls `AgentRowListEntry.entries(of: [section], id: \.self)`. A row entry that carries a `FocusSegment` needs a segment kind, and a key path to an id string gives no kind.

    Both cannot be true. Each way out breaks one requirement:
    - (a) Recommended: do the card as written, and make the smallest edit to the two internal test files only (KeysBed sets `target.rowSegments = ids.map { FocusSegment(kind: rowKind, id: $0) }` and its open action keeps `segment.id`; the header test calls the new entries builder with a segment function). The assertions stay the same. The public-API tests (`AgentRowListRowLabelTests`, `AgentRowListScrollTests`, `AgentRowSourceIconTests`, the SessionList and Connections tests) and the hosted tests stay unchanged.
    - (b) Keep `rowKind`, `rowIDs` and an open action by id string on the target, and a key-path `entries(of:id:)`, only so the old tests compile. That is a second source of truth and code that only tests use, and it is against the card text "in place of".

    Waiting for a person to choose (a) or (b).

    ### implement — stuck
    - evidence: no files changed; conflict between the card change list and the acceptance criterion "existing tests of Tests/AgentViewKitTests/Lists/ pass with no change" (AgentRowListKeysTests.swift KeysBed, AgentRowSectionHeaderTests.swift entries(of:id:))
    - next: a person chooses (a) or (b), then implement again
  timestamp: 2026-12-04T19:13:25.093392+00:00
- actor: claude-code
  id: 01m917m1ba1ppp0dxhhyp2qf8z
  text: 'The coordinator approved way (a) for the requester (2026-12-04): "no change" means the behavior and the assertions. Only the internal setup of AgentRowListKeysTests.swift and AgentRowSectionHeaderTests.swift changes; all assertions stay the same. The window hold still applies: unit tests and builds only.'
  timestamp: 2026-12-04T19:13:42.762788+00:00
- actor: claude-code
  id: 01m918gwy1pcvd84zfc0h5s2cx
  text: |-
    ### implement — changed
    - evidence: `swift test --filter AgentRowListMixedKindsTests` RED (compile: no `segment:` init, no `AgentRowListScope(list:)`, no `rowSegments`), then GREEN 10 tests / 16 cases. Root `swift test`: 2395 Swift Testing tests in 300 suites passed, 58 tests in 12 suites passed, exit 0, no compiler warnings. `swift build --build-tests` of ScreenshotTests and IntegrationTests: build complete (not run, window hold).
    - files: Sources/AgentViewKit/Lists/AgentRowList.swift, Sources/AgentViewKit/Lists/AgentRowListCommands.swift, Sources/AgentViewKit/Lists/AgentRowSection.swift, Tests/AgentViewKitTests/Lists/AgentRowListMixedKindsTests.swift (new), Tests/AgentViewKitTests/Lists/AgentRowListKeysTests.swift (setup only, way (a)), Tests/AgentViewKitTests/Lists/AgentRowSectionHeaderTests.swift (setup only, way (a)), ScreenshotTests/Tests/ScreenshotTests/RowSectionGalleryFixtures.swift, ScreenshotTests/Tests/ScreenshotTests/HostedSnapshotTests.swift
    - discoveries: `AgentRowListScope.rowKind` is now `String?` (nil for `init(list:)`); `rowSegment(for:)` stops with preconditionFailure on a scope with no row kind. In a ControlProbe layout the `.isSelected` trait of the current row lands on the content element in the row element, not on the row group, so the test reads the subtree of the row element. Esc is checked as in AgentRowListKeysTests (the list takes the key); the focus move itself needs geometry, so the hosted run must show it.
    - open (HOLD, window runs): `swift test --package-path IntegrationTests --filter AgentRowList`; ScreenshotTests snapshot `row-list-mixed` in light and dark. Description checkboxes not ticked.
    - next: run the held window runs when the screen is free, then /review
  timestamp: 2026-12-04T19:29:28.513168+00:00
position_column: done
position_ordinal: fffffffffb80
title: AgentRowList shows rows of more than one kind in one list
---
Request of testudoapp-d2 (2026-12-04), for Testudo steps A5 (Tools view) and B2 (Agents view). The Testudo drill-down view (`TestudoApp/Sources/TestudoKit/DrillDown/DrillDownView.swift`, commit 6794bde) shows lists that mix row kinds: the Tools list (MCP servers and their tools, in sections), and lists with a "new entry" row at the end (New Agent, New Skill, New Marketplace) after the item rows. Today the view keeps only the rows of one kind (`rows(of:)`), and logs an error for the other rows (`reportOtherKinds(than:)`).

## What

The cause: the `Item` of `AgentRowList` is generic, so a host can already give an enum of row kinds and switch in the `row` builder. But the focus segment of each row is `AgentRowListScope.rowKind` + the id (`AgentRowListScope.rowSegment(for:)`, `Sources/AgentViewKit/Lists/AgentRowList.swift`), so all the rows of one list have ONE segment kind. The command target of the list (`AgentRowListTarget`, `Sources/AgentViewKit/Lists/AgentRowListCommands.swift`) finds the focused row with `path.segments.last { $0.kind == rowKind }`, moves with `FocusSegment(kind: rowKind, id: next)`, and keeps `rowIDs: [String]`. A host whose rows have different segment kinds (Testudo `DrillRow.step.kind`: server, tool, newAgent ...) cannot use one list.

Change: each row of a list has its own focus segment (kind and id), given by the host.
- [ ] `Sources/AgentViewKit/Lists/AgentRowList.swift`: add two public inits, flat and sectioned, that take `segment: @escaping (Item) -> FocusSegment` in place of `id: KeyPath<Item, String>`, and `current: FocusSegment?`. The scope gets `public init(list: FocusSegment)` with no row kind for these lists; `AgentRowListScope.rowIdentifier(for segment: FocusSegment) -> String` gives `agent-row-<list>/<kind>:<id>` (the same text as today for a one-kind list). The existing inits stay, and map to the new path with `FocusSegment(kind: scope.rowKind, id: item[keyPath: id])`, so `SessionListView`, `ConnectionsView` and their tests do not change.
- [ ] `Sources/AgentViewKit/Lists/AgentRowSection.swift`: `AgentRowListEntry.row` and `AgentRowEntryID.row` carry the `FocusSegment` of the row in place of the id string. Two rows of different kinds can have the same id.
- [ ] `Sources/AgentViewKit/Lists/AgentRowListCommands.swift`: the target keeps `rowSegments: [FocusSegment]` in place of `rowKind` and `rowIDs`. The focused row is the last segment of the path that is in `rowSegments`; the next row is the next segment in list order, of any kind; Return opens the item of that segment.
- [ ] Doc comments (ASD-STE100) of `AgentRowList` and `AgentRowListScope` tell how to make a list of mixed rows (an enum `Item`, a switch in `row`, and `segment`).
- [ ] Gallery: add the case `row-list-mixed` to `ScreenshotTests/Tests/ScreenshotTests/RowSectionGalleryFixtures.swift` and `HostedSnapshotTests.swift` (beside `row-sections`): a section "Servers" with two server rows, each followed by tool rows, and a last "New Server" row of its own kind.

## Acceptance Criteria

- [ ] One `AgentRowList` with items of two segment kinds (`server:a`, `tool:a.read`, `tool:a.write`, `newServer:new`) in two sections shows all four rows and both headers, in list order.
- [ ] The Down Arrow from `server:a` moves the focus to `tool:a.read`, then to `tool:a.write`, then to `newServer:new`; the Up Arrow moves back; Return on each row calls `onOpen` with the item of that row; Esc moves the focus to the list.
- [ ] `current: FocusSegment(kind: "tool", id: "a.read")` marks that row only, also when a row of another kind has the id `a.read`.
- [ ] Each row element has the identifier `AgentRowListScope.rowIdentifier(for: segment)`, so `agent-row-<list>/tool:a.read`.
- [ ] All existing tests of `Tests/AgentViewKitTests/Lists/` and the hosted `IntegrationTests/Tests/IntegrationTests/Lists/AgentRowList*HostedTests.swift` pass with no change.

## Tests

- [ ] Add `Tests/AgentViewKitTests/Lists/AgentRowListMixedKindsTests.swift`: drive the command target of a mixed list (as `AgentRowListKeysTests.swift` does) for the move, open and Esc criteria, and check the row identifiers and the `current` mark in a `ControlProbe.host(_:size:_:)` layout (a window that is never ordered in). It fails before the change: no public init takes `segment:`.
- [ ] Run `swift test --filter "AgentRowList|AgentRowSection"` at the root: all pass. Then the root `swift test`: all pass.
- [ ] Run `swift test --package-path IntegrationTests --filter AgentRowList`: all pass. HOLD: this is a window run; run it only when Testudo says the screen is free (user order of 2026-12-04).
- [ ] Run the hosted snapshot tests in `ScreenshotTests/` so `row-list-mixed` is written; look at it in light and dark. Same HOLD as above.

## Workflow

- Use `/tdd`: write failing tests first, then implement to make them pass.