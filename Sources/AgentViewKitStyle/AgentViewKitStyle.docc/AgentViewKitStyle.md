# ``AgentViewKitStyle``

The shared look of the view kits: AgentViewKit is the shared visual layer.

## Overview

AgentViewKit is the shared visual layer of the view kits. SnapshotViewKit
and KanbanViewKit link this library, and keep no copy of the views and the
symbols in it. The AgentViewKit library builds its agent thread views on it,
and re-exports it.

The library links EditorKit only. Its dependency closure holds no ACP
package, so a view kit that must not link ACP links it.

The inspector of the view kits is EditorKit's `EditorInspector`: the
`Inspectable` protocol, `InspectorView`, the grouped `InspectorForm`, the
`InspectorActionRow` and `.inspectorPreviewFrame()`. The library keeps no
copy of them, and a view kit imports `EditorInspector` itself.

Each symbol the view kits share is EditorKit's `EditorSymbol`: a tool kind,
a file kind, a status, the severity of a notice, a closed session, and the
Reload, Dismiss, link and disclosure marks. The library and AgentViewKit draw
each symbol with EditorKit's `EditorSymbolImage`, in a tone of the theme,
with its live effect and its Reduce Motion rule, and keep no symbol table of
their own for those concepts. The change to a file of a diff is
EditorKit's `FileDiff.Operation`, which ``DiffSummary/FileSummary`` holds, and
the kind of the file is EditorKit's `EditorSymbol.FileKind(diffOperation:)`.
The library adds only the word of an operation, such as "Added", for a
view kit that names a change in its own words. A status, its symbol and its label, is EditorKit's
`EditorStatus`, which EditorKit's `EditorStatusLabel` draws.

Each chip of a file or a folder path is EditorKit's `PathChip`: the file
chips of a diff, the location chips of a tool call and the path rows of the
inspector. The library keeps no chip of its own for a path. A kit that
selects a path chip puts its selection surface in the corners of the chip,
`EditorStyle.SelectionCorners.step(.medium)`.

Each selection and each focus fill takes its corners from one EditorKit
value, `EditorStyle.SelectionCorners`: a step of the radius scale, such as
`.step(.large)` for a card, `.square` for an image, a fixed number of points
or a capsule. The library keeps no corner type of its own.

An item that a kit draws itself, such as a card, a chip, a row or a tile,
shows its selection and its focus as a fill in its own shape, never as an
outline (EditorKit style.md, "Selection and focus"):
``SwiftUI/View/selectableSurface(_:isFocused:corners:)``, inside the `.commandScope` of
the item, wraps EditorKit's `.selectableItem`, so the item shows the one
focus background of EditorKit (`EditorFocusIndicatorKind.background`) and
the scope draws no focus ring around the item. An item that takes the keyboard focus itself, such as
a focusable card, gives that focus to the same modifier in its `isFocused`
argument, and shows it as the same fill, with no ring. A part with no scope of its own inside another item,
such as a tab chip, shows its selection only with EditorKit's
`.selectionSurface(_:corners:)`, the one selection decorator of EditorKit.

The library is the one place of the focus look of the view kits
(Docs/decisions/focus-audit.md). An item with no surface of its own, such as
a message or a list, asks for the focus ring of its scope with
``SwiftUI/View/surfaceFocusRing(_:)``, which gives the one focus ring of
EditorKit (`EditorFocusIndicatorKind.ring`) through `.scopeFocusRing`, in the
corners of a step of the radius scale. A
control of a kit shows no system focus effect. An EditorKit button, toolbar
button or menu button turns off its own effect. Each other control, such as
a SwiftUI `List`, takes ``SwiftUI/View/withoutSystemFocusEffect()`` on the
control, inside each scope that draws a ring.

A text that the user can select is EditorKit's `EditorLabel`, which joins
the text selection region of the environment. A view that shows on glass and
in content, such as the explanation of a ``StatusTitleLayout``, shows its
text in a ``PlacedLabel``: an `EditorLabel` in the text color of its place.

A view of the library takes the behaviour of a kit through a style protocol
of the environment, in the shape of `ButtonStyle`. AgentViewKit gives the
button of a ``StatusBar`` the focus scope of a bar control with
``SwiftUI/View/statusBarActionStyle(_:)``.

The Trash of each view of a kit is one shared view, ``TrashList``. The
session list of AgentViewKit, the boards of KanbanViewKit and each list of
TestudoApp show it, one Trash for each view. The store of the caller keeps
the items, the selection and the pages, and the closures of the caller
(``TrashListActions``) change them. The trash commands have shared ids
(``TrashCommandVerb``): the Trash registers Put Back, Empty Trash and Delete
Immediately at the command scope path of its caller, and a list scope of the
caller registers Move to Trash and Show Trash with its own closures
(``TrashCommands``). The keys are the keys of Finder and Mail, and the alerts
have the text of Finder (``TrashConfirmation``).

## Topics

### Tiles and surfaces

- ``ContentTile``
- ``ContentTileStack``
- ``SwiftUI/View/contentTile()``
- ``SelectableSurface``
- ``SwiftUI/View/selectableSurface(_:isFocused:corners:)``
- ``SwiftUI/View/surfaceFocusRing(_:)``
- ``SwiftUI/View/withoutSystemFocusEffect()``
- ``SwiftUI/View/changeHighlightEdge(radius:isShowing:)``

### Text

- ``PlacedLabel``

### The status bar

- ``StatusBar``
- ``StatusBarPlacement``
- ``SwiftUI/View/statusBarPlacement(_:)``
- ``SwiftUI/View/statusBarPlacementSurface(radius:)``
- ``StatusBarActionButton``
- ``StatusBarActionConfiguration``
- ``StatusBarActionStyle``
- ``GlassStatusBarActionStyle``
- ``SwiftUI/View/statusBarActionStyle(_:)``
- ``StreamBannerContent``
- ``ReloadPhase``

### Diffs

- ``DiffSummary``

### The Trash

- ``TrashList``
- ``TrashListItem``
- ``TrashListActions``
- ``TrashListScope``
- ``TrashCommandVerb``
- ``TrashCommands``
- ``TrashCommandTarget``
- ``TrashConfirmation``
- ``TrashRemovalText``

### Command scopes

- ``AgentScopeKind``
