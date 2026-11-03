/// Turns a changing volume level into haptic feedback: a tick at each detent and a bump at the limits.
///
/// Once a detent has fired, the next one is a full step away in either direction, so a finger
/// jittering across a boundary can't buzz.
public struct VolumeDetents {
    public enum Feedback: Equatable {
        case tick
        case limit
    }

    private static let tolerance: Float = 0.0001

    private let step: Float
    private var lower: Float
    private var upper: Float
    private var limitArmed = true

    public init(startingAt level: Float, step: Float = 0.05) {
        self.step = step
        let nearest = (level / step).rounded() * step
        if abs(level - nearest) < Self.tolerance {
            lower = nearest - step
            upper = nearest + step
        } else {
            lower = (level / step).rounded(.down) * step
            upper = (level / step).rounded(.up) * step
        }
    }

    /// - Parameter attempted: The level the finger is asking for, before clamping to 0...1.
    public mutating func update(attempted: Float) -> Feedback? {
        if attempted >= 1 || attempted <= 0 {
            settle(at: attempted >= 1 ? 1 : 0)
            guard limitArmed else { return nil }
            limitArmed = false
            return .limit
        }
        if attempted >= upper - Self.tolerance {
            settle(at: ((attempted + Self.tolerance) / step).rounded(.down) * step)
            limitArmed = true
            return .tick
        }
        if attempted <= lower + Self.tolerance {
            settle(at: ((attempted - Self.tolerance) / step).rounded(.up) * step)
            limitArmed = true
            return .tick
        }
        return nil
    }

    private mutating func settle(at detent: Float) {
        lower = detent - step
        upper = detent + step
    }
}
