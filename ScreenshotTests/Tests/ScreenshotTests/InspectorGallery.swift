import AgentViewKitTestSupport
import EditorInspector
import EditorTestSupport
import FoundationModelsACP
import FoundationModelsACPClient
import Quartz
import SwiftUI

@testable import AgentViewKit

/// The inspector images of the review gallery (EditorKit `style.md`, "The
/// inspector" and "Review gallery").
///
/// Each subject shows as the content of a host's inspector panel, which owns
/// the one scroll view (`.inspectorScrolling(.host)`), at the width of a
/// narrow docked panel and of a wide one. A subject of a type shows two
/// objects with different values too, one block for each object.
/// `ReviewGallery` records each image in Light and in Dark. The images are
/// for a person to look at; no test reads their pixels.
///
/// The subjects: the attachment inspector in each ``AttachmentInspectorMode``,
/// the form style of ``ConfigOptionsView``, the list style of
/// ``ToolToggles``, and the inspection of each client model. The inspectors
/// of a session, a tool call and a terminal show the names of their rows
/// (`.inspectorFieldLabels(.visible)`), as the kit tells a host to show
/// them; the other inspectors keep the default.
@MainActor
enum InspectorGallery {
  /// The width of a narrow docked panel, in points (Testudo's docked panel).
  private static let narrowWidth: CGFloat = 240

  /// The width of a wide docked panel, in points.
  private static let wideWidth: CGFloat = 640

  /// The height of each image, in points.
  private static let height: CGFloat = 560

  /// The width of the window of the built-in attachment inspector: a thread
  /// area with the inspector column at its trailing edge, in points.
  private static let builtInWidth: CGFloat = 900

  /// The width of the narrow window of the built-in attachment inspector, in
  /// points. The window holds the thread area and the inspector column, and
  /// the two columns need 294 points or more. Thus this width is more than
  /// ``narrowWidth``. The inspector column is then at its smallest width.
  private static let builtInNarrowWidth: CGFloat = 320

  /// The name of the narrow width in the name of an image of the built-in
  /// attachment inspector.
  private static let narrowName = "narrow"

  /// The name of the count in the name of an image of one object.
  private static let oneName = "one"

  /// The name of the count in the name of an image of two objects, one
  /// block for each.
  private static let twoName = "two"

  /// The panel widths of each subject, with the name of each in the image
  /// name.
  private static let widths: [(name: String, width: CGFloat)] = [
    ("narrow", narrowWidth), ("wide", wideWidth),
  ]

  /// One subject of the gallery: its name, its view of one object, and its
  /// view of two objects, one block for each, when it has one.
  struct Subject {
    /// The name of the subject in the image name, such as `tool-call`.
    let name: String

    /// The view of one object.
    let one: AnyView

    /// The view of two objects with different values, one block for each,
    /// or `nil` when the subject shows one object only.
    let several: AnyView?

    /// Makes the subject of an `Inspectable` type.
    ///
    /// - Parameters:
    ///   - name: The name of the subject.
    ///   - first: The object of the single image, and the first of the
    ///     image of two objects.
    ///   - second: The second object of the image of two objects.
    ///   - fieldLabels: How each row shows the name of its field, as the
    ///     host of the inspector sets it.
    init<Object: Inspectable>(
      _ name: String, _ first: Object, _ second: Object,
      fieldLabels: InspectorFieldLabels = .placeholder
    ) {
      self.name = name
      one = AnyView(InspectorView(first).inspectorFieldLabels(fieldLabels).agentFileTypeIcons())
      let objects = [first, second]
      several = AnyView(InspectorView(objects).inspectorFieldLabels(fieldLabels).agentFileTypeIcons())
    }

    /// Makes the subject of a client model type, which the view shows
    /// through its `InspectedClientModel`.
    ///
    /// - Parameters:
    ///   - name: The name of the subject.
    ///   - first: The model of the single image, and the first of the
    ///     image of two models.
    ///   - second: The second model of the image of two models.
    ///   - fieldLabels: How each row shows the name of its field, as the
    ///     host of the inspector sets it.
    init<Model: InspectableClientModel>(
      _ name: String, _ first: Model, _ second: Model,
      fieldLabels: InspectorFieldLabels = .placeholder
    ) {
      self.init(
        name, InspectedClientModel(first), InspectedClientModel(second), fieldLabels: fieldLabels)
    }

    /// Makes the subject of a view that shows one object.
    ///
    /// - Parameters:
    ///   - name: The name of the subject.
    ///   - view: The view.
    init(_ name: String, view: some View) {
      self.name = name
      one = AnyView(view)
      several = nil
    }

    /// Makes the subject of a view of one object and a view of several.
    ///
    /// - Parameters:
    ///   - name: The name of the subject.
    ///   - one: The view of one object.
    ///   - several: The view of two objects with different values, one
    ///     block for each.
    init(_ name: String, one: some View, several: some View) {
      self.name = name
      self.one = AnyView(one)
      self.several = AnyView(several)
    }
  }

