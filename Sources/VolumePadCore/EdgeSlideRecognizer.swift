/// One finger currently in contact with the trackpad.
public struct TouchSample: Equatable {
    /// Stable for the lifetime of the contact.
    public var id: Int32
    /// 0 is the left edge of the pad, 1 the right.
    public var x: Float
    /// 0 is the bottom edge of the pad, 1 the top.
    public var y: Float
    /// Length of the contact's long axis, in the sensor's units.
    public var size: Float

    public init(id: Int32, x: Float, y: Float, size: Float = 0) {
        self.id = id
        self.x = x
        self.y = y
        self.size = size
    }
}

/// A side of the pad that can start a slide.
public enum PadEdge: Equatable {
    case left
    case right
}

/// The parts of the pad's width that can start a slide.
public struct EdgeZones: Equatable {
    /// How far each zone reaches in from its edge, as a fraction of the pad's width. nil turns that edge off.
    public var left: Float?
    public var right: Float?

    public init(left: Float? = nil, right: Float? = nil) {
        self.left = left
        self.right = right
    }

    public func edge(containing x: Float) -> PadEdge? {
        if let right, x >= 1 - right { return .right }
        if let left, x <= left { return .left }
        return nil
    }
}

public enum SlideEvent: Equatable {
    /// A lone finger landed in an edge zone: keep the cursor still until we know what it's doing.
    case holdCursor
    /// It isn't a slide, or hasn't become one quickly enough: give the cursor back.
    case releaseCursor
    case began(PadEdge)
    /// The finger moved by `dy` pad-heights since the last event. Positive is up.
    case moved(dy: Float)
    case ended
}

/// Decides which touches are edge slides.
///
/// Only a finger that *lands* in a zone as the sole contact can start a slide, so ordinary cursor
/// moves and two-finger scrolls that wander over the edge are left alone. Clicks, taps and sideways
/// movement fall through to macOS. Once a slide has begun it follows that one finger wherever it
/// goes until it lifts, ignoring anything else that touches the pad.
public struct EdgeSlideRecognizer {
    /// Where a slide can start.
    public var zones = EdgeZones(left: 0.15, right: 0.15)
    /// Pad width over height, so sideways and vertical travel can be compared physically.
    public var padAspect: Float = 1.6

    /// Vertical travel that turns a landed finger into a slide, in pad-heights.
    static let engageDistance: Float = 0.025
    /// Sideways travel that can rule a slide out, in pad-heights.
    static let abandonDistance: Float = 0.03
    /// How far travel must favour one axis over the other. Real slides often start on a diagonal.
    static let axisBias: Float = 1.5
    /// Gives the second finger of a two-finger scroll time to land before a slide can begin.
    static let minimumEngageDelay: Double = 0.05
    /// How long a resting finger may keep the cursor frozen. It can still slide after this, but real
    /// slides can take nearly half a second to get moving and the cursor shouldn't wander before they do.
    static let holdLimit: Double = 0.6
    /// Anything bigger is a palm. Measured fingers, thumbs included, reach about 14 at most.
    static let maximumFingerSize: Float = 18

    private enum State {
        case idle
        case waitingForLift
        case armed(edge: PadEdge, id: Int32, x: Float, y: Float, landedAt: Double, holdingCursor: Bool)
        case sliding(id: Int32, y: Float)
    }

    private var state = State.idle

    public init() {}

    /// Feeds one frame of the fingers in contact.
    /// - Parameters:
    ///   - canStart: Asked only when a finger lands in a zone.
    ///   - buttonDown: Whether a mouse button is pressed. Asked while a finger's intent is undecided.
    public mutating func process(
        _ touches: [TouchSample],
        at time: Double,
        canStart: () -> Bool,
        buttonDown: () -> Bool
    ) -> SlideEvent? {
        switch state {
        case .idle:
            guard let touch = touches.first else { return nil }
            guard touches.count == 1, let edge = zones.edge(containing: touch.x), touch.size <= Self.maximumFingerSize, canStart() else {
                state = .waitingForLift
                return nil
            }
            state = .armed(edge: edge, id: touch.id, x: touch.x, y: touch.y, landedAt: time, holdingCursor: true)
            return .holdCursor

        case .waitingForLift:
            if touches.isEmpty { state = .idle }
            return nil

        case let .armed(edge, id, startX, startY, landedAt, holdingCursor):
            guard
                touches.count == 1, let touch = touches.first, touch.id == id,
                touch.size <= Self.maximumFingerSize, !buttonDown()
            else {
                state = touches.isEmpty ? .idle : .waitingForLift
                return holdingCursor ? .releaseCursor : nil
            }
            let vertical = abs(touch.y - startY)
            let sideways = abs(touch.x - startX) * padAspect

            if vertical >= Self.engageDistance, vertical * Self.axisBias > sideways, time - landedAt >= Self.minimumEngageDelay {
                state = .sliding(id: id, y: touch.y)
                return .began(edge)
            }
            if sideways >= Self.abandonDistance, sideways > vertical * Self.axisBias {
                state = .waitingForLift
                return holdingCursor ? .releaseCursor : nil
            }
            if holdingCursor, time - landedAt >= Self.holdLimit {
                state = .armed(edge: edge, id: id, x: startX, y: startY, landedAt: landedAt, holdingCursor: false)
                return .releaseCursor
            }
            return nil

        case let .sliding(id, lastY):
            guard let touch = touches.first(where: { $0.id == id }), touch.size <= Self.maximumFingerSize else {
                state = touches.isEmpty ? .idle : .waitingForLift
                return .ended
            }
            guard touch.y != lastY else { return nil }
            state = .sliding(id: id, y: touch.y)
            return .moved(dy: touch.y - lastY)
        }
    }

    /// Abandons whatever is in progress, for when frames have stopped or the machine is going to sleep.
    /// Returns the event needed to put the cursor back. A finger still on the pad counts as newly landed.
    public mutating func reset() -> SlideEvent? {
        defer { state = .idle }
        switch state {
        case .idle, .waitingForLift:
            return nil
        case let .armed(_, _, _, _, _, holdingCursor):
            return holdingCursor ? .releaseCursor : nil
        case .sliding:
            return .ended
        }
    }
}
