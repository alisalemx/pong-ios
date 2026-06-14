import AVFoundation

/// Generates short blips procedurally (no audio files needed) and plays them through a
/// small pool of player nodes so rapid hits can overlap. Uses the `.ambient` audio
/// category, so it mixes with other audio and respects the silent switch.
final class SoundPlayer {
    enum Tone { case paddle, wall, score, win }

    var enabled = true

    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var nextPlayer = 0
    private var buffers: [Tone: AVAudioPCMBuffer] = [:]
    private let sampleRate: Double = 44_100

    init() {
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        for _ in 0..<6 {
            let node = AVAudioPlayerNode()
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: format)
            players.append(node)
        }
        buffers[.paddle] = makeTone(frequency: 520, duration: 0.07, format: format)
        buffers[.wall]   = makeTone(frequency: 330, duration: 0.06, format: format)
        buffers[.score]  = makeChirp(from: 440, to: 180, duration: 0.18, format: format)
        buffers[.win]    = makeArpeggio([523, 659, 784, 1047], noteDuration: 0.10, format: format)
    }

    /// Activates the audio session and starts the engine. Safe to call repeatedly.
    func start() {
        configureSession()
        startEngine()
    }

    func stop() {
        engine.stop()
    }

    func play(_ tone: Tone) {
        guard enabled, let buffer = buffers[tone] else { return }
        if !engine.isRunning { startEngine() }
        guard engine.isRunning else { return }

        let node = players[nextPlayer]
        nextPlayer = (nextPlayer + 1) % players.count
        node.scheduleBuffer(buffer, at: nil, options: .interrupts, completionHandler: nil)
    }

    // MARK: - Engine / session

    private func configureSession() {
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        try? session.setActive(true)
        #endif
    }

    private func startEngine() {
        guard !engine.isRunning else { return }
        do {
            try engine.start()
            for player in players where !player.isPlaying { player.play() }
        } catch {
            // If audio can't start (rare), the game simply runs silently.
        }
    }

    // MARK: - Procedural synthesis

    private func makeTone(frequency: Double, duration: Double, format: AVAudioFormat) -> AVAudioPCMBuffer {
        let frameCount = AVAudioFrameCount(duration * sampleRate)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount)!
        buffer.frameLength = frameCount
        let samples = buffer.floatChannelData![0]

        let n = Double(frameCount)
        let attack = 0.005 * sampleRate
        let release = 0.020 * sampleRate
        for i in 0..<Int(frameCount) {
            let t = Double(i) / sampleRate
            var value = sin(2 * .pi * frequency * t)
            value += 0.2 * sin(2 * .pi * frequency * 2 * t) // a touch of warmth
            var env = 1.0
            if Double(i) < attack {
                env = Double(i) / attack
            } else if Double(i) > n - release {
                env = max(0, (n - Double(i)) / release)
            }
            samples[i] = Float(value * env * 0.25)
        }
        return buffer
    }

    private func makeChirp(from f0: Double, to f1: Double, duration: Double, format: AVAudioFormat) -> AVAudioPCMBuffer {
        let frameCount = AVAudioFrameCount(duration * sampleRate)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount)!
        buffer.frameLength = frameCount
        let samples = buffer.floatChannelData![0]

        let n = Double(frameCount)
        var phase = 0.0
        for i in 0..<Int(frameCount) {
            let frac = Double(i) / n
            let freq = f0 + (f1 - f0) * frac
            phase += 2 * .pi * freq / sampleRate
            let env = 1.0 - frac
            samples[i] = Float(sin(phase) * env * 0.25)
        }
        return buffer
    }

    private func makeArpeggio(_ freqs: [Double], noteDuration: Double, format: AVAudioFormat) -> AVAudioPCMBuffer {
        let noteFrames = Int(noteDuration * sampleRate)
        let total = AVAudioFrameCount(noteFrames * freqs.count)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: total)!
        buffer.frameLength = total
        let samples = buffer.floatChannelData![0]

        for (index, freq) in freqs.enumerated() {
            let start = index * noteFrames
            for j in 0..<noteFrames {
                let i = start + j
                if i >= Int(total) { break }
                let t = Double(j) / sampleRate
                let frac = Double(j) / Double(noteFrames)
                let env = sin(.pi * frac) // smooth swell per note
                samples[i] = Float(sin(2 * .pi * freq * t) * env * 0.22)
            }
        }
        return buffer
    }
}
