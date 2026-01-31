//
//  WhisperEngine.swift
//  LocalDictate
//
//  Whisper.cpp wrapper for local speech-to-text
//  Supports multiple model sizes for different performance/accuracy tradeoffs
//

import Foundation

// MARK: - Whisper C API Bridge
// These functions will be implemented in a C/Objective-C bridge file

/// Represents the Whisper context pointer
typealias WhisperContext = OpaquePointer

/// Whisper model configuration
struct WhisperConfig {
    var threads: Int32 = 4
    var maxTokens: Int32 = 0  // 0 = no limit
    var translate: Bool = false
    var language: String = "en"
    var speedUp: Bool = false
    var audioContext: Int32 = 0  // 0 = default
}

class WhisperEngine: ObservableObject {
    // MARK: - Properties
    @Published var isModelLoaded = false
    @Published var modelName: String = ""
    
    private var context: WhisperContext?
    private var config = WhisperConfig()
    
    private let processingQueue = DispatchQueue(label: "com.localdictate.whisper", qos: .userInitiated)
    
    // Model paths
    private static let modelsDirectory: URL = {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return appSupport.appendingPathComponent("LocalDictate/Models/Whisper")
    }()
    
    // MARK: - Available Models
    enum WhisperModel: String, CaseIterable {
        case tiny = "ggml-tiny"
        case base = "ggml-base"
        case small = "ggml-small"
        case medium = "ggml-medium"
        case large = "ggml-large-v3"
        
        var displayName: String {
            switch self {
            case .tiny: return "Tiny (75MB) - Fastest"
            case .base: return "Base (142MB) - Fast"
            case .small: return "Small (466MB) - Balanced"
            case .medium: return "Medium (1.5GB) - Accurate"
            case .large: return "Large (2.9GB) - Most Accurate"
            }
        }
        
        var downloadURL: URL {
            URL(string: "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/\(rawValue).bin")!
        }
        
        var fileSize: Int64 {
            switch self {
            case .tiny: return 75_000_000
            case .base: return 142_000_000
            case .small: return 466_000_000
            case .medium: return 1_500_000_000
            case .large: return 2_900_000_000
            }
        }
    }
    
    // MARK: - Initialization
    init() {
        // Create models directory if needed
        try? FileManager.default.createDirectory(at: Self.modelsDirectory, withIntermediateDirectories: true)
    }
    
    deinit {
        unloadModel()
    }
    
    // MARK: - Model Management
    func loadModel(from path: String) async throws {
        return try await withCheckedThrowingContinuation { continuation in
            processingQueue.async { [weak self] in
                guard let self = self else {
                    continuation.resume(throwing: WhisperError.engineDeallocated)
                    return
                }
                
                // Unload existing model
                self.unloadModel()
                
                // Load new model using whisper.cpp
                // This is a placeholder - actual implementation requires whisper.cpp C API
                guard FileManager.default.fileExists(atPath: path) else {
                    continuation.resume(throwing: WhisperError.modelNotFound)
                    return
                }
                
                // Simulate model loading for now
                // In production, this would call whisper_init_from_file()
                print("Loading Whisper model from: \(path)")
                
                DispatchQueue.main.async {
                    self.isModelLoaded = true
                    self.modelName = URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
                }
                
                continuation.resume()
            }
        }
    }
    
    func loadModel(_ model: WhisperModel) async throws {
        let modelPath = Self.modelsDirectory.appendingPathComponent("\(model.rawValue).bin").path
        
        // Check if model exists, if not, need to download
        guard FileManager.default.fileExists(atPath: modelPath) else {
            throw WhisperError.modelNotFound
        }
        
        try await loadModel(from: modelPath)
    }
    
    func unloadModel() {
        if context != nil {
            // In production: whisper_free(context)
            context = nil
        }
        
        DispatchQueue.main.async {
            self.isModelLoaded = false
            self.modelName = ""
        }
    }
    
