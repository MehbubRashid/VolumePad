import Combine
import Foundation
import ServiceManagement
import VolumePadCore
import os

private let logger = Logger(subsystem: "com.rabu.VolumePad", category: "settings")

final class AppSettings: ObservableObject {
    static let regionPercentRange = 5.0...40.0

    private enum Key {
        static let isEnabled = "isEnabled"
        static let volumeEnabled = "volumeEnabled"
        // Named from when there was only one edge, and kept so that existing installs hold on to their setting.
        static let volumeRegionPercent = "regionPercent"
        static let brightnessEnabled = "brightnessEnabled"
        static let brightnessRegionPercent = "brightnessRegionPercent"
        static let hapticsEnabled = "hapticsEnabled"
        static let hapticStrength = "hapticStrength"
        static let showsHUD = "showsHUD"
        static let mutesWhileLidClosed = "mutesWhileLidClosed"
    }

    private let defaults = UserDefaults.standard

    var onChange: (() -> Void)?
    /// Fires when the user picks a haptic setting, so they can feel what they just chose.
    var onHapticsPicked: (() -> Void)?

    @Published var isEnabled: Bool {
        didSet {
            defaults.set(isEnabled, forKey: Key.isEnabled)
            onChange?()
        }
    }

    @Published var volumeEnabled: Bool {
        didSet {
            defaults.set(volumeEnabled, forKey: Key.volumeEnabled)
            onChange?()
        }
    }

    /// How much of the trackpad's width, measured from its right edge, responds to volume slides.
    @Published var volumeRegionPercent: Double {
        didSet {
            defaults.set(volumeRegionPercent, forKey: Key.volumeRegionPercent)
            onChange?()
        }
    }

    @Published var brightnessEnabled: Bool {
        didSet {
            defaults.set(brightnessEnabled, forKey: Key.brightnessEnabled)
            onChange?()
        }
    }

    /// How much of the trackpad's width, measured from its left edge, responds to brightness slides.
    @Published var brightnessRegionPercent: Double {
        didSet {
            defaults.set(brightnessRegionPercent, forKey: Key.brightnessRegionPercent)
            onChange?()
        }
    }

    @Published var hapticsEnabled: Bool {
        didSet {
            defaults.set(hapticsEnabled, forKey: Key.hapticsEnabled)
            onChange?()
            if hapticsEnabled { onHapticsPicked?() }
        }
    }

    @Published var hapticStrength: HapticStrength {
        didSet {
            defaults.set(hapticStrength.rawValue, forKey: Key.hapticStrength)
            onChange?()
            onHapticsPicked?()
        }
    }

    @Published var showsHUD: Bool {
        didSet {
            defaults.set(showsHUD, forKey: Key.showsHUD)
            onChange?()
        }
    }

    /// Mutes the sound when the lid closes, and unmutes it when the lid opens.
    @Published var mutesWhileLidClosed: Bool {
        didSet {
            defaults.set(mutesWhileLidClosed, forKey: Key.mutesWhileLidClosed)
            onChange?()
        }
    }

    var launchesAtLogin: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set {
            do {
                if newValue {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
            } catch {
                logger.error("Couldn't change the login item: \(error.localizedDescription)")
            }
            objectWillChange.send()
        }
    }

    var zones: EdgeZones {
        EdgeZones(
            left: brightnessEnabled ? Float(brightnessRegionPercent / 100) : nil,
            right: volumeEnabled ? Float(volumeRegionPercent / 100) : nil)
    }

    var engineSettings: EngineSettings {
        EngineSettings(
            isEnabled: isEnabled,
            zones: zones,
            hapticsEnabled: hapticsEnabled,
            hapticStrength: hapticStrength,
            showsHUD: showsHUD)
    }

    init() {
        defaults.register(defaults: [
            Key.isEnabled: true,
            Key.volumeEnabled: true,
            Key.volumeRegionPercent: 15.0,
            Key.brightnessEnabled: true,
            Key.brightnessRegionPercent: 15.0,
            Key.hapticsEnabled: true,
            Key.hapticStrength: HapticStrength.medium.rawValue,
            Key.showsHUD: true,
            // Off, so that updating never starts muting anyone's Mac unasked.
            Key.mutesWhileLidClosed: false,
        ])
        isEnabled = defaults.bool(forKey: Key.isEnabled)
        volumeEnabled = defaults.bool(forKey: Key.volumeEnabled)
        volumeRegionPercent = defaults.double(forKey: Key.volumeRegionPercent)
        brightnessEnabled = defaults.bool(forKey: Key.brightnessEnabled)
        brightnessRegionPercent = defaults.double(forKey: Key.brightnessRegionPercent)
        hapticsEnabled = defaults.bool(forKey: Key.hapticsEnabled)
        hapticStrength = HapticStrength(rawValue: defaults.string(forKey: Key.hapticStrength) ?? "") ?? .medium
        showsHUD = defaults.bool(forKey: Key.showsHUD)
        mutesWhileLidClosed = defaults.bool(forKey: Key.mutesWhileLidClosed)
    }
}

/// What the settings UI needs to know about the running app.
final class AppStatus: ObservableObject {
    @Published var trackpadFound = true
    @Published var cursorControlAllowed = true
    @Published var padAspect: Float = 1.6
    /// Fingers currently on the pad, for the live diagram.
    @Published var touches: [TouchSample] = []
}
