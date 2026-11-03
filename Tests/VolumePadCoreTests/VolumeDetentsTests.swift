import VolumePadCore
import XCTest

final class VolumeDetentsTests: XCTestCase {
    func testTicksOnlyWhenADetentIsCrossed() {
        var detents = VolumeDetents(startingAt: 0.37)
        XCTAssertNil(detents.update(attempted: 0.39))
        XCTAssertEqual(detents.update(attempted: 0.401), .tick)
        XCTAssertNil(detents.update(attempted: 0.44))
        XCTAssertEqual(detents.update(attempted: 0.451), .tick)
    }

    func testTicksGoingDownToo() {
        var detents = VolumeDetents(startingAt: 0.37)
        XCTAssertEqual(detents.update(attempted: 0.349), .tick)
        XCTAssertNil(detents.update(attempted: 0.31))
        XCTAssertEqual(detents.update(attempted: 0.299), .tick)
    }

    func testJitterAcrossADetentDoesNotBuzz() {
        var detents = VolumeDetents(startingAt: 0.38)
        XCTAssertEqual(detents.update(attempted: 0.402), .tick)
        for level: Float in [0.398, 0.401, 0.399, 0.403, 0.397, 0.402] {
            XCTAssertNil(detents.update(attempted: level))
        }
    }

    func testReversingAfterATickWaitsAFullStep() {
        var detents = VolumeDetents(startingAt: 0.38)
        XCTAssertEqual(detents.update(attempted: 0.402), .tick)
        XCTAssertNil(detents.update(attempted: 0.36))
        XCTAssertEqual(detents.update(attempted: 0.349), .tick)
    }

    func testStartingExactlyOnADetentDoesNotTickForTinyMoves() {
        var detents = VolumeDetents(startingAt: 0.5)
        XCTAssertNil(detents.update(attempted: 0.51))
        XCTAssertNil(detents.update(attempted: 0.49))
        XCTAssertEqual(detents.update(attempted: 0.55), .tick)
    }

    func testAFastSwipeAcrossManyDetentsFiresOnce() {
        var detents = VolumeDetents(startingAt: 0.2)
        XCTAssertEqual(detents.update(attempted: 0.62), .tick)
        XCTAssertNil(detents.update(attempted: 0.64))
        XCTAssertEqual(detents.update(attempted: 0.65), .tick)
    }

    func testBumpsOnceAtTheTop() {
        var detents = VolumeDetents(startingAt: 0.97)
        XCTAssertEqual(detents.update(attempted: 1.0), .limit)
        XCTAssertNil(detents.update(attempted: 1.2))
        XCTAssertNil(detents.update(attempted: 0.99))
        XCTAssertNil(detents.update(attempted: 1.0), "too close to have left the limit")
    }

    func testBumpsAgainAfterMovingAwayFromTheLimit() {
        var detents = VolumeDetents(startingAt: 0.97)
        XCTAssertEqual(detents.update(attempted: 1.0), .limit)
        XCTAssertEqual(detents.update(attempted: 0.94), .tick)
        XCTAssertEqual(detents.update(attempted: 1.0), .limit)
    }

    func testBumpsAtTheBottom() {
        var detents = VolumeDetents(startingAt: 0.02)
        XCTAssertEqual(detents.update(attempted: 0), .limit)
        XCTAssertNil(detents.update(attempted: -0.1))
        XCTAssertEqual(detents.update(attempted: 0.06), .tick)
    }

    func testPushingAgainstALimitFromTheStartStillBumps() {
        var atTop = VolumeDetents(startingAt: 1)
        XCTAssertEqual(atTop.update(attempted: 1.02), .limit)

        var atBottom = VolumeDetents(startingAt: 0)
        XCTAssertEqual(atBottom.update(attempted: -0.02), .limit)
    }
}
