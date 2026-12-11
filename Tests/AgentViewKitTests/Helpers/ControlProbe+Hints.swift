import AppKit
import EditorTestSupport
import SwiftUI

/// Reads the accessibility hint of the elements of a view.
///
/// On macOS, SwiftUI puts both the hint of `.accessibilityHint(_:)` and the
/// text of a `.help(_:)` tooltip in the AX help of an element. So an element
/// with no AX help shows no tooltip, and an element whose AX help is a text
/// gives VoiceOver that text as its hint.
extension ControlProbe {
  /// The selector of the AX help of an element: the accessibility hint, and
  /// the text of a tooltip.
  static let hintSelector = "accessibilityHelp"

  /// The accessibility hint of `node`.
  ///
  /// - Parameter node: The element.
  /// - Returns: The hint, or `nil` when the element has no hint or an empty
  ///   one.
  static func hint(of node: NSObject) -> String? {
    accessibilityString(hintSelector, of: node).flatMap { $0.isEmpty ? nil : $0 }
  }

  /// Reads the accessibility hint of the one element of `view` whose
  /// accessibility identifier is `identifier`.
  ///
  /// - Parameters:
  ///   - identifier: The accessibility identifier of the element.
  ///   - view: The view to lay out.
  /// - Returns: `nil` when no single element has the identifier. Otherwise
  ///   the hint of the element, which is `nil` when the element has no hint.
  static func hint(of identifier: String, in view: some View) async -> String?? {
    await read(identifier, in: view, hint(of:))
  }

  /// The accessibility hint of each element of `view` that has one, with
  /// the elements in each container.
  ///
  /// - Parameter view: The view to lay out.
  /// - Returns: The hints, in the order of the tree.
  static func hints(in view: some View) async -> [String] {
    await host(view) { hosting in
      accessibilityNodes(of: hosting).flatMap { accessibilitySubtree(of: $0) }.compactMap(hint(of:))
    }
  }
}
