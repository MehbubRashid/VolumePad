import AppKit
import VolumePadCore

struct EngineSettings {
    var isEnabled: Bool
    var zoneWidth: Float
    var hapticsEnabled: Bool
    var hapticStrength: HapticStrength
    var showsHUD: Bool
}

/// Connects the pieces: trackpad frames go in, cursor, volume, haptics and HUD changes come out.
final class SlideEngine {
    /// Volume change per pad-height of finger travel, so 0–100% takes 80% of the pad's height.
    private static let slideGain: Float = 1.25
    /// A palm grazing the pad while typing shouldn't count as a slide.
    private static let typingGrace: CFTimeInterval = 0.4
    /// With a finger down, frames arrive about every 10 ms. A gap this long means they've stopped.
    private static let frameTimeout: UInt64 = 750_000_000
    private static let previewInterval = 1.0 / 60

    private let queue = DispatchQueue(label: "VolumePad.engine", qos: .userInteractive)
    private let volume = VolumeController()
    private let haptics: Haptics
    private let hud: VolumeHUD
    private let cursor: CursorGuard

    // Confined to `queue`.
    private var recognizer = EdgeSlideRecognizer()
    private var settings: EngineSettings
    private var level: Float?
    private var detents: VolumeDetents?
    private var lastFrame: UInt64 = 0
    private var watchdog: DispatchSourceTimer?
    private var previewHandler: (([TouchSample]) -> Void)?
    private var lastPreview = 0.0

    init(settings: EngineSettings, haptics: Haptics, hud: VolumeHUD) {
        self.settings = settings
        self.haptics = haptics
        self.hud = hud
        cursor = CursorGuard(queue: queue)
        recognizer.zoneWidth = settings.zoneWidth
    }

    func installEventTap() -> Bool {
        cursor.installEventTap()
    }

    func update(_ settings: EngineSettings) {
        queue.async { [self] in
            self.settings = settings
            recognizer.zoneWidth = settings.zoneWidth
        }
    }

    func setPadAspect(_ aspect: Float) {
        queue.async { [self] in recognizer.padAspect = aspect }
    }

    /// - Parameter handler: Receives the current contacts on the main thread, or nil to stop.
    func setPreviewHandler(_ handler: (([TouchSample]) -> Void)?) {
        queue.async { [self] in previewHandler = handler }
    }

    /// Takes one trackpad frame. Safe to call from any thread, and returns immediately.
    func receive(_ touches: [TouchSample], at time: Double) {
        queue.async { [self] in process(touches, at: time) }
    }

    /// Gives the cursor back and ends any slide, for sleep and quitting.
    func cancel() {
        queue.sync { resetRecognizer() }
    }

    private func process(_ touches: [TouchSample], at time: Double) {
        lastFrame = DispatchTime.now().uptimeNanoseconds

        let event = recognizer.process(
            touches,
            at: time,
            canStart: {
                settings.isEnabled && !Self.isMouseButtonDown
                    && CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown) > Self.typingGrace
            },
            buttonDown: { Self.isMouseButtonDown })
        if let event { handle(event) }

        if let previewHandler, touches.isEmpty || time - lastPreview >= Self.previewInterval {
            lastPreview = time
            DispatchQueue.main.async { previewHandler(touches) }
        }
    }

    private func handle(_ event: SlideEvent) {
        switch event {
        case .holdCursor:
            cursor.hold()
            startWatchdog()

        case .releaseCursor:
            cursor.release()
            stopWatchdog()

        case .began:
            cursor.beginSlide()
            startWatchdog()
            level = volume.beginSlide()
            detents = level.map { VolumeDetents(startingAt: $0) }
            if settings.showsHUD {
                DispatchQueue.main.async { [hud, level] in hud.show(level: level) }
            }

        case let .moved(dy):
            guard let current = level else { return }
            let attempted = current + dy * Self.slideGain
            if settings.hapticsEnabled, let feedback = detents?.update(attempted: attempted) {
                haptics.play(feedback, strength: settings.hapticStrength)
            }
            let next = min(max(attempted, 0), 1)
            guard next != current else { return }
            level = next
            volume.set(next)
            if settings.showsHUD {
                DispatchQueue.main.async { [hud] in hud.update(level: next) }
            }

        case .ended:
            cursor.endSlide()
            stopWatchdog()
            level = nil
            detents = nil
            DispatchQueue.main.async { [hud] in hud.hide() }
        }
    }

    private func resetRecognizer() {
        if let event = recognizer.reset() { handle(event) }
    }

    private static var isMouseButtonDown: Bool {
        NSEvent.pressedMouseButtons != 0
    }

    // MARK: - Watchdog

    // A hidden, frozen cursor with no way to get it back is the worst thing this app could do. Clicks
    // need the cursor, so if frames stop arriving mid-slide for any reason, let go of it.

    private func startWatchdog() {
        guard watchdog == nil else { return }
        lastFrame = DispatchTime.now().uptimeNanoseconds
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now() + 0.25, repeating: 0.25)
        timer.setEventHandler { [unowned self] in
            if DispatchTime.now().uptimeNanoseconds &- lastFrame > Self.frameTimeout {
                resetRecognizer()
            }
        }
        timer.resume()
        watchdog = timer
    }

    private func stopWatchdog() {
        watchdog?.cancel()
        watchdog = nil
    }
}
