import Foundation
import AVFoundation

class SoundManager: ObservableObject {
    static let shared = SoundManager()
    
    private var audioPlayer: AVAudioPlayer?
    private var sosTimer: Timer?
    private var pressingTimer: Timer?
    private var sosWorkItem: DispatchWorkItem?
    private var toneStopWorkItem: DispatchWorkItem?
    
    @Published var isSOSActive = false
    @Published var isPressing = false
    
    // Morse code parameters
    private let dotDuration: TimeInterval = 0.2
    private let dashDuration: TimeInterval = 0.6
    private let gapDuration: TimeInterval = 0.2
    private let letterGapDuration: TimeInterval = 0.6
    private let wordGapDuration: TimeInterval = 1.4
    
    init() {
        prepareAudioPlayer()
    }
    
    private func activateAudioSession() {
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.duckOthers])
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            print("AudioSession setup failed: \(error)")
        }
    }

    private func deactivateAudioSessionIfIdle() {
        guard !isSOSActive && !isPressing else { return }
        do {
            try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        } catch {
            print("AudioSession deactivation failed: \(error)")
        }
    }
    
    private func prepareAudioPlayer() {
        // Generate the beep file once during init
        generateToneFile()
    }
    
    // MARK: - Pressing Sound (Countdown)
    
    func startPressingSound() {
        guard !isPressing else { return }
        isPressing = true
        activateAudioSession()
        
        // Play a fast beep (Warning)
        // Beep every 0.25 seconds
        playTone(duration: 0.1) // Immediate first beep
        
        pressingTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            self?.playTone(duration: 0.1)
        }
    }
    
    func stopPressingSound() {
        isPressing = false
        pressingTimer?.invalidate()
        pressingTimer = nil
        deactivateAudioSessionIfIdle()
    }
    
    // MARK: - SOS Alarm
    
    func playSOSTone() {
        stopPressingSound() // Ensure pressing sound stops
        guard !isSOSActive else { return }
        isSOSActive = true
        activateAudioSession()
        
        // Start the SOS sequence loop
        startMorseSequence()
    }
    
    func stopSOS() {
        isSOSActive = false
        sosTimer?.invalidate()
        sosTimer = nil
        sosWorkItem?.cancel()
        sosWorkItem = nil
        toneStopWorkItem?.cancel()
        toneStopWorkItem = nil
        audioPlayer?.stop()
        deactivateAudioSessionIfIdle()
    }
    
    // MARK: - Internal Logic
    
    private func startMorseSequence() {
        sosWorkItem?.cancel()
        sosWorkItem = nil
        let sequence: [(duration: TimeInterval, isSound: Bool)] = [
            // S
            (dotDuration, true), (gapDuration, false),
            (dotDuration, true), (gapDuration, false),
            (dotDuration, true), (letterGapDuration, false),
            // O
            (dashDuration, true), (gapDuration, false),
            (dashDuration, true), (gapDuration, false),
            (dashDuration, true), (letterGapDuration, false),
            // S
            (dotDuration, true), (gapDuration, false),
            (dotDuration, true), (gapDuration, false),
            (dotDuration, true), (wordGapDuration, false)
        ]
        
        playNextSignal(sequence: sequence, index: 0)
    }
    
    private func playNextSignal(sequence: [(duration: TimeInterval, isSound: Bool)], index: Int) {
        guard isSOSActive else { return }
        
        let item = sequence[index % sequence.count]
        
        if item.isSound {
            playTone(duration: item.duration)
        }
        
        let nextDelay = item.duration
        let workItem = DispatchWorkItem { [weak self] in
            self?.playNextSignal(sequence: sequence, index: index + 1)
        }
        sosWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + nextDelay, execute: workItem)
    }
    
    private func playTone(duration: TimeInterval) {
        // Ensure player is ready
        guard let player = audioPlayer else { return }
        
        toneStopWorkItem?.cancel()
        if player.isPlaying {
            player.stop()
            player.currentTime = 0
        }
        
        player.currentTime = 0
        player.volume = 1.0
        player.play()
        
        let stopWorkItem = DispatchWorkItem { [weak self] in
            self?.audioPlayer?.stop()
        }
        toneStopWorkItem = stopWorkItem
        DispatchQueue.main.asyncAfter(deadline: .now() + duration, execute: stopWorkItem)
    }
    
    private func generateToneFile() {
        let frequency = 880.0 // A5
        let amplitude = 1.0
        let sampleRate = 44100.0
        let duration = 2.0 // Long enough buffer
        
        let frameCount = Int(sampleRate * duration)
        guard let audioFormat = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) else { return }
        guard let buffer = AVAudioPCMBuffer(pcmFormat: audioFormat, frameCapacity: AVAudioFrameCount(frameCount)) else { return }
        
        let channelData = buffer.floatChannelData![0]
        
        for i in 0..<frameCount {
            let x = Double(i) / sampleRate
            let value = Float(amplitude * sin(2.0 * .pi * frequency * x))
            channelData[i] = value
        }
        
        buffer.frameLength = AVAudioFrameCount(frameCount)
        
        let tempUrl = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("beep_v2.wav")
        
        do {
            let file = try AVAudioFile(forWriting: tempUrl, settings: audioFormat.settings)
            try file.write(from: buffer)
            
            audioPlayer = try AVAudioPlayer(contentsOf: tempUrl)
            audioPlayer?.prepareToPlay()
        } catch {
            print("Tone generation failed: \(error)")
        }
    }
}
