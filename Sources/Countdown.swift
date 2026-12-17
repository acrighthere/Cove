import Foundation

struct Countdown {
    private(set) var minutes = 25
    private(set) var seconds = 25 * 60
    private var deadline: ContinuousClock.Instant?
    private var paused: Duration?

    var running: Bool { deadline != nil }
    var finished: Bool { seconds == 0 }
    var idle: Bool { !running && paused == nil && !finished }
    var text: String { String(format: "%02d:%02d", seconds / 60, seconds % 60) }
    var progress: Double { Double(seconds) / Double(minutes * 60) }

    mutating func reset(to minutes: Int? = nil) {
        if let minutes { self.minutes = min(99, max(1, minutes)) }
        seconds = self.minutes * 60
        deadline = nil
        paused = nil
    }

    mutating func toggle(at now: ContinuousClock.Instant = .now) {
        if let deadline {
            let remaining = max(.zero, now.duration(to: deadline))
            paused = remaining
            self.deadline = nil
            seconds = Self.roundUp(remaining)
        } else {
            if finished { reset() }
            deadline = now + (paused ?? .seconds(seconds))
            paused = nil
        }
    }

    mutating func tick(at now: ContinuousClock.Instant = .now) {
        guard let deadline else { return }
        seconds = Self.roundUp(max(.zero, now.duration(to: deadline)))
        if finished { self.deadline = nil }
    }

    private static func roundUp(_ duration: Duration) -> Int {
        let parts = duration.components
        return Int(parts.seconds) + (parts.attoseconds > 0 ? 1 : 0)
    }
}
