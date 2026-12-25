// The press (PBI-011): core's keyframes sampled as the web samples them, tracks on one part added in order, a press
// during a press starting again, and what a press does under the theme: quiet with sound off, still under
// Reduce motion, silent on hover.
import CoreGraphics
import XCTest
@testable import builderstack

final class MotionTests: XCTestCase {
    private func track(nodes: [Int] = [0], at: [Double] = [12, 12], delay: Double = 0, dur: Double = 360, _ f: Frames) -> Track {
        Track(nodes: nodes, at: at, delay: delay, dur: dur, f: f)
    }

    private func frames(x: [Double]? = nil, y: [Double]? = nil, r: [Double]? = nil, sx: [Double]? = nil, sy: [Double]? = nil, o: [Double]? = nil, t: [Double]? = nil) -> Frames {
        Frames(x: x, y: y, r: r, k: nil, sx: sx, sy: sy, o: o, t: t)
    }

    func testAChannelIsSampledBetweenItsKeyframes() {
        XCTAssertNil(Motion.sample(nil, 3))
        XCTAssertEqual(Motion.sample([0, 2, 4], 0.5)!, 1, accuracy: 1e-12)
        XCTAssertEqual(Motion.sample([0, 2, 4], 1.75)!, 3.5, accuracy: 1e-12)
        XCTAssertEqual(Motion.sample([0, 2, 4], 9)!, 4, accuracy: 1e-12, "past the end, the last frame")
    }

    func testAKeyframeIsTheWebsTransform() {
        // translate(1 + 12, 12) rotate(90) scale(2, 1) translate(-12, -12) takes (13, 12) to (2, 0), turned to (0, 2), to (13, 14)
        let tr = track(frames(x: [1, 1], r: [90, 90], sx: [2, 2]))
        let p = CGPoint(x: 13, y: 12).applying(Motion.transform(tr, 0))
        XCTAssertEqual(p.x, 13, accuracy: 1e-9)
        XCTAssertEqual(p.y, 14, accuracy: 1e-9)
    }

    func testTracksOnOnePartAddInOrder() {
        // the first moves right 2, the second turns 90 about the grid's centre: the web applies the second, then the first
        let a = track(frames(x: [2, 2]))
        let b = track(frames(r: [90, 90]))
        let pose = Motion.pose([a, b], frames: 2, elapsed: 10)
        let p = CGPoint(x: 13, y: 12).applying(pose[0]!.transform)
        XCTAssertEqual(p.x, 14, accuracy: 1e-9)
        XCTAssertEqual(p.y, 13, accuracy: 1e-9)
    }

    func testATrackDoesNothingBeforeItStartsOrAfterItEnds() {
        let tr = track(delay: 100, dur: 200, frames(y: [-3, -3]))
        XCTAssertNil(Motion.pose([tr], frames: 2, elapsed: 99)[0])
        XCTAssertNotNil(Motion.pose([tr], frames: 2, elapsed: 100)[0])
        XCTAssertNil(Motion.pose([tr], frames: 2, elapsed: 300)[0])
    }

    func testABlinkReplacesAndADrawTrims() {
        let blink = track(frames(o: [1, 0, 1]))
        let draw = track(frames(t: [0, 0.5, 1]))
        let pose = Motion.pose([blink, draw], frames: 3, elapsed: 180)
        XCTAssertEqual(pose[0]!.opacity!, 0, accuracy: 1e-9)
        XCTAssertEqual(pose[0]!.trim!, 0.5, accuracy: 1e-9)
    }

    func testBubblySquishesTheWholeIcon() {
        let lib = IconLibrary.shared, bell = lib.icon("bell")!
        XCTAssertEqual(lib.set.squish.nodes, [-1])
        XCTAssertEqual(Motion.tracks(bell, .linear, squish: lib.set.squish).count, bell.move.tracks.count)
        XCTAssertEqual(Motion.tracks(bell, .bubbly, squish: lib.set.squish).count, bell.move.tracks.count + 1)
        let mid = Motion.pose(Motion.tracks(bell, .bubbly, squish: lib.set.squish), frames: lib.set.frames, elapsed: 300)
        XCTAssertNotNil(mid[-1])
    }

    func testAPressPlaysForItsLengthAndAPressDuringAPressStartsAgain() {
        var clock = PressClock()
        let t0 = Date(timeIntervalSinceReferenceDate: 1000)
        XCTAssertNil(clock.elapsed(at: t0), "no press, nothing plays")
        clock.start(at: t0, length: 500)
        XCTAssertEqual(clock.elapsed(at: t0.addingTimeInterval(0.2))!, 200, accuracy: 0.01)
        XCTAssertNil(clock.elapsed(at: t0.addingTimeInterval(0.5)), "over at its length")
        // pressed again 300 ms in: it starts from the beginning
        let t1 = t0.addingTimeInterval(0.3)
        clock.start(at: t1, length: 500)
        XCTAssertEqual(clock.elapsed(at: t1.addingTimeInterval(0.1))!, 100, accuracy: 0.01)
        XCTAssertTrue(clock.isPlaying(at: t0.addingTimeInterval(0.7)), "still playing past the first press's end")
        clock.stop()
        XCTAssertFalse(clock.isPlaying(at: t1.addingTimeInterval(0.1)))
    }

    func testWhatAPressDoes() {
        XCTAssertEqual(PressPlan(sound: false, reduceMotion: false, hover: false), PressPlan(sound: false, reduceMotion: false, hover: false))
        let quiet = PressPlan(sound: false, reduceMotion: false, hover: false)
        XCTAssertFalse(quiet.sounds, "quiet by default")
        XCTAssertTrue(quiet.moves)
        let still = PressPlan(sound: true, reduceMotion: true, hover: false)
        XCTAssertFalse(still.moves, "under Reduce motion nothing moves")
        XCTAssertTrue(still.sounds, "and the sound still plays")
        let hover = PressPlan(sound: true, reduceMotion: false, hover: true)
        XCTAssertTrue(hover.moves)
        XCTAssertFalse(hover.sounds, "hover is silent")
    }

    func testTheSoundComesFromWhereTheIconIs() {
        XCTAssertEqual(panFor(midX: 0, width: 400), -0.6, accuracy: 1e-6)
        XCTAssertEqual(panFor(midX: 200, width: 400), 0, accuracy: 1e-6)
        XCTAssertEqual(panFor(midX: 400, width: 400), 0.6, accuracy: 1e-6)
        XCTAssertEqual(panFor(midX: 100, width: 0), 0)
    }

    func testATriggerPlaysOnAChange() {
        XCTAssertEqual(Trigger(1), Trigger(1))
        XCTAssertNotEqual(Trigger(1), Trigger(2))
        XCTAssertNotEqual(Trigger(1), Trigger("1"))
    }
}
