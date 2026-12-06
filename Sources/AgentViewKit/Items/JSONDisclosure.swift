import EditorStyle
import EditorSwiftUI
import EditorText
import EditorTheme
import FoundationModelsACP
import SwiftUI

/// A collapsible block with a title and a monospaced JSON text (plan.md §9 A2):
/// a disclosure group with the header line of each row (``RowDisclosureStyle``),
/// in a row card, or with no card when it is in the card of another row.
///
/// ``UnknownItemView`` uses this view. The expanded state is in the
/// ``ExpandedBlocksStore`` of the environment, keyed by the record id. When
/// the environment has no store, the view uses a store of its own.
struct JSONDisclosure: View {
  /// The identifier of the record. The store keys the state by this value.
  let id: String

  /// The title of the block.
  let title: String

  /// The JSON text that the expanded block shows.
  let json: String

  /// The accessibility identifier of the block: the identifier of its header,
  /// the disclosure element with the title as its label.
  let identifier: String

  /// The store that the view uses when the environment has no store.
  @State private var ownStore: ExpandedBlocksStore

  @Environment(\.expandedBlocksStore) private var environmentStore
  /// Makes the block.
  ///
  /// - Parameters:
  ///   - id: The identifier of the record.
  ///   - title: The title of the block.
  ///   - json: The JSON text to show.
  ///   - identifier: The accessibility identifier of the block.
  ///   - isExpanded: The start state when the environment has no store.
  init(id: String, title: String, json: String, identifier: String, isExpanded: Bool) {
    self.id = id
    self.title = title
    self.json = json
    self.identifier = identifier
    let store = ExpandedBlocksStore()
    if isExpanded {
      store.expand(id: id)
    }
    _ownStore = State(initialValue: store)
  }

  var body: some View {
    let store = environmentStore ?? ownStore
    let id = id
    DisclosureGroup(
      isExpanded: Binding(
        get: { store.isExpanded(id: id) },
        set: { isExpanded in
          if isExpanded {
            store.expand(id: id)
          } else {
            store.collapse(id: id)
          }
        }
      )
    ) {
      // A read-only EditorKit view, so that the JSON is part of the one
      // selection of the thread (Docs/decisions/text-selection.md).
      PreviewField(.code(json, language: LanguageID("json")))
        .frame(maxWidth: .infinity, alignment: .leading)
    } label: {
      // The identifier names the header, the disclosure element with the
      // title as its label. On the disclosure, it would name the container
      // of the group, which has no label, and which SwiftUI can merge into
      // the container of a row (`contentContainer(identifier:)`).
      RowTitle(title)
        .accessibilityIdentifier(identifier)
    }
    .disclosureGroupStyle(RowDisclosureStyle(title: title))
    .rowCard()
  }
}

/// The style of a disclosure group that is a row of a conversation: the
/// header is one EditorKit `EditorPlainButton` with the columns of each row
/// (``RowHeader``), with the code symbol, the label of the group, and the
/// chevron of the rows (``RowChevron``) in the action column. The content
/// stands one tile gap below the header while the group is open.
struct RowDisclosureStyle: DisclosureGroupStyle {
  /// The accessibility label of the header button.
  let title: String

  func makeBody(configuration: Configuration) -> some View {
    ContentTileStack {
      EditorPlainButton(title) {
        configuration.isExpanded.toggle()
      } label: {
        RowHeader {
          EditorSymbolImage(systemName: AgentSymbol.codeBlock, tone: .neutral)
        } title: {
          configuration.label
        } action: {
          RowChevron(isExpanded: configuration.isExpanded)
        }
        .contentShape(Rectangle())
      }
    } body: {
      if configuration.isExpanded {
        configuration.content
      }
    }
    .accessibilityElement(children: .contain)
  }
}

// MARK: - Previews

/// A JSON value of the previews, in a block that starts open or closed.
private struct JSONDisclosureSample: View {
  /// The identifier of the record and the accessibility identifier of the
  /// block.
  private static let identifier = "preview-json"

  /// The JSON value that the block shows.
  let json: JSONValue

  /// Whether the block starts open.
  let isExpanded: Bool

  var body: some View {
    JSONDisclosure(
      id: Self.identifier, title: PreviewFixtures.reviewSummaryKind, json: json.prettyPrinted,
      identifier: Self.identifier, isExpanded: isExpanded
    )
    .frame(width: PreviewFixtures.narrowWidth)
    .padding()
  }
}

#Preview("Small JSON, closed") {
  JSONDisclosureSample(json: PreviewFixtures.smallJSON, isExpanded: false)
}

#Preview("Small JSON, open") {
  JSONDisclosureSample(json: PreviewFixtures.smallJSON, isExpanded: true)
}

#Preview("Deep JSON with long values, closed") {
  JSONDisclosureSample(json: PreviewFixtures.deepJSON, isExpanded: false)
}

#Preview("Deep JSON with long values, open") {
  EditorScrollView {
    JSONDisclosureSample(json: PreviewFixtures.deepJSON, isExpanded: true)
  }
}
