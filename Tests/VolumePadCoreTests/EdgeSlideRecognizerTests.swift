import VolumePadCore
import XCTest

final class EdgeSlideRecognizerTests: XCTestCase {
    private var recognizer = EdgeSlideRecognizer()
    private var time = 100.0
    private var canStart = true
    private var buttonDown = false

    private let inZone: Float = 0.95
    private let outOfZone: Float = 0.5

    override func setUp() {
        recognizer = EdgeSlideRecognizer()
        recognizer.zoneWidth = 0.1
        recognizer.padAspect = 1.6
        time = 100
        canStart = true
        buttonDown = false
    }

    @discardableResult
    private func frame(_ touches: TouchSample..., after delay: Double = 0.01) -> SlideEvent? {
        time += delay
        return recognizer.process(touches, at: time, canStart: { canStart }, buttonDown: { buttonDown })
    }

    private func finger(_ x: Float, _ y: Float, id: Int32 = 1, size: Float = 8) -> TouchSample {
        TouchSample(id: id, x: x, y: y, size: size)
    }

    func testSlideInZoneFollowsTheFingerUntilItLifts() {
        XCTAssertEqual(frame(finger(inZone, 0.30)), .holdCursor)
        XCTAssertNil(frame(finger(inZone, 0.31), after: 0.06))
        XCTAssertEqual(frame(finger(inZone, 0.34)), .began)
        XCTAssertEqual(frame(finger(inZone, 0.44)), .moved(dy: 0.44 - 0.34))
        XCTAssertNil(frame(finger(inZone, 0.44)), "a stationary finger produces no movement")
        XCTAssertEqual(frame(finger(inZone, 0.40)), .moved(dy: 0.40 - 0.44))
        XCTAssertEqual(frame(), .ended)
        XCTAssertEqual(frame(finger(inZone, 0.30)), .holdCursor, "ready for the next slide")
    }

    func testLandingOutsideTheZoneNeverSlides() {
        XCTAssertNil(frame(finger(outOfZone, 0.3)))
        XCTAssertNil(frame(finger(outOfZone, 0.6), after: 0.2))
        XCTAssertNil(frame())
    }

    func testMovingIntoTheZoneFromOutsideDoesNotSlide() {
        XCTAssertNil(frame(finger(outOfZone, 0.3)))
        XCTAssertNil(frame(finger(inZone, 0.3)))
        XCTAssertNil(frame(finger(inZone, 0.6), after: 0.2))
        XCTAssertNil(frame())
        XCTAssertEqual(frame(finger(inZone, 0.3)), .holdCursor)
    }

    func testZoneWidthSetsWhereASlideCanStart() {
        recognizer.zoneWidth = 0.3
        XCTAssertEqual(frame(finger(0.75, 0.3)), .holdCursor)
        XCTAssertEqual(frame(), .releaseCursor)
        XCTAssertNil(frame(finger(0.65, 0.3)))
    }

    func testTapInZoneReleasesTheCursor() {
        XCTAssertEqual(frame(finger(inZone, 0.3)), .holdCursor)
        XCTAssertNil(frame(finger(inZone, 0.302)))
        XCTAssertEqual(frame(), .releaseCursor)
    }

    func testSidewaysMovementIsHandedBackToTheCursor() {
        XCTAssertEqual(frame(finger(inZone, 0.3)), .holdCursor)
        XCTAssertEqual(frame(finger(inZone - 0.02, 0.3), after: 0.06), .releaseCursor)
        XCTAssertNil(frame(finger(inZone - 0.02, 0.6)), "it stays a cursor move until the finger lifts")
        XCTAssertNil(frame())
    }

    func testMostlySidewaysMovementIsHandedBack() {
        XCTAssertEqual(frame(finger(0.97, 0.3)), .holdCursor)
        // 0.03 of width is 0.048 pad-heights on a 1.6:1 pad, well beyond the vertical travel.
        XCTAssertEqual(frame(finger(0.94, 0.31), after: 0.06), .releaseCursor)
    }

    func testRealSlideThatStartedOnADiagonalStillEngages() {
        // Captured from a real finger, which leaves at about 45 degrees before turning vertical.
        // Requiring vertical travel to strictly dominate would have handed this one to the cursor.
        recognizer.padAspect = 1.613
        XCTAssertEqual(frame(finger(0.961, 0.530)), .holdCursor)
        XCTAssertNil(frame(finger(0.954, 0.521), after: 0.032))
        XCTAssertEqual(frame(finger(0.931, 0.483), after: 0.064), .began)
    }

    func testSmallMovementInBothAxesWaitsForMoreEvidence() {
        XCTAssertEqual(frame(finger(0.97, 0.3)), .holdCursor)
        XCTAssertNil(frame(finger(0.955, 0.32), after: 0.06))
        XCTAssertEqual(frame(finger(0.955, 0.33)), .began)
    }

    func testSecondFingerLandingBeforeTheSlideBeginsCancelsIt() {
        XCTAssertEqual(frame(finger(inZone, 0.3)), .holdCursor)
        XCTAssertEqual(frame(finger(inZone, 0.3), finger(0.5, 0.3, id: 2)), .releaseCursor)
        XCTAssertNil(frame(finger(inZone, 0.6), finger(0.5, 0.6, id: 2), after: 0.2))
        XCTAssertNil(frame(finger(inZone, 0.7)), "still blocked after only one of them lifts")
        XCTAssertNil(frame())
    }

