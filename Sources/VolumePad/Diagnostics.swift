import AppKit
import CPrivateAPIs
import ServiceManagement
import VolumePadCore

/// Command-line helpers for finding out why something isn't working on a given Mac.
enum Diagnostics {
    /// Prints what the app can reach on this machine.
    static func report() {
        print("macOS \(ProcessInfo.processInfo.operatingSystemVersionString)")
        print("MultitouchSupport loaded: \(VPMultitouchLoad())")

        let monitor = TouchMonitor()
        guard let trackpad = monitor.start(onFrame: { _, _ in }) else {
            print("Trackpad: none found")
            return
        }
        print("Trackpad: id \(trackpad.deviceID), aspect \(trackpad.aspect)")
        monitor.stop()
        print("Trackpad restart: \(monitor.start(onFrame: { _, _ in }) != nil ? "ok" : "failed")")
        monitor.stop()

        if let actuator = VPActuatorCreate(trackpad.deviceID) {
            print("Actuator open: \(hex(VPActuatorOpen(actuator)))")
            _ = VPActuatorClose(actuator)
        } else {
            print("Actuator: couldn't create")
        }

        print("Accessibility granted: \(AXIsProcessTrusted())")
        print("Background cursor hiding: \(VPAllowCursorHidingInBackground())")
        let volume = VolumeController().beginSlide()
        print("Output volume: \(volume.map { String($0) } ?? "no software volume on this device")")
        let brightness = BrightnessController().beginSlide()
        print("Built-in display brightness: \(brightness.map { String($0) } ?? "unavailable")")
        let lid = LidMonitor()
        print("Lid: \(lid.isClosed ? "closed" : "open"), \(lid.start(onChange: { _ in }) ? "can be watched" : "can't be watched")")
        let outputs = SystemOutputs()
        let mute = outputs.currentOutput.flatMap(outputs.isMuted)
        print("Output mute: \(mute.map { $0 ? "on" : "off" } ?? "none on this device, so it can't be muted while the lid is closed")")
        print("Login item status: \(loginItemStatus)")
    }

    private static var loginItemStatus: String {
        switch SMAppService.mainApp.status {
        case .notRegistered: return "not registered"
        case .enabled: return "enabled"
        case .requiresApproval: return "requires approval in System Settings"
        case .notFound: return "not found"
        @unknown default: return "unknown"
        }
    }

    /// Prints every contact as it arrives, for a given number of seconds.
    static func logTouches(seconds: Double) {
        let monitor = TouchMonitor()
        let start = Date()
        guard monitor.start(onFrame: { touches, _ in
            let contacts = touches.map { String(format: "#%d x=%.3f y=%.3f size=%.1f", $0.id, $0.x, $0.y, $0.size) }.joined(separator: "  ")
            print(String(format: "%7.3f  ", Date().timeIntervalSince(start)) + (contacts.isEmpty ? "-" : contacts))
        }) != nil else {
            print("Trackpad: none found")
            return
        }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: seconds))
        monitor.stop()
    }

    private static func hex(_ value: Int32) -> String {
        "0x" + String(UInt32(bitPattern: value), radix: 16)
    }

    #if DEBUG
    /// Drives the real engine with a scripted finger: lands in the zone, slides down, rests, slides back, lifts.
    /// Only the touch input is fake. The cursor, volume, haptics and HUD all respond for real.
    static func simulateSlide(into engine: SlideEngine, restSeconds: Double, startingAfter delay: Double, x: Float) {
        Thread.detachNewThread {
            Thread.sleep(forTimeInterval: delay)
            let frameInterval = 0.01
            var time = 1000.0
            func send(y: Float?) {
                engine.receive(y.map { [TouchSample(id: 7, x: x, y: $0)] } ?? [], at: time)
                time += frameInterval
                Thread.sleep(forTimeInterval: frameInterval)
            }
            func mark(_ name: String) {
                print("SIM \(name)")
                fflush(stdout)
            }

            // Downward first, so a test run never makes anything louder or brighter than it already was.
            let high: Float = 0.42
            let low: Float = 0.3 // 0.12 of the pad's height, or a 15% change in level.
            mark("landing")
            for _ in 0..<10 { send(y: high) }
            mark("sliding-down")
            for step in 0...50 { send(y: high + (low - high) * Float(step) / 50) }
            mark("resting")
            for _ in 0..<Int(restSeconds / frameInterval) { send(y: low) }
            mark("sliding-up")
            // Engaging uses up the start of the way down, so stop short to end no higher than it began.
            for step in 0...50 { send(y: low + (high - low) * 0.75 * Float(step) / 50) }
            mark("lifted")
            send(y: nil)
            Thread.sleep(forTimeInterval: 1.5)
            mark("done")
            DispatchQueue.main.async { NSApp.terminate(nil) }
        }
    }
    #endif
}
