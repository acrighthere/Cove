import AppKit
import Combine
import IOKit.ps

@MainActor
final class Island: ObservableObject {
    enum Mode: Equatable {
        case small, open
        case notice(String, String)
    }

    @Published private(set) var mode: Mode = .small
    @Published private(set) var countdown = Countdown()
    @Published private(set) var battery = Battery.current()
    @Published var top: CGFloat = 32
    @Published var gap: CGFloat = 185
    @Published var floating = false
    @Published var launchError = false
    let audio = Audio()
    private var hoverTask: Task<Void, Never>?
    private var noticeTask: Task<Void, Never>?
    private var ticker: Timer?
    private var powerSource: CFRunLoopSource?
    var resize: (() -> Void)?
    static let transitionTime = 0.22

    var size: CGSize {
        switch mode {
        case .open: CGSize(width: max(gap + 192, 400), height: top + 192)
        case .notice: CGSize(width: max(gap + 144, 340), height: top + 46)
        case .small: CGSize(width: gap + 138, height: top + 3)
        }
    }

    func start() {
        audio.start()
        powerSource = IOPSNotificationCreateRunLoopSource(
            { context in
                guard let context else { return }
                let island = Unmanaged<Island>.fromOpaque(context).takeUnretainedValue()
                MainActor.assumeIsolated { island.powerChanged() }
            }, Unmanaged.passUnretained(self).toOpaque())?.takeRetainedValue()
        if let powerSource {
            CFRunLoopAddSource(CFRunLoopGetMain(), powerSource, .commonModes)
        }
    }

    func stop() {
        if let powerSource { CFRunLoopSourceInvalidate(powerSource) }
        audio.stop()
        ticker?.invalidate()
        hoverTask?.cancel()
        noticeTask?.cancel()
    }

    private func powerChanged() {
        let old = battery
        battery = Battery.current()
        guard let battery, old?.pluggedIn != battery.pluggedIn else { return }
        notify(
            battery.pluggedIn ? "bolt.fill" : "battery.50percent",
            (battery.pluggedIn ? "Питание подключено" : "От аккумулятора") + " · \(battery.percent)%")
    }

    func present(_ next: Mode) {
        if next == .open || next == .small { hoverTask?.cancel() }
        guard mode != next else { return }
        mode = next
        resize?()
    }

    func hover(_ inside: Bool) {
        hoverTask?.cancel()
        if !inside && mode != .open { return }
        hoverTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(inside ? 160 : 350))
            guard !Task.isCancelled else { return }
            self?.present(inside ? .open : .small)
        }
    }

    func notify(_ symbol: String, _ text: String, duration: Duration = .seconds(2)) {
        guard mode != .open else { return }
        noticeTask?.cancel()
        present(.notice(symbol, text))
        noticeTask = Task { [weak self] in
            try? await Task.sleep(for: duration)
            guard !Task.isCancelled, let self, case .notice = mode else { return }
            present(.small)
        }
    }

    func reset(_ minutes: Int? = nil) {
        ticker?.invalidate()
        countdown.reset(to: minutes)
    }

    func toggle() {
        ticker?.invalidate()
        countdown.toggle()
        guard countdown.running else { return }
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        ticker = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    func tick() {
        guard countdown.running else { return }
        countdown.tick()
        if countdown.finished {
            ticker?.invalidate()
            NSSound(named: "Glass")?.play()
            notify("checkmark.circle.fill", "Время вышло", duration: .seconds(6))
        }
    }
}