    func testTwoFingersLandingTogetherNeverArm() {
        XCTAssertNil(frame(finger(inZone, 0.3), finger(0.5, 0.3, id: 2)))
        XCTAssertNil(frame())
    }

    func testFastMovementWaitsForTheSecondFingerWindow() {
        XCTAssertEqual(frame(finger(inZone, 0.3)), .holdCursor)
        XCTAssertNil(frame(finger(inZone, 0.4)), "moved far enough, but too soon after landing")
        XCTAssertEqual(frame(finger(inZone, 0.4), finger(0.5, 0.3, id: 2)), .releaseCursor, "it was a scroll")
    }

    func testSecondFingerDuringASlideIsIgnored() {
        frame(finger(inZone, 0.3))
        XCTAssertEqual(frame(finger(inZone, 0.35), after: 0.06), .began)
        XCTAssertEqual(frame(finger(inZone, 0.4), finger(0.2, 0.1, id: 2)), .moved(dy: 0.4 - 0.35))
        XCTAssertEqual(frame(finger(0.2, 0.1, id: 2)), .ended, "the tracked finger lifted")
        XCTAssertNil(frame(finger(0.2, 0.1, id: 2)))
        XCTAssertNil(frame())
        XCTAssertEqual(frame(finger(inZone, 0.3)), .holdCursor)
    }

    func testSlideKeepsGoingAfterDriftingOutOfTheZone() {
        frame(finger(inZone, 0.3))
        XCTAssertEqual(frame(finger(inZone, 0.35), after: 0.06), .began)
        XCTAssertEqual(frame(finger(0.4, 0.5)), .moved(dy: 0.5 - 0.35))
    }

    func testPressingTheButtonHandsTheFingerBackForADrag() {
        XCTAssertEqual(frame(finger(inZone, 0.3)), .holdCursor)
        buttonDown = true
        XCTAssertEqual(frame(finger(inZone, 0.301)), .releaseCursor)
        XCTAssertNil(frame(finger(inZone, 0.6), after: 0.2))
    }

    func testRestingFingerLetsTheCursorGoButCanStillSlide() {
        XCTAssertEqual(frame(finger(inZone, 0.3)), .holdCursor)
        XCTAssertNil(frame(finger(inZone, 0.3), after: 0.5))
        XCTAssertEqual(frame(finger(inZone, 0.3), after: 0.2), .releaseCursor)
        XCTAssertNil(frame(finger(inZone, 0.3), after: 2))
        XCTAssertEqual(frame(finger(inZone, 0.34)), .began)
    }

    func testSlowStartKeepsTheCursorHeldUntilItEngages() {
        // Real slides were measured taking up to 448 ms from landing to engaging.
        XCTAssertEqual(frame(finger(inZone, 0.3)), .holdCursor)
        XCTAssertNil(frame(finger(inZone, 0.31), after: 0.44))
        XCTAssertEqual(frame(finger(inZone, 0.33), after: 0.008), .began)
    }

    func testRestingFingerThatLiftsDoesNotReleaseTwice() {
        frame(finger(inZone, 0.3))
        XCTAssertEqual(frame(finger(inZone, 0.3), after: 0.7), .releaseCursor)
        XCTAssertNil(frame())
    }

    func testRefusedStartBlocksUntilLift() {
        canStart = false
        XCTAssertNil(frame(finger(inZone, 0.3)))
        canStart = true
        XCTAssertNil(frame(finger(inZone, 0.6), after: 0.2))
        XCTAssertNil(frame())
        XCTAssertEqual(frame(finger(inZone, 0.3)), .holdCursor)
    }

    func testPalmNeverArms() {
        XCTAssertNil(frame(finger(inZone, 0.1, size: 30)))
        XCTAssertNil(frame(finger(inZone, 0.3, size: 30), after: 0.2))
        XCTAssertNil(frame())
    }

    func testContactGrowingIntoAPalmIsDropped() {
        XCTAssertEqual(frame(finger(inZone, 0.1, size: 9)), .holdCursor)
        XCTAssertEqual(frame(finger(inZone, 0.11, size: 25)), .releaseCursor)
        XCTAssertNil(frame(finger(inZone, 0.3, size: 25), after: 0.2))
    }

    func testContactGrowingIntoAPalmEndsASlide() {
        frame(finger(inZone, 0.1, size: 9))
        XCTAssertEqual(frame(finger(inZone, 0.14, size: 12), after: 0.06), .began)
        XCTAssertEqual(frame(finger(inZone, 0.2, size: 25)), .ended)
        XCTAssertNil(frame(finger(inZone, 0.3, size: 25)))
    }

    func testResetEndsAnActiveSlideAndAStillPresentFingerCanRearm() {
        frame(finger(inZone, 0.3))
        frame(finger(inZone, 0.35), after: 0.06)
        XCTAssertEqual(recognizer.reset(), .ended)
        XCTAssertNil(recognizer.reset())
        XCTAssertEqual(frame(finger(inZone, 0.35)), .holdCursor)
    }

    func testResetReleasesAHeldCursor() {
        frame(finger(inZone, 0.3))
        XCTAssertEqual(recognizer.reset(), .releaseCursor)
    }
}
