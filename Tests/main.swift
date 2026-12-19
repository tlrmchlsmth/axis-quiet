import Foundation

var mode = QuietMode()
let start = Date(timeIntervalSinceReferenceDate: 100)
func canClose(_ seconds: Double, trusted: Bool = true, connected: Bool = true) -> Bool {
    mode.allowsClosing(at: start.addingTimeInterval(seconds), trusted: trusted, connected: connected)
}

precondition(canClose(0))
precondition(!canClose(0, trusted: false))
precondition(!canClose(0, connected: false))
mode.pause(at: start)
precondition(!canClose(0.12)) // A retry queued before the menu action.
precondition(!canClose(299.99))
precondition(canClose(300))
precondition(!canClose(300, connected: false))
precondition(!canClose(300, trusted: false))
mode.pause(at: start.addingTimeInterval(240))
precondition(!canClose(300))
mode.resume()
precondition(canClose(301))
precondition(mode.resumeAt == nil)
print("Quiet mode checks passed")
