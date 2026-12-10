import EditorStyle
import EditorSwiftUI
import EditorTheme
import FoundationModelsACP
import SwiftUI

// MARK: - Layout context

/// The data that the kit gives to the layout slot of an elicitation form
/// (plan.md §13.1, §13.2).
///
/// The default layout is ``ElicitationLayout``. A custom layout gets the same
/// context from ``SwiftUI/View/elicitationLayout(_:)``. Show each field with
/// ``ElicitationFieldView``, so that the field overrides apply.
public struct ElicitationLayoutContext {
  /// The context of each field, in the order of the form.
  public let fields: [ElicitationFieldContext]

  /// The largest number of fields that the layout shows inline. A form with
  /// more fields, and with no more fields than
  /// ``ElicitationLayout/maximumTabCount``, shows one tab for each field.
  public let tabThreshold: Int

  /// Makes a layout context.
  ///
  /// - Parameters:
  ///   - fields: The context of each field.
  ///   - tabThreshold: The largest number of fields that show inline.
  public init(fields: [ElicitationFieldContext], tabThreshold: Int) {
    self.fields = fields
    self.tabThreshold = tabThreshold
  }

  /// Whether the layout shows one tab for each field. This is `true` when
  /// the form has more than ``tabThreshold`` fields, and no more fields than
  /// ``ElicitationLayout/maximumTabCount``. A form with more fields shows
  /// each field in one form, so the layout never shows more than six tabs.
  public var usesTabs: Bool {
    fields.count > tabThreshold && fields.count <= ElicitationLayout.maximumTabCount
  }
}

// MARK: - Tab marks

/// The text of the required mark and the answered mark of a field tab
/// (plan.md §13.1).
///
/// VoiceOver reads this text as the value of the tab.
public nonisolated enum ElicitationTabMarks {
  /// The mark of a field that must have an answer.
  public static var required: String {
    String(localized: "Required", bundle: .module)
  }
  /// The mark of a field that can stay empty.
  public static var optional: String {
    String(localized: "Optional", bundle: .module, comment: "The mark of a field tab whose field can stay empty.")
  }
  /// The mark of a field with an answer that passes validation.
  public static var answered: String {
    String(localized: "Answered", bundle: .module, comment: "The mark of a field tab with a valid answer.")
  }
  /// The mark of a field with no valid answer.
  public static var notAnswered: String {
    String(localized: "No answer", bundle: .module, comment: "The mark of a field tab with no valid answer.")
  }

  /// The accessibility value of a tab.
  ///
  /// - Parameters:
  ///   - required: Whether the field must have an answer.
  ///   - answered: Whether the field has an answer that passes validation.
  /// - Returns: The two marks in one localized string, such as "Required,
  ///   Answered".
  public static func text(required: Bool, answered: Bool) -> String {
    let requiredMark = required ? Self.required : optional
    let answeredMark = answered ? Self.answered : notAnswered
    return String(
      localized: "elicitation-tab.marks", defaultValue: "\(requiredMark), \(answeredMark)", bundle: .module,
      comment: "The VoiceOver value of a field tab: whether the field is required, then whether it has an answer.")
  }
}

// MARK: - Default layout

/// The default layout of an elicitation form (plan.md §13.1).
///
/// When ``ElicitationLayoutContext/usesTabs`` is `false`, the layout shows
/// each field inline, in one form. Otherwise it shows a row of tab chips and
/// the field of the selected tab. Each chip shows the title, the required
/// mark, and the answered mark of its field. The selected chip sits on the
/// shared selection surface of EditorKit.
///
/// The layout never shows more than ``maximumTabCount`` tabs (HIG Tab views:
/// "Avoid providing more than six tabs in a tab view. Having more than six
/// tabs can be overwhelming and create layout issues."). By default it shows
/// tabs for no form: a form of six fields or fewer shows in one form, and a
/// form with more fields shows in one form too.
public struct ElicitationLayout: View {
  /// The largest number of tabs that the layout shows (HIG Tab views).
  public nonisolated static let maximumTabCount = 6

