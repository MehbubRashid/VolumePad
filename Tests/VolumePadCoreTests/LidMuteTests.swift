import VolumePadCore
import XCTest

final class LidMuteTests: XCTestCase {
    /// Outputs by name. One that's missing from `muted` has no mute.
    private final class FakeOutputs: OutputMuting {
        var currentOutput: String?
        var muted: [String: Bool]
        private(set) var changes: [String] = []

        init(current: String?, muted: [String: Bool]) {
            currentOutput = current
            self.muted = muted
        }

        func isMuted(_ output: String) -> Bool? {
            muted[output]
        }

        func setMuted(_ muted: Bool, _ output: String) -> Bool {
            guard self.muted[output] != nil else { return false }
            self.muted[output] = muted
            changes.append("\(muted ? "mute" : "unmute") \(output)")
            return true
        }
    }

    func testMutesWhenTheLidClosesAndUnmutesWhenItOpens() {
        let outputs = FakeOutputs(current: "speakers", muted: ["speakers": false])
        var mute = LidMute(outputs: outputs, isEnabled: true, isLidClosed: false)
        mute.lidChanged(closed: true)
        XCTAssertEqual(outputs.muted["speakers"], true)
        mute.lidChanged(closed: false)
        XCTAssertEqual(outputs.muted["speakers"], false)
        XCTAssertEqual(outputs.changes, ["mute speakers", "unmute speakers"])
    }

    func testOutputAlreadyMutedStaysMuted() {
        let outputs = FakeOutputs(current: "speakers", muted: ["speakers": true])
        var mute = LidMute(outputs: outputs, isEnabled: true, isLidClosed: false)
        mute.lidChanged(closed: true)
        mute.lidChanged(closed: false)
        XCTAssertEqual(outputs.muted["speakers"], true)
        XCTAssertEqual(outputs.changes, [])
    }

    func testOutputUnmutedWhileClosedIsLeftAlone() {
        let outputs = FakeOutputs(current: "speakers", muted: ["speakers": false])
        var mute = LidMute(outputs: outputs, isEnabled: true, isLidClosed: false)
        mute.lidChanged(closed: true)
        outputs.muted["speakers"] = false
        mute.lidChanged(closed: false)
        XCTAssertEqual(outputs.changes, ["mute speakers"])
    }

    func testMutesEachOutputTheSoundMovesToWhileClosed() {
        let outputs = FakeOutputs(current: "headphones", muted: ["headphones": false, "speakers": false])
        var mute = LidMute(outputs: outputs, isEnabled: true, isLidClosed: false)
        mute.lidChanged(closed: true)
        outputs.currentOutput = "speakers"
        mute.currentOutputChanged()
        XCTAssertEqual(outputs.muted, ["headphones": true, "speakers": true])
        mute.lidChanged(closed: false)
        XCTAssertEqual(outputs.muted, ["headphones": false, "speakers": false])
    }

    func testSkipsAnOutputWithNoMute() {
        let outputs = FakeOutputs(current: "monitor", muted: ["speakers": false])
        var mute = LidMute(outputs: outputs, isEnabled: true, isLidClosed: false)
        mute.lidChanged(closed: true)
        XCTAssertEqual(outputs.changes, [])
        outputs.currentOutput = "speakers"
        mute.currentOutputChanged()
        mute.lidChanged(closed: false)
        XCTAssertEqual(outputs.changes, ["mute speakers", "unmute speakers"])
    }

    func testDoesNothingWhileTurnedOff() {
        let outputs = FakeOutputs(current: "speakers", muted: ["speakers": false])
        var mute = LidMute(outputs: outputs, isEnabled: false, isLidClosed: false)
        mute.lidChanged(closed: true)
        mute.currentOutputChanged()
        mute.lidChanged(closed: false)
        XCTAssertEqual(outputs.changes, [])
    }

    func testTurningOffWhileClosedUnmutesStraightAway() {
        let outputs = FakeOutputs(current: "speakers", muted: ["speakers": false])
        var mute = LidMute(outputs: outputs, isEnabled: true, isLidClosed: false)
        mute.lidChanged(closed: true)
        mute.isEnabled = false
        XCTAssertEqual(outputs.muted["speakers"], false)
        mute.isEnabled = true
        mute.currentOutputChanged()
        mute.lidChanged(closed: false)
        XCTAssertEqual(outputs.changes, ["mute speakers", "unmute speakers"])
    }

    func testTurningOnWhileClosedWaitsForTheNextClose() {
        let outputs = FakeOutputs(current: "speakers", muted: ["speakers": false])
        var mute = LidMute(outputs: outputs, isEnabled: false, isLidClosed: false)
        mute.lidChanged(closed: true)
        mute.isEnabled = true
        mute.currentOutputChanged()
        XCTAssertEqual(outputs.changes, [])
        mute.lidChanged(closed: false)
        mute.lidChanged(closed: true)
        XCTAssertEqual(outputs.changes, ["mute speakers"])
    }

    func testRepeatedLidStatesAreIgnored() {
        let outputs = FakeOutputs(current: "speakers", muted: ["speakers": false])
        // Launched with the lid already closed: it wasn't closed while this was watching.
        var mute = LidMute(outputs: outputs, isEnabled: true, isLidClosed: true)
        mute.lidChanged(closed: true)
        XCTAssertEqual(outputs.changes, [])
        mute.lidChanged(closed: false)
        mute.lidChanged(closed: true)
        outputs.muted["speakers"] = false
        mute.lidChanged(closed: true)
        XCTAssertEqual(outputs.changes, ["mute speakers"])
    }

    func testReleaseUnmutesForQuitting() {
        let outputs = FakeOutputs(current: "speakers", muted: ["speakers": false])
        var mute = LidMute(outputs: outputs, isEnabled: true, isLidClosed: false)
        mute.lidChanged(closed: true)
        mute.release()
        XCTAssertEqual(outputs.muted["speakers"], false)
        mute.lidChanged(closed: false)
        XCTAssertEqual(outputs.changes, ["mute speakers", "unmute speakers"])
    }

    func testOutputChangesWithTheLidOpenAreIgnored() {
        let outputs = FakeOutputs(current: "speakers", muted: ["speakers": false])
        var mute = LidMute(outputs: outputs, isEnabled: true, isLidClosed: false)
        mute.currentOutputChanged()
        XCTAssertEqual(outputs.changes, [])
    }
}
