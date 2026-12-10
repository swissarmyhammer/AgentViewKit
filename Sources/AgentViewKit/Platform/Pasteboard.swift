import AppKit
import SwiftUI

/// The pasteboard that the kit writes to when a user copies text.
///
/// A view gets a `Pasteboard` from its host, so that a test can give it a
/// recording fake. `NSPasteboard` conforms, and the host usually gives
/// `NSPasteboard.general`.
///
/// ApplicationServices also declares a type with the name `Pasteboard`. Code
/// that imports AppKit and this module writes `AgentViewKit.Pasteboard`.
public protocol Pasteboard: AnyObject {
  /// Replaces the contents of the pasteboard with `text`, as a plain string.
  ///
  /// - Parameter text: The text to copy.
  func copyText(_ text: String)

  /// Replaces the contents of the pasteboard with the URLs, so a paste in
  /// the Finder or in Mail gives each file.
  ///
  /// - Parameter urls: The URLs to copy, in order.
  func copyURLs(_ urls: [URL])
}

extension Pasteboard {
  /// Copies the URLs as text: the default for a pasteboard of a host that
  /// writes text only. Each URL is on a line of its own (the `url-list`
  /// template), a file URL as its path. `NSPasteboard` writes the URLs
  /// themselves, so a paste in the Finder gives the files.
  ///
  /// - Parameter urls: The URLs to copy, in order.
  public func copyURLs(_ urls: [URL]) {
    let texts = urls.map { $0.isFileURL ? $0.path(percentEncoded: false) : $0.absoluteString }
    copyText(TextTemplates.bundled.render(.urlList, model: ["urls": texts]))
  }
}

extension NSPasteboard: Pasteboard {
  /// Clears the pasteboard, then writes `text` as the `.string` type.
  ///
  /// - Parameter text: The text to copy.
  public func copyText(_ text: String) {
    clearContents()
    setString(text, forType: .string)
  }

  /// Clears the pasteboard, then writes each URL as an `NSURL`, which gives
  /// the file URL type and the URL type.
  ///
  /// - Parameter urls: The URLs to copy, in order.
  public func copyURLs(_ urls: [URL]) {
    clearContents()
    writeObjects(urls.map { $0 as NSURL })
  }
}

extension EnvironmentValues {
  /// The pasteboard that a copy action of the kit writes to.
  ///
  /// The value is `NSPasteboard.general` until a host or a test sets a
  /// different pasteboard.
  @Entry public var pasteboard: any Pasteboard = NSPasteboard.general
}
