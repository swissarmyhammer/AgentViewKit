import Darwin
import Dispatch
import Foundation
import XCTest

/// A diagnostic for a slow wait of XCUITest on the demo app.
///
/// Before each click XCUITest waits for the app to idle ("Wait for ... to idle
/// ... App event loop idle notification not received, will attempt to
/// continue."), up to 60 seconds. This report tells apart three causes in one
/// run of a Mac you cannot look at:
///
/// 1. The main thread is busy in our frames: a defect of the product.
/// 2. The main thread is idle and the CPU is near zero while XCUITest still
///    waits: something keeps the run loop "not idle", such as a repeating
///    timer, a display link, an animation that never ends, the blink of a
///    caret or a progress indicator.
/// 3. The app is idle and nothing is pending: XCUITest on a loaded Mac. The
///    load average and the count of build processes tell it.
///
/// The watch costs nothing when the wait is short: a click that returns within
/// `firstReport` seconds writes nothing. A longer wait writes three reports to
/// the log of the test run, each line with the prefix `AVK-IDLE-DIAG`, so the
/// log is searched with `grep AVK-IDLE-DIAG`. The report only reads: it does not
/// change the outcome of a test.
///
/// The count of run loop timers is not public API (`CFRunLoopCopyAllTimers` does
/// not exist), so the report counts what the sample of the main thread shows:
/// the frames of `__CFRunLoopDoTimer` and of a display link. A timer that fires
/// less often than every two seconds does not show in a sample of two seconds.
enum IdleDiagnostic {
  /// The bundle identifier of the demo app.
  private static let bundleIdentifier = "org.agentviewkit.examples.AgentViewKitDemo"

  /// The file in which the app writes its own state every two seconds
  /// (`DemoIdleWatchdog`). The test run names it in the launch environment.
  /// The test runner cannot always run `ps` or `sample` on another process,
  /// but the app can always tell about itself: the wakeups of its main run loop
  /// (tens in each second: something never ends; none: the app is at rest), its
  /// CPU time, its threads and the delay of its main thread.
  static let watchdogFile = FileManager.default.temporaryDirectory.appending(
    path: "avk-idle-watchdog-\(ProcessInfo.processInfo.processIdentifier).log")

  /// The lines of the watchdog that a report shows.
  private static let watchdogLines = 4

  /// The prefix of every line of the report.
  private static let prefix = "AVK-IDLE-DIAG"

  /// The seconds after the start of the wait at which a report is written.
  private static let reportTimes: [TimeInterval] = [12, 25, 40]

  /// The seconds of a sample of the app.
  private static let sampleSeconds = 2

  /// The frames of the call graph of the main thread that a report shows.
  private static let frameLimit = 25

  /// The lines of the list of top-of-stack frames that a report shows.
  private static let topOfStackLimit = 12

  /// The build tools whose running processes slow a Mac.
  private static let buildTools = "swift-frontend|swiftc|clang|xcodebuild|swift-build"

  /// The frames that a timer or a display link leaves in a sample.
  private static let timerFrames = ["__CFRunLoopDoTimer", "__CFRunLoopDoTimers"]
  private static let displayLinkFrames = ["CADisplayLink", "CVDisplayLink", "displayLink", "DisplayLink"]

