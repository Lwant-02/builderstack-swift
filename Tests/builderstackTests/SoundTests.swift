// The sounds (PBI-011): every free icon's file is there, and Apple's own decoder reads it as IMA4 (or μ-law, for a
// recording IMA4 can't follow; PBI-030), mono, 24 kHz, to the length and peak tools/ wrote down. Quiet by default: nothing here plays a sound, and no player is made.
import AVFoundation
import XCTest
@testable import builderstack

final class SoundTests: XCTestCase {
    func testEverySoundDecodesWithApplesDecoder() throws {
        let lib = IconLibrary.shared
        for icon in lib.set.icons {
            let url = try XCTUnwrap(lib.soundURL(icon), "\(icon.id)'s sound file is in the package")
            let file = try AVAudioFile(forReading: url)
            let format = file.fileFormat.streamDescription.pointee.mFormatID
            XCTAssertTrue(format == kAudioFormatAppleIMA4 || format == kAudioFormatULaw, "\(icon.id) is IMA4 or μ-law")
            XCTAssertEqual(file.fileFormat.channelCount, 1, icon.id)
            XCTAssertEqual(file.fileFormat.sampleRate, icon.sound.rate, icon.id)
            XCTAssertEqual(icon.sound.rate, 24000)
            XCTAssertEqual(Int(file.length), icon.sound.frames, "\(icon.id): its length, the last packet's padding left out")
            let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)))
            try file.read(into: buffer)
            XCTAssertEqual(Int(buffer.frameLength), icon.sound.frames, icon.id)
            let samples = try XCTUnwrap(buffer.floatChannelData)[0]
            var peak: Float = 0
            for i in 0..<Int(buffer.frameLength) { peak = max(peak, abs(samples[i])) }
            XCTAssertEqual(20 * log10(Double(peak)), icon.sound.peak, accuracy: 0.2, "\(icon.id): Apple's decoder reads the peak tools/ read")
        }
    }

    func testQuietByDefault() {
        // drawing and pressing plans never make a player: only a press with sound on does
        XCTAssertEqual(SoundPlayer.shared.made, 0)
        XCTAssertFalse(PressPlan(sound: false, reduceMotion: false, hover: false).sounds)
    }
}
