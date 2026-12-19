import Foundation

struct QuietMode {
    private(set) var resumeAt: Date?

    mutating func pause(at now: Date) {
        resumeAt = now.addingTimeInterval(5 * 60)
    }

    mutating func resume() {
        resumeAt = nil
    }

    func allowsClosing(at now: Date, trusted: Bool, connected: Bool) -> Bool {
        trusted && connected && (resumeAt.map { now >= $0 } ?? true)
    }
}
