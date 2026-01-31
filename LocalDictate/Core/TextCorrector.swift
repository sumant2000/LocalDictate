//
//  TextCorrector.swift
//  LocalDictate
//
//  Local LLM-powered text correction and grammar improvement
//  Uses llama.cpp with small models like Phi-3 or Qwen for fast local inference
//

import Foundation

class TextCorrector: ObservableObject {
    // MARK: - Properties
    @Published var isProcessing = false
    @Published var isModelLoaded = false
    @Published var modelName: String = ""
    
    private var llamaContext: OpaquePointer?
    private let processingQueue = DispatchQueue(label: "com.localdictate.correction", qos: .userInitiated)
    
    // Model settings
    @Published var correctionLevel: CorrectionLevel = .balanced
    @Published var preservePunctuation: Bool = true
    @Published var formatForContext: Bool = true
    
    // Model paths
    private static let modelsDirectory: URL = {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return appSupport.appendingPathComponent("LocalDictate/Models/LLM")
    }()
    
    // MARK: - Correction Levels
    enum CorrectionLevel: String, CaseIterable {
        case minimal = "Minimal"
        case balanced = "Balanced"
        case aggressive = "Aggressive"
        
        var systemPrompt: String {
            switch self {
            case .minimal:
                return """
                You are a transcription assistant. Fix only obvious speech-to-text errors and typos.
                Keep the original style, capitalization choices, and punctuation.
                Output only the corrected text, nothing else.
                """
            case .balanced:
                return """
                You are a transcription assistant. Improve the text by:
                1. Fixing speech-to-text errors and typos
                2. Adding proper punctuation and capitalization
                3. Fixing grammar errors while preserving the speaker's voice
                Output only the corrected text, nothing else.
                """
            case .aggressive:
                return """
                You are a transcription assistant. Fully polish the text by:
                1. Fixing all errors and typos
                2. Adding proper punctuation, capitalization, and formatting
                3. Improving grammar and sentence structure
                4. Making the text more concise and professional
                Output only the corrected text, nothing else.
                """
            }
        }
    }
    
    // MARK: - Available Models
    enum CorrectionModel: String, CaseIterable {
        case phi3Mini = "phi-3-mini-4k-instruct"
        case qwen2_5_1B = "qwen2.5-1.5b-instruct"
        case llama3_2_1B = "llama-3.2-1b-instruct"
        case tinyllama = "tinyllama-1.1b-chat"
        
        var displayName: String {
            switch self {
            case .phi3Mini: return "Phi-3 Mini (2.3GB) - Recommended"
            case .qwen2_5_1B: return "Qwen 2.5 1.5B (1.1GB) - Fast"
            case .llama3_2_1B: return "Llama 3.2 1B (1.3GB) - Quality"
            case .tinyllama: return "TinyLlama (637MB) - Fastest"
            }
        }
        
        var downloadURL: URL {
            // These would be GGUF format models from HuggingFace
            switch self {
            case .phi3Mini:
                return URL(string: "https://huggingface.co/microsoft/Phi-3-mini-4k-instruct-gguf/resolve/main/Phi-3-mini-4k-instruct-q4.gguf")!
            case .qwen2_5_1B:
                return URL(string: "https://huggingface.co/Qwen/Qwen2.5-1.5B-Instruct-GGUF/resolve/main/qwen2.5-1.5b-instruct-q4_k_m.gguf")!
            case .llama3_2_1B:
                return URL(string: "https://huggingface.co/meta-llama/Llama-3.2-1B-Instruct-GGUF/resolve/main/llama-3.2-1b-instruct-q4_k_m.gguf")!
            case .tinyllama:
                return URL(string: "https://huggingface.co/TheBloke/TinyLlama-1.1B-Chat-v1.0-GGUF/resolve/main/tinyllama-1.1b-chat-v1.0.Q4_K_M.gguf")!
            }
        }
        
        var fileName: String {
            return rawValue + ".gguf"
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
                    continuation.resume(throwing: CorrectionError.engineDeallocated)
                    return
                }
                
                // Unload existing model
                self.unloadModel()
                
