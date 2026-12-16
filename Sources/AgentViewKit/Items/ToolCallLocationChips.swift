import EditorStyle
import EditorSwiftUI
import SwiftUI

/// The locations of a tool call as a row of chips that wraps.
///
/// Each location is a file path, so each chip is the EditorKit `PathChip` of
/// its path: the document symbol, the name of the file with the line when
/// there is one, and the folder of the path, with the full path in its help
/// tag. The row is a compound view of the kit around the chip of EditorKit,
/// which keeps the look of a chip.
///
/// A press on a chip changes the files of the inspector of the environment,
/// as a press on an ``AttachmentView`` does (a click selects, a Command-click
/// adds or takes out, a Shift-click extends): the inspector of the host in
/// the host mode of a thread view, otherwise the ``InspectorSelection``.
/// While the
/// inspector shows the file, the chip shows the soft accent fill of its
/// selection, and while its scope holds the focus, the stronger accent fill,
/// both in the corners of the chip (`.step(.medium)`, the corners of an
/// EditorKit `PathChip`; EditorKit style.md, "Selection and focus"). The
/// chip is the
/// scope of the file (`agentAttachment:<id>`, AVK-11), so its context menu
/// and the command palette show the ``AgentAttachmentVerb`` commands for the
/// file. The chip keeps its short label, because an ``AttachmentView`` would
/// show the whole file.
struct ToolCallLocationChips: View {
  /// One location of a tool call: a file path, and the line in the file when
  /// the source gives one.
  struct Location: Hashable, Sendable, Identifiable {
    /// The path of the file.
    let path: String

    /// The line in the file, or `nil` when the source gave none.
    let line: Int?

    /// The accessibility identifier of the chip of the location. It is the
    /// identity of the chip, so it stays the same when the call hides
    /// another location.
    let identifier: String

    /// The identity of the location: the identifier of its chip.
    var id: String { identifier }
  }

  /// The locations to show, in order.
  let locations: [Location]

  @Environment(\.editorStyle) private var editorStyle

  /// A chip for each location, in a flow layout that wraps the chips to the next line.
  var body: some View {
    EditorChipRows(spacing: editorStyle.spacing.xs) {
      ForEach(locations) { location in
        LocationChip(location: location)
      }
    }
  }
}

/// The chip of one location: the ``AgentPathChip`` of its path and line,
/// with the identifier of the location as its accessibility identifier.
private struct LocationChip: View {
  /// The location of the chip.
  let location: ToolCallLocationChips.Location

  var body: some View {
    AgentPathChip(path: location.path, isFolder: false, line: location.line, identifier: location.identifier)
  }
}

#Preview("Location chips") {
  let path = PreviewFixtures.projectDirectory.appending(path: PreviewFixtures.codeSampleFilename).path
  ToolCallLocationChips(locations: [
    ToolCallLocationChips.Location(path: path, line: nil, identifier: "preview-location-0")
  ])
  .padding()
}