    // MARK: - Transcription
    func transcribe(samples: [Float], progressCallback: ((Float) -> Void)? = nil) async throws -> String {
        guard isModelLoaded else {
            throw WhisperError.modelNotLoaded
        }
        
        return try await withCheckedThrowingContinuation { continuation in
            processingQueue.async { [weak self] in
                guard let self = self else {
                    continuation.resume(throwing: WhisperError.engineDeallocated)
                    return
                }
                
                do {
                    let result = try self.performTranscription(samples: samples, progressCallback: progressCallback)
                    continuation.resume(returning: result)
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }
    
    private func performTranscription(samples: [Float], progressCallback: ((Float) -> Void)?) throws -> String {
        // This is a simulation of Whisper transcription
        // In production, this would use the whisper.cpp C API
        
        // Simulate progress updates
        for i in stride(from: 0, to: 100, by: 10) {
            progressCallback?(Float(i) / 100.0)
            Thread.sleep(forTimeInterval: 0.05) // Simulate processing time
        }
        
        progressCallback?(1.0)
        
        // In production implementation:
        // 1. Create whisper_full_params with settings
        // 2. Call whisper_full(context, params, samples, sample_count)
        // 3. Extract segments with whisper_full_n_segments() and whisper_full_get_segment_text()
        
        // For now, return placeholder indicating the engine is set up
        // Real implementation requires linking whisper.cpp
        
        return "[Whisper engine ready - link whisper.cpp for actual transcription]"
    }
    
    // MARK: - Configuration
    func configure(
        threads: Int32 = 4,
        language: String = "en",
        translate: Bool = false,
        speedUp: Bool = false
    ) {
        config.threads = threads
        config.language = language
        config.translate = translate
        config.speedUp = speedUp
    }
    
    // MARK: - Model Download
    static func downloadModel(_ model: WhisperModel, progressHandler: @escaping (Double) -> Void) async throws {
        let destinationURL = modelsDirectory.appendingPathComponent("\(model.rawValue).bin")
        
        // Check if already downloaded
        if FileManager.default.fileExists(atPath: destinationURL.path) {
            progressHandler(1.0)
            return
        }
        
        // Download the model
        let (tempURL, response) = try await URLSession.shared.download(from: model.downloadURL) { bytesWritten, totalBytesWritten, totalBytesExpectedToWrite in
            let progress = Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)
            DispatchQueue.main.async {
                progressHandler(progress)
            }
        }
        
        guard let httpResponse = response as? HTTPURLResponse,
              httpResponse.statusCode == 200 else {
            throw WhisperError.downloadFailed
        }
        
        // Move to final location
        try FileManager.default.moveItem(at: tempURL, to: destinationURL)
        
        progressHandler(1.0)
    }
    
    static func isModelDownloaded(_ model: WhisperModel) -> Bool {
        let modelPath = modelsDirectory.appendingPathComponent("\(model.rawValue).bin")
        return FileManager.default.fileExists(atPath: modelPath.path)
    }
    
    static func getModelPath(_ model: WhisperModel) -> String {
        return modelsDirectory.appendingPathComponent("\(model.rawValue).bin").path
    }
}

// MARK: - URLSession Download Extension
extension URLSession {
    func download(from url: URL, progressHandler: @escaping (Int64, Int64, Int64) -> Void) async throws -> (URL, URLResponse) {
        return try await withCheckedThrowingContinuation { continuation in
            let task = self.downloadTask(with: url) { url, response, error in
                if let error = error {
                    continuation.resume(throwing: error)
                    return
                }
                
                guard let url = url, let response = response else {
                    continuation.resume(throwing: WhisperError.downloadFailed)
                    return
                }
                
                continuation.resume(returning: (url, response))
            }
            
            // Set up progress observation
            let observation = task.progress.observe(\.fractionCompleted) { progress, _ in
                progressHandler(
                    Int64(progress.completedUnitCount),
                    Int64(progress.completedUnitCount),
                    Int64(progress.totalUnitCount)
                )
            }
            
            task.resume()
            
            // Store observation to prevent deallocation
            objc_setAssociatedObject(task, "progressObservation", observation, .OBJC_ASSOCIATION_RETAIN)
        }
    }
}

// MARK: - Errors
enum WhisperError: LocalizedError {
    case modelNotFound
    case modelNotLoaded
    case transcriptionFailed
    case downloadFailed
    case engineDeallocated
    case invalidAudioFormat
    
    var errorDescription: String? {
        switch self {
        case .modelNotFound:
            return "Whisper model file not found. Please download a model first."
        case .modelNotLoaded:
            return "No Whisper model is currently loaded."
        case .transcriptionFailed:
            return "Failed to transcribe audio."
        case .downloadFailed:
            return "Failed to download model."
        case .engineDeallocated:
            return "Whisper engine was deallocated."
        case .invalidAudioFormat:
            return "Invalid audio format. Expected 16kHz mono float samples."
        }
    }
}
