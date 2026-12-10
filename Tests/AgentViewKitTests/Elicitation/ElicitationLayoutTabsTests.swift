import FoundationModelsACP
import SwiftUI
import Testing

@testable import AgentViewKit

/// Tests of the choice between one form and tabs in the default layout of an
/// elicitation form (``ElicitationLayoutContext/usesTabs``).
///
/// HIG Tab views: "Avoid providing more than six tabs in a tab view." The
/// default layout shows the fields of a form with six fields or fewer in one
/// form, and it never shows more than six tabs.
@Suite @MainActor struct ElicitationLayoutTabsTests {
  /// The context of a form with `count` optional text fields.
  ///
  /// - Parameters:
  ///   - count: The number of fields.
  ///   - tabThreshold: The largest number of fields that show in one form.
  /// - Returns: The layout context.
  static func context(fields count: Int, tabThreshold: Int) -> ElicitationLayoutContext {
    let fields = (0..<count).map { index in
      ElicitationFieldContext(
        schema: ElicitationFieldSchema(
          name: "f\(index)", title: "Field \(index)", description: nil, required: false,
          kind: .text(minLength: nil, maxLength: nil, pattern: nil, format: nil), defaultValue: nil),
        value: .constant(nil))
    }
    return ElicitationLayoutContext(fields: fields, tabThreshold: tabThreshold)
  }

  /// A production change that fails this test: the default threshold puts a
  /// form of two to six fields behind tabs.
  @Test func aFormOfSixFieldsShowsInOneFormByDefault() {
    let context = Self.context(fields: ElicitationLayout.maximumTabCount, tabThreshold: ElicitationLayout.defaultTabThreshold)

    #expect(!context.usesTabs)
  }

  /// A production change that fails this test: a form with more fields than
  /// the HIG limit of tabs shows one tab for each field.
  @Test func aFormOfSevenFieldsShowsNoTabsWithAnyThreshold() {
    let context = Self.context(fields: ElicitationLayout.maximumTabCount + 1, tabThreshold: 1)

    #expect(!context.usesTabs)
  }

  /// A production change that fails this test: the threshold of the host
  /// does not put a form of two fields behind tabs.
  @Test func aFormAboveTheThresholdOfTheHostShowsTabs() {
    let context = Self.context(fields: 2, tabThreshold: 1)

    #expect(context.usesTabs)
  }
}
