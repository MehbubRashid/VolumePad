import CPrivateAPIs
import CoreGraphics

/// Reads and sets the brightness of the built-in display.
///
/// Every call names that display's own ID, so no other display is ever affected, whichever one is
/// main or has the cursor on it.
final class BrightnessController: LevelControl {
    private let queue = DispatchQueue(label: "VolumePad.brightness", qos: .userInitiated)
    private let latest = LatestLevel()

    // Confined to `queue`.
    private var display: CGDirectDisplayID?

    /// Latches the built-in display and returns its brightness.
    /// Returns nil if it's unavailable, as it is with the lid closed.
    func beginSlide() -> Float? {
        queue.sync {
            display = Self.builtInDisplay()
            var level: Float = 0
            guard let display, VPDisplayGetBrightness(display, &level) else {
                self.display = nil
                return nil
            }
            return level
        }
    }

    func set(_ level: Float) {
        latest.submit(level, on: queue) { [self] in
            if let display { _ = VPDisplaySetBrightness(display, $0) }
        }
    }

    /// Looks through online displays rather than active ones, which leave out a mirrored built-in panel.
    private static func builtInDisplay() -> CGDirectDisplayID? {
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(0, nil, &count) == .success else { return nil }
        var displays = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetOnlineDisplayList(count, &displays, &count) == .success else { return nil }
        return displays.prefix(Int(count)).first { CGDisplayIsBuiltin($0) != 0 }
    }
}
