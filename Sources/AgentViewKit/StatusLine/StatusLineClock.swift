import SwiftUI

/// The time of a status line or a status bar: a new time each minute when
/// the format shows the `time` module, and the time of the input at other
/// times.
struct StatusLineClock<Content: View>: View {
  /// The definition that the view shows.
  let definition: StatusLineDefinition

  /// The time of the input.
  let date: Date

  /// The view at a time.
  @ViewBuilder let content: (Date) -> Content

  var body: some View {
    if definition.format.references.contains(StatusLineModuleID.time.rawValue) {
      TimelineView(.everyMinute) { context in
        content(context.date)
      }
    } else {
      content(date)
    }
  }
}