  /// Records each inspector image in `gallery`.
  ///
  /// - Parameter gallery: The review gallery of the package.
  /// - Throws: The error of a capture or of a write.
  static func record(in gallery: ReviewGallery) async throws {
    let fixtures = try await InspectorGalleryFixtures.open()
    defer { fixtures.close() }
    let directory = try TemporaryFolder(prefix: TestFolderPrefix.agentViewKit)
    defer { directory.remove() }
    let attachment = try AttachmentFixtures.attachment(
      named: SnapshotFixtures.inspectorFileName, in: directory)
    let second = try AttachmentFixtures.attachment(
      named: SnapshotFixtures.secondInspectorFileName, in: directory)
    let host = Subject(
      "attachment-host", one: AttachmentInspector(attachment),
      several: AttachmentInspector([attachment, second]))

    try await recordBuiltInAttachmentInspector([attachment], named: Self.oneName, in: gallery)
    try await recordBuiltInAttachmentInspector(
      [attachment], named: "\(Self.narrowName)-\(Self.oneName)", width: Self.builtInNarrowWidth,
      in: gallery)
    try await recordBuiltInAttachmentInspector(
      [attachment, second], named: Self.twoName, in: gallery)
    for subject in [host] + (try fixtures.subjects) {
      try await record(subject, in: gallery)
    }
  }

  /// Records the panel images of `subject`: one object, and two when the
  /// subject has them, at each width.
  ///
  /// - Parameters:
  ///   - subject: The subject.
  ///   - gallery: The review gallery.
  /// - Throws: ``ReviewGallerySection/MissingSectionError`` when no section
  ///   knows the name of an image, or the error of a capture or of a write.
  private static func record(_ subject: Subject, in gallery: ReviewGallery) async throws {
    let views = [(Self.oneName, subject.one)] + (subject.several.map { [(Self.twoName, $0)] } ?? [])
    for (count, view) in views {
      for (widthName, width) in widths {
        let name = "inspector-\(subject.name)-\(widthName)-\(count)"
        try await gallery.record(
          suite: try ReviewGallerySection.suite(of: name),
        named: try ReviewGallerySection.imageName(of: name),
          size: CGSize(width: width, height: height), settle: hideQuickLook
        ) { _ in
          InspectorPanel(content: view)
        }
      }
    }
  }

  /// Records the built-in attachment inspector
  /// (``AttachmentInspectorMode/builtIn``): the trailing inspector column of
  /// `.attachmentInspector(selection:)` beside a transcript, with one
  /// selected file or two, one block for each file (card ^4138tmp).
  ///
  /// A window of ``builtInNarrowWidth`` makes the inspector column narrow,
  /// so the image shows the narrow form of the ``BlockHeader`` of each
  /// block when its title and its buttons do not fit on one line (card
  /// ^acb63es).
  ///
  /// - Parameters:
  ///   - attachments: The selected files, in selection order.
  ///   - name: The end of the image name: the count, ``oneName`` or
  ///     ``twoName``, after the width name for a narrow window.
  ///   - width: The width of the window, in points.
  ///   - gallery: The review gallery.
  /// - Throws: ``ReviewGallerySection/MissingSectionError`` when no section
  ///   knows the name of the image, or the error of a capture or of a write.
  private static func recordBuiltInAttachmentInspector(
    _ attachments: [AgentViewKit.Attachment], named name: String, width: CGFloat = builtInWidth,
    in gallery: ReviewGallery
  ) async throws {
    let selection = InspectorSelection(attachments: attachments)
    let imageName = "inspector-attachment-builtin-\(name)"
    try await gallery.record(
      suite: try ReviewGallerySection.suite(of: imageName),
        named: try ReviewGallerySection.imageName(of: imageName),
      size: CGSize(width: width, height: height),
      settle: hideQuickLook
    ) { _ in
      GlassSnapshotTests.backdrop
        .attachmentInspector(selection: selection)
    }
  }

  /// Hides the live `QLPreviewView` of an attachment preview. QuickLook draws
  /// the preview out of process, and no event tells when it is drawn, so the
  /// image shows the place of the preview on each run
  /// (``HostedSnapshotTests/theAttachmentInspector()``).
  ///
  /// - Parameter mount: The mounted view.
  private static func hideQuickLook(_ mount: ReviewMount) async throws {
    mount.hideViews(of: [QLPreviewView.self])
  }
}

/// A host's inspector panel: the one scroll view of the panel, with the
/// inspector content in it, which does not scroll by itself.
private struct InspectorPanel: View {
  /// The inspector content.
  let content: AnyView

  var body: some View {
    ScrollView {
      content
    }
    .inspectorScrolling(.host)
  }
}
