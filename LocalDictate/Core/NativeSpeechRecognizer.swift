//
//  NativeSpeechRecognizer.swift
//  LocalDictate
//
//  Uses Apple's built-in Speech Recognition for quick testing
//  No model downloads required - works immediately on macOS
//

import Foundation
import Speech
import AVFoundation

class NativeSpeechRecognizer: NSObject, ObservableObject {
    // MARK: - Properties
    @Published var isProcessing = false
    @Published var isAuthorized = false
    @Published var transcribedText = ""
    
    private let speechRecognizer: SFSpeechRecognizer?
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private let audioEngine = AVAudioEngine()
    
    // For recording mode (record then transcribe)
    private var audioFile: AVAudioFile?
    private var recordingURL: URL?
    
    // MARK: - Initialization
    override init() {
        // Use system locale or default to English
        speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
        super.init()
        
        speechRecognizer?.delegate = self
        requestAuthorization()
    }
    
    // MARK: - Authorization
    func requestAuthorization() {
        SFSpeechRecognizer.requestAuthorization { [weak self] status in
            DispatchQueue.main.async {
                switch status {
                case .authorized:
                    self?.isAuthorized = true
                    print("Speech recognition authorized")
                case .denied:
                    self?.isAuthorized = false
                    print("Speech recognition denied")
                case .restricted:
                    self?.isAuthorized = false
                    print("Speech recognition restricted")
                case .notDetermined:
                    self?.isAuthorized = false
                    print("Speech recognition not determined")
                @unknown default:
                    self?.isAuthorized = false
                }
            }
        }
    }
    
    // MARK: - Transcribe from Audio Samples
    func transcribe(samples: [Float], sampleRate: Double = 16000) async throws -> String {
        guard let recognizer = speechRecognizer, recognizer.isAvailable else {
            throw NativeSpeechError.recognizerNotAvailable
        }
        
        guard isAuthorized else {
            throw NativeSpeechError.notAuthorized
        }
        
        await MainActor.run {
            isProcessing = true
            transcribedText = ""
        }
        
        defer {
            Task { @MainActor in
                isProcessing = false
            }
        }
        
        // Convert samples to audio file
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("wav")
        
        try writeSamplesToWAV(samples: samples, sampleRate: sampleRate, url: tempURL)
        
        defer {
            try? FileManager.default.removeItem(at: tempURL)
        }
        
        // Transcribe the audio file
        return try await transcribeAudioFile(url: tempURL)
    }
    
    // MARK: - Transcribe Audio File
    func transcribeAudioFile(url: URL) async throws -> String {
        guard let recognizer = speechRecognizer, recognizer.isAvailable else {
            throw NativeSpeechError.recognizerNotAvailable
        }
        
        return try await withCheckedThrowingContinuation { continuation in
            let request = SFSpeechURLRecognitionRequest(url: url)
            request.shouldReportPartialResults = false
            
            // Use on-device recognition if available (no internet needed)
            if #available(macOS 13.0, *) {
                request.requiresOnDeviceRecognition = true
            }
            
            recognizer.recognitionTask(with: request) { result, error in
                if let error = error {
                    continuation.resume(throwing: error)
                    return
                }
                
                guard let result = result else {
                    continuation.resume(throwing: NativeSpeechError.noResult)
                    return
                }
                
                if result.isFinal {
                    let text = result.bestTranscription.formattedString
                    continuation.resume(returning: text)
                }
            }
        }
    }
    
    // MARK: - Real-time Recognition
    func startRealTimeRecognition() throws {
        guard let recognizer = speechRecognizer, recognizer.isAvailable else {
            throw NativeSpeechError.recognizerNotAvailable
        }
        
        // Cancel any ongoing task
        recognitionTask?.cancel()
        recognitionTask = nil
        
        // Configure audio session
        let inputNode = audioEngine.inputNode
        let recordingFormat = inputNode.outputFormat(forBus: 0)
        
        // Create recognition request
        recognitionRequest = SFSpeechAudioBufferRecognitionRequest()
        guard let request = recognitionRequest else {
            throw NativeSpeechError.requestCreationFailed
        }
        
        request.shouldReportPartialResults = true
        
        if #available(macOS 13.0, *) {
            request.requiresOnDeviceRecognition = true
        }
        
        // Start recognition task
        recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
            if let result = result {
                DispatchQueue.main.async {
                    self?.transcribedText = result.bestTranscription.formattedString
                }
            }
            
            if error != nil || result?.isFinal == true {
                self?.audioEngine.stop()
                inputNode.removeTap(onBus: 0)
                self?.recognitionRequest = nil
                self?.recognitionTask = nil
            }
        }
        
        // Install tap on input
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { [weak self] buffer, _ in
            self?.recognitionRequest?.append(buffer)
        }
        
        audioEngine.prepare()
        try audioEngine.start()
        
        DispatchQueue.main.async {
            self.isProcessing = true
        }
    }
    
    func stopRealTimeRecognition() -> String {
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        recognitionRequest?.endAudio()
        
        DispatchQueue.main.async {
            self.isProcessing = false
        }
        
        return transcribedText
    }
    
    // MARK: - Audio File Writing
    private func writeSamplesToWAV(samples: [Float], sampleRate: Double, url: URL) throws {
        let format = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: sampleRate,
            channels: 1,
            interleaved: false
        )!
        
        let buffer = AVAudioPCMBuffer(
            pcmFormat: format,
            frameCapacity: AVAudioFrameCount(samples.count)
        )!
        
        buffer.frameLength = buffer.frameCapacity
        
        // Copy samples to buffer
        let channelData = buffer.floatChannelData![0]
        for (index, sample) in samples.enumerated() {
            channelData[index] = sample
        }
        
        // Write to file
        let audioFile = try AVAudioFile(forWriting: url, settings: format.settings)
        try audioFile.write(from: buffer)
    }
}

// MARK: - SFSpeechRecognizerDelegate
extension NativeSpeechRecognizer: SFSpeechRecognizerDelegate {
    func speechRecognizer(_ speechRecognizer: SFSpeechRecognizer, availabilityDidChange available: Bool) {
        print("Speech recognizer availability changed: \(available)")
    }
}

// MARK: - Errors
enum NativeSpeechError: LocalizedError {
    case recognizerNotAvailable
    case notAuthorized
    case requestCreationFailed
    case noResult
    case audioProcessingFailed
    
    var errorDescription: String? {
        switch self {
        case .recognizerNotAvailable:
            return "Speech recognizer is not available"
        case .notAuthorized:
            return "Speech recognition not authorized"
        case .requestCreationFailed:
            return "Failed to create recognition request"
        case .noResult:
            return "No transcription result"
        case .audioProcessingFailed:
            return "Failed to process audio"
        }
    }
}
