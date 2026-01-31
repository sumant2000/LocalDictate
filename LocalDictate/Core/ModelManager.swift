//
//  ModelManager.swift
//  LocalDictate
//
//  Manages AI model downloading, loading, and lifecycle
//

import Foundation

class ModelManager: ObservableObject {
    // MARK: - Singleton
    static let shared = ModelManager()
    
    // MARK: - Properties
    @Published var isDownloadingWhisper = false
    @Published var isDownloadingCorrector = false
    @Published var whisperDownloadProgress: Double = 0
    @Published var correctorDownloadProgress: Double = 0
    @Published var whisperModelLoaded = false
    @Published var correctorModelLoaded = false
    
    @Published var selectedWhisperModel: WhisperEngine.WhisperModel = .base
    @Published var selectedCorrectorModel: TextCorrector.CorrectionModel = .phi3Mini
    
    private var whisperEngine: WhisperEngine?
    private var textCorrector: TextCorrector?
    
    // Storage paths
    private static let appSupportDirectory: URL = {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return appSupport.appendingPathComponent("LocalDictate")
    }()
    
    // MARK: - Initialization
    init() {
        // Create directories
        createDirectories()
        
        // Load saved preferences
        loadPreferences()
    }
    
    // MARK: - Directory Setup
    private func createDirectories() {
        let directories = [
            Self.appSupportDirectory,
            Self.appSupportDirectory.appendingPathComponent("Models"),
            Self.appSupportDirectory.appendingPathComponent("Models/Whisper"),
            Self.appSupportDirectory.appendingPathComponent("Models/LLM"),
            Self.appSupportDirectory.appendingPathComponent("Cache"),
            Self.appSupportDirectory.appendingPathComponent("Logs")
        ]
        
        for dir in directories {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
    }
    
    // MARK: - Preferences
    private func loadPreferences() {
        if let whisperRaw = UserDefaults.standard.string(forKey: "selectedWhisperModel"),
           let whisperModel = WhisperEngine.WhisperModel(rawValue: whisperRaw) {
            selectedWhisperModel = whisperModel
        }
        
        if let correctorRaw = UserDefaults.standard.string(forKey: "selectedCorrectorModel"),
           let correctorModel = TextCorrector.CorrectionModel(rawValue: correctorRaw) {
            selectedCorrectorModel = correctorModel
        }
    }
    
    private func savePreferences() {
        UserDefaults.standard.set(selectedWhisperModel.rawValue, forKey: "selectedWhisperModel")
        UserDefaults.standard.set(selectedCorrectorModel.rawValue, forKey: "selectedCorrectorModel")
    }
    
    // MARK: - Model Loading
    func loadWhisperModel() async throws {
        if !WhisperEngine.isModelDownloaded(selectedWhisperModel) {
            throw ModelError.modelNotDownloaded
        }
        
        whisperEngine = WhisperEngine()
        try await whisperEngine?.loadModel(selectedWhisperModel)
        
        await MainActor.run {
            whisperModelLoaded = true
        }
    }
    
    func loadCorrectionModel() async throws {
        if !TextCorrector.isModelDownloaded(selectedCorrectorModel) {
            // Use rule-based correction as fallback
            textCorrector = TextCorrector()
            await MainActor.run {
                correctorModelLoaded = true // Mark as loaded even without LLM
            }
            return
        }
        
        textCorrector = TextCorrector()
        try await textCorrector?.loadModel(selectedCorrectorModel)
        
        await MainActor.run {
            correctorModelLoaded = true
        }
    }
    
    // MARK: - Model Downloading
    func downloadWhisperModel(_ model: WhisperEngine.WhisperModel? = nil) async throws {
        let targetModel = model ?? selectedWhisperModel
        
        await MainActor.run {
            isDownloadingWhisper = true
            whisperDownloadProgress = 0
        }
        
        defer {
            Task { @MainActor in
                isDownloadingWhisper = false
            }
        }
        
        try await WhisperEngine.downloadModel(targetModel) { [weak self] progress in
            Task { @MainActor in
                self?.whisperDownloadProgress = progress
            }
        }
        
        // Update selection if different
        if let model = model {
            await MainActor.run {
                selectedWhisperModel = model
                savePreferences()
            }
        }
    }
    
    func downloadCorrectorModel(_ model: TextCorrector.CorrectionModel? = nil) async throws {
        let targetModel = model ?? selectedCorrectorModel
        
        await MainActor.run {
            isDownloadingCorrector = true
            correctorDownloadProgress = 0
        }
        
        defer {
            Task { @MainActor in
                isDownloadingCorrector = false
            }
        }
        
        try await TextCorrector.downloadModel(targetModel) { [weak self] progress in
            Task { @MainActor in
                self?.correctorDownloadProgress = progress
            }
        }
        
        if let model = model {
            await MainActor.run {
                selectedCorrectorModel = model
                savePreferences()
            }
        }
    }
    
    func downloadAllModels() async {
        do {
            try await downloadWhisperModel()
            try await downloadCorrectorModel()
        } catch {
            print("Error downloading models: \(error)")
        }
    }
    
    // MARK: - Model Status
    func isWhisperModelReady() -> Bool {
        return WhisperEngine.isModelDownloaded(selectedWhisperModel)
    }
    
    func isCorrectorModelReady() -> Bool {
        return TextCorrector.isModelDownloaded(selectedCorrectorModel)
    }
    
    func getWhisperModelPath() -> String {
        return WhisperEngine.getModelPath(selectedWhisperModel)
    }
    
    func getCorrectorModelPath() -> String {
        return TextCorrector.getModelPath(selectedCorrectorModel)
    }
    
    // MARK: - Storage Info
    func getStorageUsed() -> Int64 {
        var totalSize: Int64 = 0
        
        let modelsDir = Self.appSupportDirectory.appendingPathComponent("Models")
        
        if let enumerator = FileManager.default.enumerator(at: modelsDir, includingPropertiesForKeys: [.fileSizeKey]) {
            for case let fileURL as URL in enumerator {
                if let values = try? fileURL.resourceValues(forKeys: [.fileSizeKey]),
                   let size = values.fileSize {
                    totalSize += Int64(size)
                }
            }
        }
        
        return totalSize
    }
    
    func formatBytes(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }
    
    // MARK: - Model Selection
    func selectWhisperModel(_ model: WhisperEngine.WhisperModel) async throws {
        selectedWhisperModel = model
        savePreferences()
        
        if WhisperEngine.isModelDownloaded(model) {
            try await loadWhisperModel()
        }
    }
    
    func selectCorrectorModel(_ model: TextCorrector.CorrectionModel) async throws {
        selectedCorrectorModel = model
        savePreferences()
        
        if TextCorrector.isModelDownloaded(model) {
            try await loadCorrectionModel()
        }
    }
    
    // MARK: - Cleanup
    func deleteAllModels() throws {
        let modelsDir = Self.appSupportDirectory.appendingPathComponent("Models")
        try FileManager.default.removeItem(at: modelsDir)
        createDirectories()
        
        whisperModelLoaded = false
        correctorModelLoaded = false
    }
}

// MARK: - Errors
enum ModelError: LocalizedError {
    case modelNotDownloaded
    case downloadFailed
    case loadFailed
    
    var errorDescription: String? {
        switch self {
        case .modelNotDownloaded:
            return "Model has not been downloaded yet"
        case .downloadFailed:
            return "Failed to download model"
        case .loadFailed:
            return "Failed to load model"
        }
    }
}