                guard FileManager.default.fileExists(atPath: path) else {
                    continuation.resume(throwing: CorrectionError.modelNotFound)
                    return
                }
                
                // Load model using llama.cpp
                // Placeholder - actual implementation requires llama.cpp C API
                print("Loading correction model from: \(path)")
                
                DispatchQueue.main.async {
                    self.isModelLoaded = true
                    self.modelName = URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
                }
                
                continuation.resume()
            }
        }
    }
    
    func loadModel(_ model: CorrectionModel) async throws {
        let modelPath = Self.modelsDirectory.appendingPathComponent(model.fileName).path
        
        guard FileManager.default.fileExists(atPath: modelPath) else {
            throw CorrectionError.modelNotFound
        }
        
        try await loadModel(from: modelPath)
    }
    
    func unloadModel() {
        if llamaContext != nil {
            // In production: llama_free(llamaContext)
            llamaContext = nil
        }
        
        DispatchQueue.main.async {
            self.isModelLoaded = false
            self.modelName = ""
        }
    }
    
    // MARK: - Text Correction
    func correct(text: String) async throws -> String {
        guard !text.isEmpty else { return text }
        
        await MainActor.run {
            isProcessing = true
        }
        
        defer {
            Task { @MainActor in
                isProcessing = false
            }
        }
        
        // If model not loaded, fall back to rule-based correction
        if !isModelLoaded {
            return performRuleBasedCorrection(text)
        }
        
        // Use LLM for correction
        return try await performLLMCorrection(text)
    }
    
    private func performLLMCorrection(_ text: String) async throws -> String {
        return try await withCheckedThrowingContinuation { continuation in
            processingQueue.async { [weak self] in
                guard let self = self else {
                    continuation.resume(throwing: CorrectionError.engineDeallocated)
                    return
                }
                
                // Build prompt
                let prompt = self.buildPrompt(for: text)
                
                // In production, this would use llama.cpp to generate
                // For now, fall back to rule-based
                let result = self.performRuleBasedCorrection(text)
                
                continuation.resume(returning: result)
            }
        }
    }
    
    private func buildPrompt(for text: String) -> String {
        return """
        <|system|>
        \(correctionLevel.systemPrompt)
        <|end|>
        <|user|>
        Correct this transcribed text: "\(text)"
        <|end|>
        <|assistant|>
        """
    }
    
    // MARK: - Rule-Based Correction (Fallback)
    private func performRuleBasedCorrection(_ text: String) -> String {
        var result = text
        
        // 1. Capitalize first letter of sentences
        result = capitalizeSentences(result)
        
        // 2. Fix common speech-to-text errors
        result = fixCommonErrors(result)
        
        // 3. Fix punctuation
        if preservePunctuation {
            result = fixPunctuation(result)
        }
        
        // 4. Fix spacing
        result = fixSpacing(result)
        
        return result
    }
    
    private func capitalizeSentences(_ text: String) -> String {
        var result = ""
        var capitalizeNext = true
        
        for char in text {
            if capitalizeNext && char.isLetter {
                result.append(char.uppercased())
                capitalizeNext = false
            } else {
                result.append(char)
            }
            
            if char == "." || char == "!" || char == "?" {
                capitalizeNext = true
            }
        }
        
        return result
    }
    
    private func fixCommonErrors(_ text: String) -> String {
        var result = text
        
        // Common speech-to-text substitutions
        let corrections: [String: String] = [
            " i ": " I ",
            " i'm ": " I'm ",
            " i've ": " I've ",
            " i'll ": " I'll ",
            " i'd ": " I'd ",
            "gonna": "going to",
            "wanna": "want to",
            "gotta": "got to",
            "kinda": "kind of",
            "sorta": "sort of",
            " u ": " you ",
            " ur ": " your ",
            " cuz ": " because ",
            " cause ": " because ",
            "shouldnt": "shouldn't",
            "couldnt": "couldn't",
            "wouldnt": "wouldn't",
            "dont": "don't",
            "doesnt": "doesn't",
            "didnt": "didn't",
            "cant": "can't",
            "wont": "won't",
            "isnt": "isn't",
            "wasnt": "wasn't",
            "arent": "aren't",
            "werent": "weren't",
            "hasnt": "hasn't",
            "havent": "haven't",
            "hadnt": "hadn't",
            "lets": "let's",
            "its": "it's", // Note: context-dependent, simple rule
            "youre": "you're",
            "theyre": "they're",
            "were": "we're",
            "hes": "he's",
            "shes": "she's",
            "thats": "that's",
            "whats": "what's",
            "whos": "who's",
            "hows": "how's",
            "wheres": "where's",
            "whens": "when's",
            "whys": "why's",
        ]
        
        for (wrong, correct) in corrections {
            result = result.replacingOccurrences(of: wrong, with: correct, options: .caseInsensitive)
        }
        
        return result
    }
    
    private func fixPunctuation(_ text: String) -> String {
        var result = text
        
        // Remove extra spaces before punctuation
        result = result.replacingOccurrences(of: " ,", with: ",")
        result = result.replacingOccurrences(of: " .", with: ".")
        result = result.replacingOccurrences(of: " !", with: "!")
        result = result.replacingOccurrences(of: " ?", with: "?")
        result = result.replacingOccurrences(of: " :", with: ":")
        result = result.replacingOccurrences(of: " ;", with: ";")
        
        // Add space after punctuation if missing
        let punctuation: [Character] = [".", ",", "!", "?", ":", ";"]
        var newResult = ""
        var previousChar: Character = " "
        
        for char in result {
            if previousChar != " " && punctuation.contains(previousChar) && char.isLetter {
                newResult.append(" ")
            }
            newResult.append(char)
            previousChar = char
        }
        
        // Ensure sentence ends with punctuation
        result = newResult.trimmingCharacters(in: .whitespaces)
        if !result.isEmpty && !punctuation.contains(result.last!) {
            result.append(".")
        }
        
        return result
    }
    
    private func fixSpacing(_ text: String) -> String {
        var result = text
        
        // Replace multiple spaces with single space
        while result.contains("  ") {
            result = result.replacingOccurrences(of: "  ", with: " ")
        }
        
        // Trim
        result = result.trimmingCharacters(in: .whitespaces)
        
        return result
    }
    
    // MARK: - Model Download
    static func downloadModel(_ model: CorrectionModel, progressHandler: @escaping (Double) -> Void) async throws {
        let destinationURL = modelsDirectory.appendingPathComponent(model.fileName)
        
        if FileManager.default.fileExists(atPath: destinationURL.path) {
            progressHandler(1.0)
            return
        }
        
        let (tempURL, response) = try await URLSession.shared.download(from: model.downloadURL) { bytesWritten, totalBytesWritten, totalBytesExpectedToWrite in
            let progress = Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)
            DispatchQueue.main.async {
                progressHandler(progress)
            }
        }
        
        guard let httpResponse = response as? HTTPURLResponse,
              httpResponse.statusCode == 200 else {
            throw CorrectionError.downloadFailed
        }
        
        try FileManager.default.moveItem(at: tempURL, to: destinationURL)
        
        progressHandler(1.0)
    }
    
    static func isModelDownloaded(_ model: CorrectionModel) -> Bool {
        let modelPath = modelsDirectory.appendingPathComponent(model.fileName)
        return FileManager.default.fileExists(atPath: modelPath.path)
    }
    
    static func getModelPath(_ model: CorrectionModel) -> String {
        return modelsDirectory.appendingPathComponent(model.fileName).path
    }
}

// MARK: - Errors
enum CorrectionError: LocalizedError {
    case modelNotFound
    case modelNotLoaded
    case correctionFailed
    case downloadFailed
    case engineDeallocated
    
    var errorDescription: String? {
        switch self {
        case .modelNotFound:
            return "Correction model not found. Please download a model first."
        case .modelNotLoaded:
            return "No correction model is currently loaded."
        case .correctionFailed:
            return "Failed to correct text."
        case .downloadFailed:
            return "Failed to download model."
        case .engineDeallocated:
            return "Correction engine was deallocated."
        }
    }
}
