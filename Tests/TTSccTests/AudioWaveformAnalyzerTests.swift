import AVFoundation
import XCTest
@testable import TTScc

final class AudioWaveformAnalyzerTests: XCTestCase {
    func testAnalyzerBuildsNormalizedPeakBucketsFromWaveFile() throws {
        let audioURL = try temporaryWaveFile(sampleValues: [0, 0.25, -0.5, 1.0, -1.0, 0.5, -0.25, 0])
        let analyzer = AudioWaveformAnalyzer()

        let peaks = try analyzer.peaks(for: audioURL, targetSampleCount: 4)

        XCTAssertEqual(peaks.count, 4)
        XCTAssertEqual(peaks[0], 0.25, accuracy: 0.01)
        XCTAssertEqual(peaks[1], 1.0, accuracy: 0.01)
        XCTAssertEqual(peaks[2], 1.0, accuracy: 0.01)
        XCTAssertEqual(peaks[3], 0.25, accuracy: 0.01)
    }

    func testAnalyzerReturnsEmptyPeaksForEmptyAudioFile() throws {
        let audioURL = try temporaryWaveFile(sampleValues: [])
        let analyzer = AudioWaveformAnalyzer()

        let peaks = try analyzer.peaks(for: audioURL, targetSampleCount: 8)

        XCTAssertTrue(peaks.isEmpty)
    }

    func testAnalyzerDefaultsToSixtyPeakBuckets() throws {
        let sampleValues = Array(repeating: Float(0.5), count: 120)
        let audioURL = try temporaryWaveFile(sampleValues: sampleValues)
        let analyzer = AudioWaveformAnalyzer()

        let peaks = try analyzer.peaks(for: audioURL)

        XCTAssertEqual(peaks.count, 60)
    }

    private func temporaryWaveFile(sampleValues: [Float]) throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        addTeardownBlock {
            try? FileManager.default.removeItem(at: directory)
        }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("sample.wav")
        let format = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: 44_100,
            channels: 1,
            interleaved: false
        )!
        let file = try AVAudioFile(forWriting: url, settings: format.settings)
        guard !sampleValues.isEmpty else { return url }
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(sampleValues.count))!
        buffer.frameLength = AVAudioFrameCount(sampleValues.count)
        let channel = buffer.floatChannelData![0]
        for (index, value) in sampleValues.enumerated() {
            channel[index] = value
        }
        try file.write(from: buffer)
        return url
    }
}
