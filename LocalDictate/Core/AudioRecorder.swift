//
//  AudioRecorder.swift
//  LocalDictate
//
//  Records audio from the microphone for speech recognition
//

import Foundation
import AVFoundation
import Accelerate

class AudioRecorder: NSObject, ObservableObject {
    // MARK: - Properties
    @Published var isRecording = false
    @Published var audioLevel: Float = 0.0
    
    private var audioEngine: AVAudioEngine?
    private var audioBuffer: AVAudioPCMBuffer?
    private var recordedSamples: [Float] = []
    private let sampleRate: Double = 16000 // Whisper expects 16kHz
    private var levelTimer: Timer?
    
    private let audioQueue = DispatchQueue(label: "com.localdictate.audio", qos: .userInteractive)
    
    // MARK: - Initialization
    override init() {
        super.init()
    }
    
    // MARK: - Permissions
    func requestMicrophonePermission(completion: @escaping (Bool) -> Void) {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            completion(true)
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .audio) { granted in
                DispatchQueue.main.async {
                    completion(granted)
                }
            }
        case .denied, .restricted:
            completion(false)
        @unknown default:
            completion(false)
        }
    }
    
    // MARK: - Recording
    func startRecording() {
        audioQueue.async { [weak self] in
            self?.startRecordingInternal()
        }
    }
    
    private func startRecordingInternal() {
        guard !isRecording else { return }
        
        // Clear previous recording
        recordedSamples.removeAll()
        
        // Set up audio engine
        audioEngine = AVAudioEngine()
        guard let audioEngine = audioEngine else { return }
        
        let inputNode = audioEngine.inputNode
        let inputFormat = inputNode.outputFormat(forBus: 0)
        
        // Create format for Whisper (16kHz mono)
        guard let targetFormat = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: sampleRate,
            channels: 1,
            interleaved: false
        ) else { return }
        
        // Install tap on input node
        let bufferSize: AVAudioFrameCount = 1024
        
        // Create converter for sample rate conversion
        guard let converter = AVAudioConverter(from: inputFormat, to: targetFormat) else {
            print("Failed to create audio converter")
            return
        }
        
        inputNode.installTap(onBus: 0, bufferSize: bufferSize, format: inputFormat) { [weak self] buffer, time in
            self?.processAudioBuffer(buffer, converter: converter, targetFormat: targetFormat)
        }
        
        // Start the engine
        do {
            audioEngine.prepare()
            try audioEngine.start()
            
            DispatchQueue.main.async {
                self.isRecording = true
                self.startLevelMonitoring()
            }
            
            print("Audio recording started")
        } catch {
            print("Failed to start audio engine: \(error)")
        }
    }
    
    private func processAudioBuffer(_ buffer: AVAudioPCMBuffer, converter: AVAudioConverter, targetFormat: AVAudioFormat) {
        // Calculate output buffer size based on sample rate ratio
        let ratio = targetFormat.sampleRate / buffer.format.sampleRate
        let outputFrameCount = AVAudioFrameCount(Double(buffer.frameLength) * ratio)
        
        guard let outputBuffer = AVAudioPCMBuffer(
            pcmFormat: targetFormat,
            frameCapacity: outputFrameCount
        ) else { return }
        
        var error: NSError?
        let inputBlock: AVAudioConverterInputBlock = { _, outStatus in
            outStatus.pointee = .haveData
            return buffer
        }
        
        converter.convert(to: outputBuffer, error: &error, withInputFrom: inputBlock)
        
        if let error = error {
            print("Conversion error: \(error)")
            return
        }
        
        // Extract samples and add to buffer
        guard let channelData = outputBuffer.floatChannelData?[0] else { return }
        let samples = Array(UnsafeBufferPointer(start: channelData, count: Int(outputBuffer.frameLength)))
        
        audioQueue.async { [weak self] in
            self?.recordedSamples.append(contentsOf: samples)
        }
        
        // Update audio level for UI
        let level = calculateRMS(samples)
        DispatchQueue.main.async {
            self.audioLevel = level
        }
    }
    
    private func calculateRMS(_ samples: [Float]) -> Float {
        guard !samples.isEmpty else { return 0 }
        
        var rms: Float = 0
        vDSP_rmsqv(samples, 1, &rms, vDSP_Length(samples.count))
        
        // Convert to dB and normalize to 0-1 range
        let db = 20 * log10(max(rms, 0.0001))
        return max(0, min(1, (db + 60) / 60)) // Normalize -60dB to 0dB
    }
    
    func stopRecording() {
        audioQueue.async { [weak self] in
            self?.stopRecordingInternal()
        }
    }
    
    private func stopRecordingInternal() {
        guard isRecording else { return }
        
        audioEngine?.inputNode.removeTap(onBus: 0)
        audioEngine?.stop()
        audioEngine = nil
        
        DispatchQueue.main.async {
            self.isRecording = false
            self.stopLevelMonitoring()
            self.audioLevel = 0
        }
        
        print("Audio recording stopped. Recorded \(recordedSamples.count) samples")
    }
    
    // MARK: - Audio Data
    func getRecordedAudio() -> Data? {
        guard !recordedSamples.isEmpty else { return nil }
        
        // Convert Float array to Data for Whisper
        return recordedSamples.withUnsafeBufferPointer { buffer in
            Data(buffer: buffer)
        }
    }
    
    func getRecordedSamples() -> [Float] {
        return recordedSamples
    }
    
    // MARK: - Level Monitoring
    private func startLevelMonitoring() {
        levelTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            // Audio level is already being updated in processAudioBuffer
        }
    }
    
    private func stopLevelMonitoring() {
        levelTimer?.invalidate()
        levelTimer = nil
    }
}

// MARK: - Audio Buffer Extensions
extension AVAudioPCMBuffer {
    /// Convert buffer to array of Float samples
    var floatArray: [Float]? {
        guard let channelData = floatChannelData else { return nil }
        return Array(UnsafeBufferPointer(start: channelData[0], count: Int(frameLength)))
    }
}
