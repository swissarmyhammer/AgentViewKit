import CoreFoundation
import Darwin
import Foundation

/// The app side of the idle diagnostic of the demo UI tests.
///
/// XCUITest waits for the app to idle before each click. When that wait is long,
/// the test needs to know what the app does, and the test runner cannot always
/// run `sample` or `ps` on another process. So the app tells about itself: when
/// the launch environment names a file (`AVK_IDLE_WATCHDOG_FILE`), the app
/// appends one line to it every two seconds with
///
/// - the wakeups of the main run loop in that time. An app at rest has about
///   none. An animation or a timer that never ends has tens in each second,
/// - the CPU seconds of the process and the count of its threads, which prove
///   that the process was read,
/// - how long the main thread took to run a block that was queued from another
///   thread (a busy main thread shows as a long delay).
///
/// Without the variable the watchdog does nothing, so a person who runs the app
/// pays no cost.
public enum DemoIdleWatchdog {
  /// The name of the launch environment variable with the path of the file.
  public static let fileVariable = "AVK_IDLE_WATCHDOG_FILE"

  /// The seconds between two lines.
  private static let interval: TimeInterval = 2

  /// The count of wakeups of the main run loop since the last line.
  private nonisolated(unsafe) static var wakeups = 0

  /// Starts the watchdog when the environment asks for it. Call once, on the
  /// main thread, at the start of the app.
  @MainActor
  public static func startIfRequested() {
    guard let path = ProcessInfo.processInfo.environment[fileVariable], !path.isEmpty else { return }
    let activities: CFRunLoopActivity = [.afterWaiting]
    let observer = CFRunLoopObserverCreateWithHandler(nil, activities.rawValue, true, 0) { _, _ in
      wakeups &+= 1
    }
    CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .commonModes)
    let thread = Thread { run(path: path) }
    thread.name = "AVK idle watchdog"
    thread.qualityOfService = .utility
    thread.start()
  }

  /// Appends a line each interval, for the life of the process.
  private static func run(path: String) {
    var lastWakeups = 0
    while true {
      let queued = Date()
      let answered = DispatchSemaphore(value: 0)
      nonisolated(unsafe) var delay = -1.0
      DispatchQueue.main.async {
        delay = Date().timeIntervalSince(queued)
        answered.signal()
      }
      let reached = answered.wait(timeout: .now() + interval) == .success
      let now = wakeups
      let line = String(
        format: "%.1f pid %d cpu %.2f s threads %d wakeups %d in %.0f s main thread %@\n",
        Date().timeIntervalSince1970.truncatingRemainder(dividingBy: 100_000), getpid(), cpuSeconds(),
        threadCount(), now &- lastWakeups, interval,
        reached ? String(format: "answers in %.0f ms", delay * 1000) : "did not answer in \(Int(interval)) s")
      lastWakeups = now
      append(line, to: path)
      Thread.sleep(forTimeInterval: interval)
    }
  }

  /// The CPU seconds of the process, user and system.
  private static func cpuSeconds() -> Double {
    var usage = rusage()
    getrusage(RUSAGE_SELF, &usage)
    func seconds(_ time: timeval) -> Double { Double(time.tv_sec) + Double(time.tv_usec) / 1_000_000 }
    return seconds(usage.ru_utime) + seconds(usage.ru_stime)
  }

  /// The count of threads of the process.
  private static func threadCount() -> Int {
    var threads: thread_act_array_t?
    var count = mach_msg_type_number_t(0)
    guard task_threads(mach_task_self_, &threads, &count) == KERN_SUCCESS, let threads else { return -1 }
    vm_deallocate(
      mach_task_self_, vm_address_t(UInt(bitPattern: threads)),
      vm_size_t(Int(count) * MemoryLayout<thread_t>.stride))
    return Int(count)
  }

  /// Appends a text to a file, which it makes when it is not there.
  private static func append(_ text: String, to path: String) {
    if !FileManager.default.fileExists(atPath: path) {
      FileManager.default.createFile(atPath: path, contents: nil)
    }
    guard let handle = FileHandle(forWritingAtPath: path) else { return }
    defer { try? handle.close() }
    _ = try? handle.seekToEnd()
    try? handle.write(contentsOf: Data(text.utf8))
  }
}
