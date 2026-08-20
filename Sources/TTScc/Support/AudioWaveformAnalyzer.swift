import AVFoundation
import Foundation

public struct AudioWaveformAnalyzer {
    public init() { }

    public func peaks(for audioURL: URL, targetSampleCount: Int = 60) throws -> [Double] {
        let targetSampleCount = max(1, targetSampleCount)
        let file = try AVAudioFile(forReading: audioURL)
        guard file.length > 0 else { return [] }

        let framesPerBucket = max(1, Int(ceil(Double(file.length) / Double(targetSampleCount))))
        var peaks = Array(repeating: Float(0), count: targetSampleCount)
        let chunkFrameCount: AVAudioFrameCount = 4_096
        var absoluteFrameIndex = 0

        while file.framePosition < file.length {
            let remainingFrames = AVAudioFrameCount(min(Int64(chunkFrameCount), file.length - file.framePosition))
            guard let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: remainingFrames) else {
                return []
            }
            try file.read(into: buffer, frameCount: remainingFrames)
            guard let channelData = buffer.floatChannelData else { continue }

            let frameLength = Int(buffer.frameLength)
            let channelCount = Int(buffer.format.channelCount)
            for frameIndex in 0..<frameLength {
                var peak = Float(0)
                for channelIndex in 0..<channelCount {
                    peak = max(peak, abs(channelData[channelIndex][frameIndex]))
                }
                let bucketIndex = min(targetSampleCount - 1, absoluteFrameIndex / framesPerBucket)
                peaks[bucketIndex] = max(peaks[bucketIndex], peak)
                absoluteFrameIndex += 1
            }
        }

        guard let maximumPeak = peaks.max(), maximumPeak > 0 else { return peaks.map { _ in 0 } }
        return peaks.map { Double(min(1, $0 / maximumPeak)) }
    }
}
