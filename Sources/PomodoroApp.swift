import AppKit
import SwiftUI

final class TimerPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let overlayFrameName = "PomodoroOverlay"
    private let model = PomodoroModel()
    private var panel: TimerPanel!
    private var statusItem: NSStatusItem!
    private var visibilityItem: NSMenuItem!
    private var clock: Timer?
    private var statusSeconds: Int?

    func applicationDidFinishLaunching(_ notification: Notification) {
        PomodoroTheme.registerFonts()
        let frame = CGRect(origin: .zero, size: PomodoroView.defaultSize)
        panel = TimerPanel(
            contentRect: frame, styleMask: [.borderless, .resizable, .nonactivatingPanel],
            backing: .buffered, defer: false
        )
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.hidesOnDeactivate = false
        panel.isOpaque = true
        panel.hasShadow = false
        panel.title = "Pomodoro"
        let contentView = NSView(frame: frame)
        let hostingView = NSHostingView(rootView: PomodoroView(model: model))
        hostingView.sizingOptions = []
        hostingView.frame = contentView.bounds
        hostingView.autoresizingMask = [.width, .height]
        contentView.addSubview(hostingView)
        panel.contentView = contentView
        panel.minSize = PomodoroView.minimumSize
        panel.maxSize = PomodoroView.maximumSize
        positionPanel()
        panel.setFrameUsingName(overlayFrameName)
        let restoredFrame = panel.frame
        let width = max(restoredFrame.width, panel.minSize.width)
        let height = max(restoredFrame.height, panel.minSize.height)
        if width != restoredFrame.width || height != restoredFrame.height {
            panel.setFrame(
                CGRect(x: restoredFrame.maxX - width, y: restoredFrame.maxY - height, width: width, height: height),
                display: false
            )
        }
        panel.setFrameAutosaveName(overlayFrameName)
        model.tick(playSound: false)
        installStatusMenu()
        showTimer()

        let clock = Timer(timeInterval: 0.25, target: self, selector: #selector(updateClock), userInfo: nil, repeats: true)
        clock.tolerance = 0.05
        RunLoop.main.add(clock, forMode: .common)
        self.clock = clock
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showTimer()
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        clock?.invalidate()
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        visibilityItem.title = panel.isVisible ? "Hide Timer" : "Show Timer"
    }

    private func installStatusMenu() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.toolTip = "Pomodoro"
        updateStatusCountdown()

        let menu = NSMenu()
        visibilityItem = NSMenuItem(title: "Hide Timer", action: #selector(toggleTimer), keyEquivalent: "")
        visibilityItem.target = self
        menu.addItem(visibilityItem)
        menu.addItem(.separator())
        let quit = NSMenuItem(title: "Quit Pomodoro", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.target = NSApp
        menu.addItem(quit)
        menu.delegate = self
        statusItem.menu = menu
    }

    private func positionPanel() {
        guard let screen = NSScreen.main?.visibleFrame else { return }
        panel.setFrameOrigin(CGPoint(x: screen.maxX - panel.frame.width - 16, y: screen.maxY - panel.frame.height - 14))
    }

    private func showTimer() {
        if !NSScreen.screens.contains(where: { $0.visibleFrame.intersects(panel.frame) }) {
            positionPanel()
        }
        panel.orderFrontRegardless()
    }

    @objc private func toggleTimer() {
        if panel.isVisible {
            panel.orderOut(nil)
        } else {
            showTimer()
        }
    }

    @objc private func updateClock() {
        model.tick()
        updateStatusCountdown()
    }

    private func updateStatusCountdown() {
        let seconds = model.remainingSeconds
        guard statusSeconds != seconds else { return }
        statusSeconds = seconds
        statusItem.button?.attributedTitle = NSAttributedString(
            string: model.countdownText,
            attributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)]
        )
    }
}

@main
struct PomodoroApp {
    @MainActor
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.setActivationPolicy(.accessory)
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}
