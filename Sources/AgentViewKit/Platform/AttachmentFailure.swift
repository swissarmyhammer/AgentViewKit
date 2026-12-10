import Foundation

/// An attachment verb that the ``AttachmentPresenter`` could not start, which
/// the scope shows to the person in an alert (HIG Writing: "When an error
/// message is necessary, display it as close to the problem as possible";
/// card ^twkd2yt).
///
/// The alert shows at the view of the attachment scope.
enum AttachmentFailure: Equatable {
  /// The workspace did not open the file.
  case open(Attachment)

  /// The share picker had no view in a window to show at.
  case share([Attachment])

  /// The title of the alert, which names the file.
  var title: String {
    switch self {
    case .open(let file):
      String(localized: "The file “\(file.name)” could not be opened.", bundle: .module)
    case .share(let files) where files.count == 1:
      String(localized: "The file “\(files[0].name)” could not be shared.", bundle: .module)
    case .share(let files):
      String(localized: "The \(files.count) files could not be shared.", bundle: .module)
    }
  }

  /// The text of the alert below the title: what the person can do.
  var message: String {
    switch self {
    case .open:
      String(localized: "No app opened it. Choose Reveal in Finder to open it from the Finder.", bundle: .module)
    case .share:
      String(localized: "Scroll the file into view, then choose Share… again.", bundle: .module)
    }
  }
}
