import Foundation
import FoundationModelsACPAgent

/// A local folder marketplace that gives the profile of the demo agent with
/// no network request.
///
/// FoundationModelsACPAgent has no compiled profile (its decision D226). It
/// reads the default profiles `large`, `medium` and `small` from the
/// `profiles` folder of each skills marketplace of the
/// `tools.skills.marketplaces` list. The default list is a git repository,
/// thus the agent clones it before its first model choice.
///
/// A stage of recorded sessions runs the agent with the stub model, and
/// must start with no network. Thus the stage gives the agent this local
/// marketplace (`file://` with no `.git`), which the agent reads directly.
/// The marketplace holds one file, `profiles/small.yaml`, the profile
/// ``DemoAgent/defaultProfileName`` with the model
/// ``DemoAgent/defaultProfileModel`` and its drafter
/// ``DemoAgent/defaultProfileDrafter``. ``configurationText`` names the
/// marketplace as the only marketplace of a `config.yaml`.
public struct DemoProfileMarketplace: Equatable, Sendable {
  /// The scheme of the URL of a local folder marketplace.
  static let fileScheme = "file://"

  /// The bits of the KV cache of the profile: the value of the `small`
  /// profile of the skills marketplace.
  static let kvCacheBits = 8

  /// The folder of the marketplace.
  public let folder: URL

  /// The file of the profile ``DemoAgent/defaultProfileName`` in the
  /// marketplace.
  public var profileFile: URL {
    folder
      .appending(path: ProfileLayers.folderName, directoryHint: .isDirectory)
      .appending(
        path: "\(DemoAgent.defaultProfileName).\(ProfileLayers.fileExtension)", directoryHint: .notDirectory)
  }

  /// The URL of the marketplace in the `tools.skills.marketplaces` list.
  public var url: String {
    Self.fileScheme + folder.path(percentEncoded: false)
  }

  /// The `tools` section of a `config.yaml` whose marketplace list holds
  /// only this marketplace. The list of a higher layer takes the place of
  /// the default list, thus the agent clones no git marketplace.
  public var configurationText: String {
    "tools:\n  skills:\n    marketplaces: [{url: \"\(url)\"}]\n"
  }

  /// The text of the profile file: the `small` profile of the skills
  /// marketplace, with the model and the drafter of the demo.
  static var profileText: String {
    "description: The profile of the AgentViewKit demo.\n"
      + "standard:\n"
      + "  - repo: \(DemoAgent.defaultProfileModel)\n"
      + "    drafter: \(DemoAgent.defaultProfileDrafter)\n"
      + "kvBits: \(kvCacheBits)\n"
  }

  /// Makes the marketplace in `folder`, and writes ``profileFile``.
  ///
  /// - Parameter folder: The folder of the marketplace. The function makes
  ///   it when it is missing.
  /// - Returns: The marketplace.
  /// - Throws: The error of the file manager.
  public static func make(at folder: URL) throws -> DemoProfileMarketplace {
    let marketplace = DemoProfileMarketplace(folder: folder)
    try FileManager.default.createDirectory(
      at: marketplace.profileFile.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data(profileText.utf8).write(to: marketplace.profileFile, options: .atomic)
    return marketplace
  }

  /// Writes the `config.yaml` of the user layer of the demo agent below a
  /// configuration root: `leading`, then ``configurationText``.
  ///
  /// The user layer is the dotfolder ``DemoAgent/agentDotfolderName``
  /// below the configuration root (`XDG_CONFIG_HOME`). The function makes
  /// it when it is missing.
  ///
  /// - Parameters:
  ///   - configurationRoot: The configuration root of the agent.
  ///   - leading: The text before the `tools` section, such as
  ///     ``DemoAgent/defaultProfileText``. The default is no text.
  /// - Returns: The file.
  /// - Throws: The error of the file manager.
  @discardableResult
  public func writeUserLayerConfiguration(below configurationRoot: URL, after leading: String = "") throws -> URL {
    let userLayer = DemoAgent.userLayerDirectory(below: configurationRoot)
    try FileManager.default.createDirectory(at: userLayer, withIntermediateDirectories: true)
    let file = userLayer.appending(path: RecordedSessionsStage.profileFileName, directoryHint: .notDirectory)
    try Data((leading + configurationText).utf8).write(to: file, options: .atomic)
    return file
  }
}
