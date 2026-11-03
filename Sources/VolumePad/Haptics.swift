import AppKit
import CPrivateAPIs
import VolumePadCore
import os

private let logger = Logger(subsystem: "com.rabu.VolumePad", category: "haptics")

enum HapticStrength: String, CaseIterable, Identifiable {
    case light
    case medium
    case strong

    var id: Self { self }

    var title: String {
        switch self {
        case .light: return "Light"
        case .medium: return "Medium"
        case .strong: return "Strong"
        }
    }

    fileprivate var tickScale: Float {
        switch self {
        case .light: return 0.8
        case .medium: return 1.2
        case .strong: return 1.75
        }
    }
}

/// Plays pulses directly on the trackpad's actuator.
///
/// `NSHapticFeedbackManager` is only the fallback here: it's a request the system may ignore, including
/// when "Force Click and haptic feedback" is off in System Settings, and it offers no strength control.
final class Haptics {
    // From the actuator's waveform table: waveform 1 in the Medium column is a bare 6 ms pulse with no
    // audible click tone, and the scale sets its amplitude. Waveform 6 with flags and scale of zero is
    // also toneless and is the strongest available, so it reads clearly as "that's the end of the range".
    private static let tickWaveform: Int32 = 1
    private static let mediumColumn: UInt32 = 1 << 1
    private static let limitWaveform: Int32 = 6

    // A fast swipe crosses detents quicker than separate pulses can be felt.
    private static let minimumTickInterval: UInt64 = 25_000_000

    private let queue = DispatchQueue(label: "VolumePad.haptics", qos: .userInteractive)

    // Confined to `queue`.
    private var deviceID: UInt64?
    private var actuator: CFTypeRef?
    private var lastPulse: UInt64 = 0

    /// Points haptics at the given trackpad, reopening the actuator if it was already open.
    func connect(deviceID: UInt64) {
        queue.async { [self] in
            closeActuator()
            self.deviceID = deviceID
        }
    }

    func play(_ feedback: VolumeDetents.Feedback, strength: HapticStrength) {
        queue.async { [self] in
            let now = DispatchTime.now().uptimeNanoseconds
            if feedback == .tick, now &- lastPulse < Self.minimumTickInterval { return }
            lastPulse = now

            let played: Bool
            switch feedback {
            case .tick:
                played = actuate(Self.tickWaveform, flags: Self.mediumColumn, scale: strength.tickScale)
            case .limit:
                played = actuate(Self.limitWaveform, flags: 0, scale: 0)
            }
            if !played {
                DispatchQueue.main.async {
                    NSHapticFeedbackManager.defaultPerformer.perform(feedback == .limit ? .levelChange : .alignment, performanceTime: .now)
                }
            }
        }
    }

    private func actuate(_ waveform: Int32, flags: UInt32, scale: Float) -> Bool {
        if let actuator, VPActuatorActuate(actuator, waveform, flags, scale, 0) == 0 {
            logger.debug("Pulse: waveform \(waveform), scale \(scale)")
            return true
        }
        // Never opened, or it went stale. Sleep is the usual cause, so retry once on a fresh one.
        closeActuator()
        guard let actuator = openActuator() else { return false }
        let result = VPActuatorActuate(actuator, waveform, flags, scale, 0)
        logger.debug("Pulse on reopened actuator: waveform \(waveform), scale \(scale), result \(UInt32(bitPattern: result), format: .hex)")
        return result == 0
    }

    private func openActuator() -> CFTypeRef? {
        guard let deviceID, let created = VPActuatorCreate(deviceID) else { return nil }
        let result = VPActuatorOpen(created)
        guard result == 0 else {
            logger.error("Couldn't open the actuator: \(UInt32(bitPattern: result), format: .hex)")
            return nil
        }
        actuator = created
        return created
    }

    private func closeActuator() {
        if let actuator {
            _ = VPActuatorClose(actuator)
        }
        actuator = nil
    }
}