  /// The default largest number of fields that show inline: the largest
  /// number of tabs, so a form shows its fields in one form by default.
  public nonisolated static let defaultTabThreshold = maximumTabCount

  /// The symbol of a tab with an answer.
  static let answeredSymbol = ItemStatus.completed.systemImage
  /// The symbol of a tab with no answer.
  static let notAnsweredSymbol = AgentSymbol.notChosen
  /// The radius step of a tab chip: the medium radius, the corners of a chip
  /// of the kit. The edge of the chip and the shared selection surface of the
  /// selected tab both have this shape.
  static let tabRadius = EditorStyle.Radius.medium

  /// The context of the layout.
  let context: ElicitationLayoutContext

  /// The name of the field of the selected tab, or `nil` for the first
  /// field.
  @State private var selection: String?

  @Environment(\.editorStyle) private var editorStyle

  /// Makes the default layout.
  ///
  /// - Parameter context: The context of the layout.
  public init(context: ElicitationLayoutContext) {
    self.context = context
  }

  public var body: some View {
    if context.usesTabs {
      tabbed
    } else {
      VStack(alignment: .leading, spacing: editorStyle.tile.gap) {
        ForEach(context.fields, id: \.schema.name) { field in
          ElicitationFieldView(context: field)
        }
      }
    }
  }

  /// The tab row and the field of the selected tab.
  private var tabbed: some View {
    let selected =
      context.fields.first { $0.schema.name == selection } ?? context.fields.first
    return VStack(alignment: .leading, spacing: editorStyle.tile.gap) {
      EditorScrollView(.horizontal) {
        HStack(spacing: editorStyle.spacing.xs) {
          ForEach(context.fields, id: \.schema.name) { field in
            let name = field.schema.name
            ElicitationTabChip(field: field, isSelected: name == selected?.schema.name) {
              selection = name
            }
          }
        }
      }
      .scrollIndicators(.hidden)
      if let selected {
        ElicitationFieldView(context: selected)
          .id(selected.schema.name)
      }
    }
  }
}

// MARK: - Slot

/// A function that makes the layout of an elicitation form.
public typealias ElicitationLayoutRenderer = @MainActor (ElicitationLayoutContext) -> AnyView

extension EnvironmentValues {
  /// The override of the layout of an elicitation form, or `nil` for
  /// ``ElicitationLayout``.
  @Entry public var elicitationLayoutOverride: ElicitationLayoutRenderer? = nil

  /// The largest number of fields that an elicitation form shows inline.
  @Entry public var elicitationTabThreshold: Int = ElicitationLayout.defaultTabThreshold
}

extension View {
  /// Sets the largest number of fields that each elicitation form in this
  /// view shows inline. A form with more fields shows tabs, while it has no
  /// more fields than ``ElicitationLayout/maximumTabCount``.
  ///
  /// - Parameter tabThreshold: The largest number of inline fields.
  /// - Returns: A view that gives the threshold to its subtree.
  public func elicitationLayout(tabThreshold: Int) -> some View {
    environment(\.elicitationTabThreshold, tabThreshold)
  }

  /// Replaces the layout of each elicitation form in this view.
  ///
  /// - Parameter content: The function that makes the layout.
  /// - Returns: A view that gives the override to its subtree.
  public func elicitationLayout<Content: View>(
    @ViewBuilder _ content: @escaping @MainActor (ElicitationLayoutContext) -> Content
  ) -> some View {
    environment(\.elicitationLayoutOverride) { context in AnyView(content(context)) }
  }
}

#Preview("Form layout") {
  @Previewable @State var answers: [String: JSONValue] = [:]
  ElicitationLayout(
    context: ElicitationLayoutContext(
      fields: PreviewFixtures.ElicitationFields.all.map { PreviewFixtures.fieldContext($0, answers: $answers) },
      tabThreshold: ElicitationLayout.defaultTabThreshold))
}
