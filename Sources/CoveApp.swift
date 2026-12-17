import SwiftUI

private final class IslandHost: NSHostingView<IslandView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

@main
@MainActor
final class CoveApp: NSObject, NSApplicationDelegate {
    private let island = Island()
    private let panel = NSPanel(
        contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
        backing: .buffered, defer: false)
    private var shrink: Task<Void, Never>?
    private var anchor = CGPoint.zero

    static func main() {
        let app = NSApplication.shared
        let delegate = CoveApp()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isMovable = false
        panel.animationBehavior = .none
        island.start()
        let content = IslandHost(rootView: IslandView(island: island, audio: island.audio))
        content.sizingOptions = []
        panel.contentView = content
        island.resize = { [weak self] in self?.resizePanel() }
        screenChanged()
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(wake), name: NSWorkspace.didWakeNotification, object: nil)
    }

    @objc private func wake() {
        island.tick()
        screenChanged()
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) { screenChanged() }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        island.present(.open)
        return true
    }

    private func screenChanged() {
        guard let screen = NSScreen.screens.first(where: { $0.safeAreaInsets.top > 0 }) ?? NSScreen.main else {
            panel.orderOut(nil)
            return
        }
        if let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea,
            screen.safeAreaInsets.top > 0
        {
            island.floating = false
            island.gap = ceil(right.minX - left.maxX)
            island.top = screen.safeAreaInsets.top
            anchor = CGPoint(x: (right.minX + left.maxX) / 2, y: screen.frame.maxY)
        } else {
            island.floating = true
            island.gap = 16
            island.top = 32
            anchor = CGPoint(x: screen.frame.midX, y: screen.visibleFrame.maxY - 5)
        }
        shrink?.cancel()
        place()
        panel.orderFrontRegardless()
    }

    private func resizePanel() {
        shrink?.cancel()
        if island.size.height >= panel.frame.height {
            place()
        } else {
            // Keep the larger window until SwiftUI has finished shrinking its contents.
            shrink = Task { [weak self] in
                try? await Task.sleep(for: .seconds(Island.transitionTime))
                if !Task.isCancelled { self?.place() }
            }
        }
    }

    private func place() {
        let size = island.size
        let origin = CGPoint(x: floor(anchor.x - size.width / 2), y: anchor.y - size.height)
        panel.setFrame(NSRect(origin: origin, size: size), display: true)
    }

    func applicationWillTerminate(_ notification: Notification) {
        island.stop()
    }
}