  /// Runs `action` and reports on the demo app while the action takes longer than
  /// the first report time.
  ///
  /// The reports come from a thread of their own, since the main thread is
  /// blocked by the action.
  ///
  /// - Parameters:
  ///   - label: What the action does, for the lines of the report.
  ///   - action: The action, such as a click.
  /// - Returns: The result of the action.
  @MainActor
  static func watch<Result>(_ label: String, during action: () -> Result) -> Result {
    // XCUIApplication does not give its process ID. Without a running app
    // there is nothing to sample, and the action runs unwatched.
    guard let processID = NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier).first?
      .processIdentifier
    else { return action() }
    let done = DispatchSemaphore(value: 0)
    let started = Date()
    let thread = Thread {
      for time in reportTimes {
        let remaining = time - Date().timeIntervalSince(started)
        // A signal from the end of the action ends the watch.
        if done.wait(timeout: .now() + max(remaining, 0)) == .success { return }
        report(processID: processID, label: label, seconds: Int(time))
      }
    }
    thread.start()
    defer { done.signal() }
    return action()
  }

  /// Writes one report to the log.
  private static func report(processID: Int32, label: String, seconds: Int) {
    var lines = ["\(label) still waits after \(seconds) s, pid \(processID)"]
    lines.append("app, from the app itself:")
    lines += watchdogTail()
    lines.append("cpu %/time: " + oneLine(run("/bin/ps", ["-o", "pcpu=,time=", "-p", "\(processID)"])))
    lines.append("load average: " + oneLine(run("/usr/sbin/sysctl", ["-n", "vm.loadavg"])))
    lines.append("build processes: \(buildProcessCount())")
    let sample = run("/usr/bin/sample", ["\(processID)", "\(sampleSeconds)", "-file", "/dev/stdout"])
    lines.append(
      "run loop timer frames: \(count(timerFrames, in: sample)), display link frames: \(count(displayLinkFrames, in: sample))")
    lines.append("main thread, top \(frameLimit) frames of the call graph:")
    lines += mainThreadFrames(in: sample)
    lines.append("top of stack:")
    lines += topOfStack(in: sample)
    print(lines.map { "\(prefix) \($0)" }.joined(separator: "\n"))
    fflush(stdout)
  }

  /// The last lines that the app wrote about itself, or why there are none.
  private static func watchdogTail() -> [String] {
    guard let text = try? String(contentsOf: watchdogFile, encoding: .utf8) else {
      return ["no file of the app at \(watchdogFile.path): the app did not start the watchdog or cannot write there"]
    }
    return text.split(separator: "\n").suffix(watchdogLines).map(String.init)
  }

  /// The count of processes of the build tools other than this report.
  private static func buildProcessCount() -> Int {
    run("/usr/bin/pgrep", ["-f", buildTools]).split(separator: "\n").count
  }

  /// The count of the lines of a sample that show any of the frames.
  private static func count(_ frames: [String], in sample: String) -> Int {
    sample.split(separator: "\n").filter { line in frames.contains { line.contains($0) } }.count
  }

  /// The first lines of the call graph of the main thread of a sample.
  private static func mainThreadFrames(in sample: String) -> [String] {
    let lines = sample.split(separator: "\n", omittingEmptySubsequences: false)
    guard let start = lines.firstIndex(where: { $0.contains(": Main Thread") || $0.contains("com.apple.main-thread") }) else {
      return ["no main thread in the sample"]
    }
    return lines[start...].prefix(frameLimit).map(String.init)
  }

  /// The first lines of the list of the top-of-stack frames of a sample.
  private static func topOfStack(in sample: String) -> [String] {
    let lines = sample.split(separator: "\n", omittingEmptySubsequences: false)
    guard let start = lines.firstIndex(where: { $0.contains("Sort by top of stack") }) else {
      return ["no top of stack in the sample"]
    }
    return lines[(start + 1)...].filter { !$0.isEmpty }.prefix(topOfStackLimit).map(String.init)
  }

  /// A text on one line.
  private static func oneLine(_ text: String) -> String {
    text.split(whereSeparator: \.isNewline).joined(separator: " ").trimmingCharacters(in: .whitespaces)
  }

  /// The standard output of a tool; the reason in its place when it cannot run or fails.
  private static func run(_ path: String, _ arguments: [String]) -> String {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: path)
    process.arguments = arguments
    let output = Pipe()
    process.standardOutput = output
    process.standardError = FileHandle.nullDevice
    do { try process.run() } catch {
      return "cannot run \(path): \(error.localizedDescription)"
    }
    let data = output.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    let text = String(decoding: data, as: UTF8.self)
    return process.terminationStatus == 0 || !text.isEmpty ? text : "\(path) exited with \(process.terminationStatus)"
  }
}
