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
        static let regionPercent = "regionPercent"
        static let hapticsEnabled = "hapticsEnabled"
        static let hapticStrength = "hapticStrength"
        static let showsHUD = "showsHUD"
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

    /// How much of the trackpad's width, measured from its right edge, responds to slides.
    @Published var regionPercent: Double {
        didSet {
            defaults.set(regionPercent, forKey: Key.regionPercent)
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

    var engineSettings: EngineSettings {
        EngineSettings(
            isEnabled: isEnabled,
            zoneWidth: Float(regionPercent / 100),
            hapticsEnabled: hapticsEnabled,
            hapticStrength: hapticStrength,
            showsHUD: showsHUD)
    }

    init() {
        defaults.register(defaults: [
            Key.isEnabled: true,
            Key.regionPercent: 15.0,
            Key.hapticsEnabled: true,
            Key.hapticStrength: HapticStrength.medium.rawValue,
            Key.showsHUD: true,
        ])
        isEnabled = defaults.bool(forKey: Key.isEnabled)
        regionPercent = defaults.double(forKey: Key.regionPercent)
        hapticsEnabled = defaults.bool(forKey: Key.hapticsEnabled)
        hapticStrength = HapticStrength(rawValue: defaults.string(forKey: Key.hapticStrength) ?? "") ?? .medium
        showsHUD = defaults.bool(forKey: Key.showsHUD)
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
