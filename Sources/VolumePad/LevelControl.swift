import Dispatch
import os

/// A system level that a slide can change, from 0 to 1.
protocol LevelControl: AnyObject {
    /// Latches what's being controlled and returns its level, or nil if it can't be changed.
    func beginSlide() -> Float?
    func set(_ level: Float)
}

/// Setting a level can be a slow round trip to a system daemon, such as coreaudiod with a Bluetooth
/// device. So sets happen on the controller's own queue and collapse to the latest value rather than
/// building a backlog, and the engine never has to wait for them.
final class LatestLevel {
    private let pending = OSAllocatedUnfairLock<Float?>(initialState: nil)

    func submit(_ level: Float, on queue: DispatchQueue, apply: @escaping (Float) -> Void) {
        let needsDrain = pending.withLock { pending -> Bool in
            defer { pending = level }
            return pending == nil
        }
        guard needsDrain else { return }
        queue.async { [self] in
            let latest = pending.withLock { pending -> Float? in
                defer { pending = nil }
                return pending
            }
            if let latest { apply(latest) }
        }
    }
}
