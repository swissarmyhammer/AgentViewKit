import SwiftUI
import Testing

@testable import AgentViewKit

/// The environment value ``PathChipContextMenu``: the placement of a path chip
/// decides whose context menu it shows.
@Suite struct PathChipContextMenuTests {
  @Test func aChipShowsItsOwnMenuByDefault() {
    #expect(EnvironmentValues().pathChipContextMenu == .own)
  }

  @Test func theContainerValueIsSetAndRead() {
    var values = EnvironmentValues()
    values.pathChipContextMenu = .container

    #expect(values.pathChipContextMenu == .container)
  }

  @Test func theTwoValuesDiffer() {
    #expect(PathChipContextMenu.own != .container)
  }
}
