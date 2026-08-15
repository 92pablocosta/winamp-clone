import Accelerate
import AVFoundation
import Foundation
import os

/// Turns the audio stream into something the visualizer can draw.
///
/// `process` runs on a real-time audio thread. Everything it touches is
/// preallocated: no allocation, no ARC traffic, no AppKit. The finished frame
/// is published under an uncontended lock held only long enough to copy 76
/// floats, and the main thread reads it whenever it redraws.
final class SpectrumAnalyzer: @unchecked Sendable {
    /// The visualizer is 76 pixels wide, so 76 bars.
    static let barCount = 76
    private static let log2n: vDSP_Length = 9
    private static let fftSize = 1 << Int(log2n)  // 512

    private let setup: FFTSetup
    private let window: UnsafeMutablePointer<Float>
    private let samples: UnsafeMutablePointer<Float>
    private let windowed: UnsafeMutablePointer<Float>
    private let realParts: UnsafeMutablePointer<Float>
    private let imaginaryParts: UnsafeMutablePointer<Float>
    private let magnitudes: UnsafeMutablePointer<Float>

    /// Which FFT bin each bar starts at, precomputed so the audio thread never
    /// calls `log`.
    private let barBins: [Int]

    private var lock = os_unfair_lock_s()
    private var publishedBars = [Float](repeating: 0, count: barCount)
    private var publishedWave = [Float](repeating: 0, count: barCount)

    init() {
        let size = Self.fftSize
        setup = vDSP_create_fftsetup(Self.log2n, FFTRadix(kFFTRadix2))!

        window = .allocate(capacity: size)
        samples = .allocate(capacity: size)
        windowed = .allocate(capacity: size)
        realParts = .allocate(capacity: size / 2)
        imaginaryParts = .allocate(capacity: size / 2)
        magnitudes = .allocate(capacity: size / 2)

        samples.initialize(repeating: 0, count: size)
        windowed.initialize(repeating: 0, count: size)
        realParts.initialize(repeating: 0, count: size / 2)
        imaginaryParts.initialize(repeating: 0, count: size / 2)
        magnitudes.initialize(repeating: 0, count: size / 2)

        vDSP_hann_window(window, vDSP_Length(size), Int32(vDSP_HANN_NORM))

        // Bars are spaced logarithmically, because that is how the ear hears
        // and how the original looked: bass occupies the left third.
        let bins = size / 2
        barBins = (0...Self.barCount).map { index in
            let t = Double(index) / Double(Self.barCount)
            let bin = pow(Double(bins), t)
            return min(bins - 1, max(1, Int(bin)))
        }
    }

    deinit {
        vDSP_destroy_fftsetup(setup)
        window.deallocate()
        samples.deallocate()
        windowed.deallocate()
        realParts.deallocate()
        imaginaryParts.deallocate()
        magnitudes.deallocate()
    }

    /// Called on the audio thread.
    func process(_ buffer: AVAudioPCMBuffer) {
        guard let channels = buffer.floatChannelData else { return }
        let available = Int(buffer.frameLength)
        guard available > 0 else { return }

        let size = Self.fftSize
        let count = min(size, available)
        let channelCount = Int(buffer.format.channelCount)

        // Downmix to mono in place.
        if channelCount >= 2 {
            vDSP_vadd(channels[0], 1, channels[1], 1, samples, 1, vDSP_Length(count))
            var half: Float = 0.5
            vDSP_vsmul(samples, 1, &half, samples, 1, vDSP_Length(count))
        } else {
            cblas_scopy(Int32(count), channels[0], 1, samples, 1)
        }
        if count < size {
            (samples + count).update(repeating: 0, count: size - count)
        }

        publishWaveform()

        vDSP_vmul(samples, 1, window, 1, windowed, 1, vDSP_Length(size))

        var split = DSPSplitComplex(realp: realParts, imagp: imaginaryParts)
        windowed.withMemoryRebound(to: DSPComplex.self, capacity: size / 2) { pointer in
            vDSP_ctoz(pointer, 2, &split, 1, vDSP_Length(size / 2))
        }
        vDSP_fft_zrip(setup, &split, 1, Self.log2n, FFTDirection(FFT_FORWARD))
        vDSP_zvabs(&split, 1, magnitudes, 1, vDSP_Length(size / 2))

        publishBars()
    }

    private func publishWaveform() {
        // One sample per bar, evenly spaced across the buffer.
        let stride = max(1, Self.fftSize / Self.barCount)
        os_unfair_lock_lock(&lock)
        for bar in 0..<Self.barCount {
            publishedWave[bar] = samples[min(Self.fftSize - 1, bar * stride)]
        }
        os_unfair_lock_unlock(&lock)
    }

    private func publishBars() {
        os_unfair_lock_lock(&lock)
        for bar in 0..<Self.barCount {
            let start = barBins[bar]
            let end = max(start + 1, barBins[bar + 1])
            var peak: Float = 0
            for bin in start..<end where magnitudes[bin] > peak {
                peak = magnitudes[bin]
            }
            // Into decibels, then normalised into 0...1 over a 60 dB window.
            let decibels = 20 * log10(max(peak, 1e-7) / Float(Self.fftSize))
            let normalised = max(0, min(1, (decibels + 66) / 60))
            // Ease the fall so bars drop rather than snap, the way the original
            // analyzer behaved.
            publishedBars[bar] = max(normalised, publishedBars[bar] * 0.72)
        }
        os_unfair_lock_unlock(&lock)
    }

    /// Called on the main thread when the visualizer redraws.
    func snapshot(into bars: inout [Float], waveform: inout [Float]) {
        os_unfair_lock_lock(&lock)
        bars = publishedBars
        waveform = publishedWave
        os_unfair_lock_unlock(&lock)
    }

    /// Zeroes the display, for when playback stops.
    func clear() {
        os_unfair_lock_lock(&lock)
        for index in publishedBars.indices { publishedBars[index] = 0 }
        for index in publishedWave.indices { publishedWave[index] = 0 }
        os_unfair_lock_unlock(&lock)
    }
}
