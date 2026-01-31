//
//  SpeechRecognizer.swift
//  LocalDictate
//
//  Local speech recognition using Whisper.cpp
//  Runs 100% offline on device
//

import Foundation

class SpeechRecognizer: ObservableObject {
    // MARK: - Properties
    @Published var isProcessing = false
    @Published var progress: Float = 0.0
    
    private var whisperEngine: WhisperEngine?
    private let processingQueue = DispatchQueue(label: "com.localdictate.speech", qos: .userInitiated)
    
    // MARK: - Initialization
    init() {
        whisperEngine = WhisperEngine()
    }
    
    // MARK: - Public Methods
    func loadModel(modelPath: String) async throws {
        try await whisperEngine?.loadModel(from: modelPath)
    }
    
    func transcribe(audioData: Data) async throws -> String {
        guard let engine = whisperEngine else {
            throw SpeechRecognizerError.engineNotInitialized
        }
        
        await MainActor.run {
            isProcessing = true
            progress = 0.0
        }
        
        defer {
            Task { @MainActor in
                isProcessing = false
                progress = 1.0
            }
        }
        
        // Convert Data to Float array
        let samples = audioData.withUnsafeBytes { buffer -> [Float] in
            let floatBuffer = buffer.bindMemory(to: Float.self)
            return Array(floatBuffer)
        }
        
        // Run transcription
        let result = try await engine.transcribe(samples: samples) { [weak self] currentProgress in
            Task { @MainActor in
                self?.progress = currentProgress
            }
        }
        
        return result
    }
    
    func transcribeSamples(_ samples: [Float]) async throws -> String {
        guard let engine = whisperEngine else {
            throw SpeechRecognizerError.engineNotInitialized
        }
        
        await MainActor.run {
            isProcessing = true
            progress = 0.0
        }
        
        defer {
            Task { @MainActor in
                isProcessing = false
                progress = 1.0
            }
        }
        
        let result = try await engine.transcribe(samples: samples) { [weak self] currentProgress in
            Task { @MainActor in
                self?.progress = currentProgress
            }
        }
        
        return result
    }
}

// MARK: - Errors
enum SpeechRecognizerError: LocalizedError {
    case engineNotInitialized
    case modelNotLoaded
    case transcriptionFailed(String)
    case invalidAudioData
    
    var errorDescription: String? {
        switch self {
        case .engineNotInitialized:
            return "Speech recognition engine not initialized"
        case .modelNotLoaded:
            return "Whisper model not loaded"
        case .transcriptionFailed(let message):
            return "Transcription failed: \(message)"
        case .invalidAudioData:
            return "Invalid audio data format"
        }
    }
}
