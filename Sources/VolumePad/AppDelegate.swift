import AppKit
import SwiftUI
import VolumePadCore

final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    /// How long the trackpad needs after waking before it can be opened again.
    private static let wakeRestartDelay = 1.0

    private let settings = AppSettings()
    private let status = AppStatus()
    private let monitor = TouchMonitor()
    private let haptics = Haptics()
    private let hud = LevelHUD()
    private lazy var engine = SlideEngine(settings: settings.engineSettings, haptics: haptics, hud: hud)
    private let lidMonitor = LidMonitor()
    private var lidMute: LidMute<SystemOutputs>?

    private var statusItem: NSStatusItem?
    private let popover = NSPopover()
    private var accessibilityPoll: Timer?
    private var terminationSignal: DispatchSourceSignal?

    /// Replaces real finger input, for exercising the engine without touching the pad.
    var simulatedInput: ((SlideEngine) -> Void)?

    func applicationDidFinishLaunching(_ notification: Notification) {
        settings.onChange = { [unowned self] in
            engine.update(settings.engineSettings)
            lidMute?.isEnabled = lidMuteEnabled
        }
        settings.onHapticsPicked = { [unowned self] in haptics.play(.tick, strength: settings.hapticStrength) }

        setUpStatusItem()
        setUpPopover()
        requestCursorControl()
        observeSleepAndWake()
        quitCleanlyOnSIGTERM()
        monitor.watchForChanges { [unowned self] in startTrackpad() }
        startTrackpad()
        watchLid()
        simulatedInput?(engine)
    }

    /// `kill` and `pkill` would otherwise end the process without giving the cursor back.
    private func quitCleanlyOnSIGTERM() {
        signal(SIGTERM, SIG_IGN)
        let source = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        source.setEventHandler { NSApp.terminate(nil) }
        source.resume()
        terminationSignal = source
    }

    func applicationWillTerminate(_ notification: Notification) {
        engine.cancel()
        monitor.stop()
        // Nothing would be left to unmute it when the lid opens.
        lidMute?.release()
    }

    // MARK: - Trackpad

    private func startTrackpad() {
        let engine = engine
        // A finger that was down on the previous device will never be seen to lift.
        engine.cancel()
        let usesRealFingers = simulatedInput == nil
        let trackpad = monitor.start { touches, time in
            if usesRealFingers { engine.receive(touches, at: time) }
        }
        status.trackpadFound = trackpad != nil
        guard let trackpad else { return }
        status.padAspect = trackpad.aspect
        engine.setPadAspect(trackpad.aspect)
        haptics.connect(deviceID: trackpad.deviceID)
    }

    private func observeSleepAndWake() {
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [unowned self] _ in
            engine.cancel()
        }
        center.addObserver(forName: NSWorkspace.sessionDidResignActiveNotification, object: nil, queue: .main) { [unowned self] _ in
            engine.cancel()
        }
        // The device stops delivering frames across a sleep and has to be opened again.
        center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [unowned self] _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + Self.wakeRestartDelay) { [self] in
                startTrackpad()
                lidMonitor.recheck()
            }
        }
    }

    // MARK: - Lid

    /// VolumePad's own switch turns lid muting off too.
    private var lidMuteEnabled: Bool {
        settings.isEnabled && settings.mutesWhileLidClosed
    }

    private func watchLid() {
        lidMute = LidMute(outputs: SystemOutputs(), isEnabled: lidMuteEnabled, isLidClosed: lidMonitor.isClosed)
        lidMonitor.start { [unowned self] isClosed in
            lidMute?.lidChanged(closed: isClosed)
        }
        SystemOutputs.observeCurrentOutput { [unowned self] in
            lidMute?.currentOutputChanged()
        }
    }

    // MARK: - Accessibility

    private func requestCursorControl() {
        if installEventTap(promptingIfNeeded: true) { return }
        // The grant happens over in System Settings, with nothing to tell us when it does.
        accessibilityPoll = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [unowned self] timer in
            if installEventTap(promptingIfNeeded: false) {
                timer.invalidate()
                accessibilityPoll = nil
            }
        }
    }

    private func installEventTap(promptingIfNeeded prompt: Bool) -> Bool {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: prompt] as CFDictionary
        let installed = AXIsProcessTrustedWithOptions(options) && engine.installEventTap()
        status.cursorControlAllowed = installed
        return installed
    }

    // MARK: - Menu bar

    private func setUpStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = Self.makeStatusIcon()
        item.button?.setAccessibilityLabel("VolumePad settings")
        item.button?.target = self
        item.button?.action = #selector(togglePopover(_:))
        statusItem = item
    }

    private func setUpPopover() {
        let controller = NSHostingController(rootView: SettingsView(settings: settings, status: status))
        controller.sizingOptions = .preferredContentSize
        popover.contentViewController = controller
        popover.behavior = .transient
        popover.delegate = self
    }

    @objc private func togglePopover(_ sender: NSStatusBarButton) {
        if popover.isShown {
            popover.performClose(sender)
            return
        }
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: sender.bounds, of: sender, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }

    func popoverWillShow(_ notification: Notification) {
        statusItem?.button?.highlight(true)
        engine.setPreviewHandler { [status] touches in
            status.touches = touches
        }
    }

    func popoverDidClose(_ notification: Notification) {
        statusItem?.button?.highlight(false)
        engine.setPreviewHandler(nil)
        status.touches = []
        // Hands keyboard focus back to the previous app. Without this it would stay with us, with no window to receive it.
        NSApp.hide(nil)
    }

    /// A trackpad with its two slide zones filled in.
    private static func makeStatusIcon() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            NSColor.black.set()
            let pad = NSBezierPath(roundedRect: NSRect(x: 1.75, y: 3.75, width: 14.5, height: 10.5), xRadius: 2.5, yRadius: 2.5)
            pad.lineWidth = 1.5
            pad.stroke()
            for x: CGFloat in [3.5, 12.5] {
                NSBezierPath(roundedRect: NSRect(x: x, y: 6, width: 2, height: 6), xRadius: 1, yRadius: 1).fill()
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}
