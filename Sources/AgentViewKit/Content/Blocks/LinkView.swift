import AppKit
import EditorStyle
import EditorSwiftUI
import EditorTheme
import FoundationModelsACP
import LinkPresentation
import SwiftUI

/// The default view of a resource link block (plan.md §4, §9 A2, §9 F).
///
/// The view shows an `LPLinkView` card with the name of the resource. When
/// the link has icons, the view loads the first icon and shows it on the
/// card. The card does not get other metadata from the network. The card is
/// EditorKit's `EditorLink`: a press on the card opens the link through the
/// `openURL` action of the environment, so the link opens in the browser of
/// the user, and the URI is its help text. A link with a URI that is
/// not a URL shows the name and the URI as text.
///
/// The view shows an ACP `ResourceLink`, such as a link that a transcript
/// entry holds.
public struct LinkView: View {
  /// The accessibility identifier of the card.
  public static let cardIdentifier = "link-card"

  /// The accessibility identifier of the path chip, for a link to a file.
  public static let pathIdentifier = "link-path"

  /// The largest width of the card, in points at the default theme font. The
  /// system draws the text of the card, but the card stands among the text of
  /// the transcript, so its measure scales with that text.
  private static let maximumCardWidth: CGFloat = 400

  /// The ACP link to show.
  let link: FoundationModelsACP.ResourceLink

  /// The loaded first icon of the link, or `nil`.
  @State private var icon: NSImage?

  @Environment(\.editorStyle) private var editorStyle
  @Environment(\.editorTheme) private var editorTheme
  @Environment(\.themeSecondary) private var themeSecondary
  @ThemeFontScale(.display) private var fontScale

  /// Makes the view of an ACP resource link.
  ///
  /// - Parameter link: The ACP link to show, as the entry holds it.
  public init(link: FoundationModelsACP.ResourceLink) {
    self.link = link
  }

  public var body: some View {
    let name = link.name
    let uri = link.uri
    let iconSource = link.icons?.first?.src
    if let path = link.localPath {
      AgentPathChip(path: path, identifier: Self.pathIdentifier)
    } else if let url = URL(string: uri) {
      EditorLink(name, destination: url) {
        LinkCard(name: name, url: url, icon: icon)
          .allowsHitTesting(false)
          .frame(maxWidth: Self.maximumCardWidth * fontScale, alignment: .leading)
      }
      .accessibilityLabel(name)
      .accessibilityHint(uri)
      .accessibilityIdentifier(Self.cardIdentifier)
      .task(id: iconSource) {
        icon = await Self.loadIcon(from: iconSource)
      }
    } else {
      VStack(alignment: .leading, spacing: editorStyle.spacing.xs) {
        Text(name)
        Text(uri)
          .font(editorTheme.font(for: .ui, style: .caption))
          .foregroundStyle(themeSecondary)
      }
      .accessibilityElement(children: .combine)
    }
  }

  /// Loads the image of an icon.
  ///
  /// - Parameter iconSource: The URI of the icon, or `nil`.
  /// - Returns: The image, or `nil` when there is no icon, when its source
  ///   is not a URL, or when the load fails.
  private static func loadIcon(from iconSource: String?) async -> NSImage? {
    guard let source = iconSource.flatMap({ URL(string: $0) }),
      let (data, _) = try? await URLSession.shared.data(from: source)
    else { return nil }
    return NSImage(data: data)
  }
}

nonisolated extension FoundationModelsACP.ResourceLink {
  /// The absolute path of the file that the URI names, or `nil` for a URI
  /// that is neither a `file:` URL nor an absolute path.
  ///
  /// A file is a path chip of the kit, not a web card (``AgentPathChip``).
  var localPath: String? {
    if uri.hasPrefix("/") { return uri }
    guard let url = URL(string: uri), url.isFileURL else { return nil }
    return url.path(percentEncoded: false)
  }
}

/// An `LPLinkView` card with metadata that the kit makes.
private struct LinkCard: NSViewRepresentable {
  /// The name of the resource.
  let name: String

  /// The URL of the link.
  let url: URL

  /// The icon to show, or `nil`.
  let icon: NSImage?

  func makeNSView(context: Context) -> LPLinkView {
    context.coordinator.remember(name: name, url: url, icon: icon)
    return LPLinkView(metadata: metadata)
  }

  func updateNSView(_ view: LPLinkView, context: Context) {
    guard !context.coordinator.shows(name: name, url: url, icon: icon) else { return }
    context.coordinator.remember(name: name, url: url, icon: icon)
    view.metadata = metadata
  }

  func makeCoordinator() -> Coordinator {
    Coordinator()
  }

  /// Keeps the name, the URL and the icon that the card shows, so that an
  /// update with the same values does not make the metadata again.
  final class Coordinator {
    /// The name that the card shows.
    private var name: String?

    /// The URL that the card shows.
    private var url: URL?

    /// The icon that the card shows.
    private var icon: NSImage?

    /// Tells whether the card shows a name, a URL and an icon.
    ///
    /// - Parameters:
    ///   - name: The name of the resource.
    ///   - url: The URL of the link.
    ///   - icon: The icon, or `nil`.
    /// - Returns: `true` when the card shows the same name, the same URL and
    ///   the same icon object.
    func shows(name: String, url: URL, icon: NSImage?) -> Bool {
      self.name == name && self.url == url && self.icon === icon
    }

    /// Records the name, the URL and the icon that the card shows.
    ///
    /// - Parameters:
    ///   - name: The name of the resource.
    ///   - url: The URL of the link.
    ///   - icon: The icon, or `nil`.
    func remember(name: String, url: URL, icon: NSImage?) {
      self.name = name
      self.url = url
      self.icon = icon
    }
  }

  /// The metadata of the card: the URL, the name, and the icon.
  private var metadata: LPLinkMetadata {
    let metadata = LPLinkMetadata()
    metadata.originalURL = url
    metadata.url = url
    metadata.title = name
    metadata.iconProvider = icon.map { NSItemProvider(object: $0) }
    return metadata
  }
}

#Preview("Resource link") {
  LinkView(
    link: ResourceLink(
      name: "Package.swift", uri: PreviewFixtures.projectDirectory.appending(path: "Package.swift").absoluteString,
      description: "The manifest of the package.", title: "Package manifest"))
}
