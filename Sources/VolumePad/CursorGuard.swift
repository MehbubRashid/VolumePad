import AppKit
import CPrivateAPIs
import os

private let logger = Logger(subsystem: "com.rabu.VolumePad", category: "cursor")

private let tapCallback: CGEventTapCallBack = { _, type, event, info in
    Unmanaged<CursorGuard>.fromOpaque(info!).takeUnretainedValue().filter(type, event)
}

/// Keeps the cursor hidden and in place during a slide, and stops the pad's events reaching apps.
///
/// Dissociating the cursor from the mouse is only documented to work for the frontmost app, so this
/// doesn't depend on it alone: the event tap puts the cursor back whenever it finds it has moved,
/// and the end of a slide always restores the position the slide started from.
///
/// Everything except `filter` runs on the engine's queue.
final class CursorGuard {
    private enum Mode {
        case off
        /// A finger might be about to slide. Motion is swallowed but clicks still work.
        case hold
        /// A slide is underway. Everything the pad produces is swallowed.
        case slide
        /// A quick flick can still register as a tap-to-click as the finger lifts. Swallow that click.
        case afterSlide
    }

    private struct TapState {
        var tap: CFMachPort?
        var mode = Mode.off
        var frozenAt: CGPoint?
    }

    private static let afterSlideDuration = 0.15

    private static func mask(_ types: [CGEventType]) -> CGEventMask {
        types.reduce(0) { $0 | (1 << $1.rawValue) }
    }

    private static let motionEvents = mask([.mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged])
    private static let clickEvents = mask([.leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp, .otherMouseDown, .otherMouseUp])
    private static let scrollAndGestureEvents: CGEventMask = {
        let gestures: [NSEvent.EventType] = [.gesture, .magnify, .swipe, .rotate, .beginGesture, .endGesture]
        return gestures.reduce(mask([.scrollWheel])) { $0 | (1 << $1.rawValue) }
    }()

    private let queue: DispatchQueue
    private let tapState = OSAllocatedUnfairLock(initialState: TapState())
    private var isHidden = false
    private var endAfterSlide: DispatchWorkItem?

    init(queue: DispatchQueue) {
        self.queue = queue
        if !VPAllowCursorHidingInBackground() {
            logger.error("Couldn't enable background cursor hiding; the cursor may stay visible during slides")
        }
    }

    /// Needs Accessibility permission. Without the tap, slides still work but apps also see the pad's
    /// motion, and the cursor is only held still if dissociation happens to work.
    func installEventTap() -> Bool {
        let events = Self.motionEvents | Self.clickEvents | Self.scrollAndGestureEvents
        guard
            let tap = CGEvent.tapCreate(
                tap: .cghidEventTap,
                place: .headInsertEventTap,
                options: .defaultTap,
                eventsOfInterest: events,
                callback: tapCallback,
                userInfo: Unmanaged.passUnretained(self).toOpaque()),
            let source = CFMachPortCreateRunLoopSource(nil, tap, 0)
        else { return false }

        // The tap sits idle until a finger lands in the zone, so normal mouse use never passes through this process.
        CGEvent.tapEnable(tap: tap, enable: false)

        // On its own thread so that a busy main thread can never hold up the system's mouse events.
        let thread = Thread {
            CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
            CFRunLoopRun()
        }
        thread.name = "VolumePad.eventTap"
        thread.qualityOfService = .userInteractive
        thread.start()

        tapState.withLock { $0.tap = tap }
        return true
    }

    func hold() {
        endAfterSlide?.cancel()
        set(.hold, frozenAt: CGEvent(source: nil)?.location)
        CGAssociateMouseAndMouseCursorPosition(0)
    }

    func release() {
        CGAssociateMouseAndMouseCursorPosition(1)
        set(.off, frozenAt: nil)
    }

    func beginSlide() {
        endAfterSlide?.cancel()
        // After a long rest the hold has already expired, so there's no frozen position yet.
        let frozenAt = tapState.withLock { $0.frozenAt } ?? CGEvent(source: nil)?.location
        set(.slide, frozenAt: frozenAt)
        CGAssociateMouseAndMouseCursorPosition(0)
        if !isHidden {
            CGDisplayHideCursor(CGMainDisplayID())
            isHidden = true
        }
    }

    func endSlide() {
        if let frozenAt = tapState.withLock({ $0.frozenAt }) {
            CGWarpMouseCursorPosition(frozenAt)
        }
        // Besides reconnecting the mouse, this cancels the short input dead time that follows a warp.
        CGAssociateMouseAndMouseCursorPosition(1)
        if isHidden {
            CGDisplayShowCursor(CGMainDisplayID())
            isHidden = false
        }
        set(.afterSlide, frozenAt: nil)

        let finish = DispatchWorkItem { [weak self] in self?.set(.off, frozenAt: nil) }
        endAfterSlide = finish
        queue.asyncAfter(deadline: .now() + Self.afterSlideDuration, execute: finish)
    }

    private func set(_ mode: Mode, frozenAt: CGPoint?) {
        let tap = tapState.withLock { state -> CFMachPort? in
            state.mode = mode
            state.frozenAt = frozenAt
            return state.tap
        }
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: mode != .off)
        }
    }

    /// Runs on the tap's thread for every event while the tap is enabled.
    fileprivate func filter(_ type: CGEventType, _ event: CGEvent) -> Unmanaged<CGEvent>? {
        let (tap, mode, frozenAt) = tapState.withLock { ($0.tap, $0.mode, $0.frozenAt) }

        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap, mode != .off {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            return Unmanaged.passUnretained(event)
        }

        let bit: CGEventMask = 1 << type.rawValue
        let isMotion = Self.motionEvents & bit != 0
        let swallow: Bool
        switch mode {
        case .off:
            swallow = false
        case .hold:
            swallow = isMotion
        case .slide:
            swallow = true
        case .afterSlide:
            swallow = Self.clickEvents & bit != 0
        }

        // Warps land on whole points while the frozen position can be fractional, so only a real move counts.
        if swallow, isMotion, let frozenAt,
            abs(event.location.x - frozenAt.x) >= 1 || abs(event.location.y - frozenAt.y) >= 1 {
            CGWarpMouseCursorPosition(frozenAt)
        }
        return swallow ? nil : Unmanaged.passUnretained(event)
    }
}
