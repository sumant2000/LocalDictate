//
//  DictationState.swift
//  LocalDictate
//
//  Observable state for dictation status and statistics
//

import Foundation

class DictationState: ObservableObject {
    // MARK: - Status
    @Published var isDictating = false {
        didSet {
            NotificationCenter.default.post(name: .dictationStateChanged, object: nil)
        }
    }
    
    @Published var isProcessing = false {
        didSet {
            NotificationCenter.default.post(name: .dictationStateChanged, object: nil)
        }
    }
    
    @Published var isReady = false
    @Published var statusMessage = "Initializing..."
    
    // MARK: - Statistics
    @Published var totalCharactersDictated = 0
    @Published var totalDictations = 0
    @Published var totalTimeUsed: TimeInterval = 0
    @Published var averageProcessingTime: TimeInterval = 0
    
    // Session stats
    @Published var sessionCharacters = 0
    @Published var sessionDictations = 0
    @Published var sessionStartTime: Date?
    
    // MARK: - Last Dictation Info
    @Published var lastRawText = ""
    @Published var lastCorrectedText = ""
    @Published var lastProcessingTime: TimeInterval = 0
    
    // MARK: - Error State
    @Published var lastError: String?
    
    // MARK: - Persistence
    private let defaults = UserDefaults.standard
    
    init() {
        loadStatistics()
    }
    
    // MARK: - Statistics Management
    func recordDictation(rawText: String, correctedText: String, processingTime: TimeInterval) {
        lastRawText = rawText
        lastCorrectedText = correctedText
        lastProcessingTime = processingTime
        
        totalCharactersDictated += correctedText.count
        totalDictations += 1
        totalTimeUsed += processingTime
        
        sessionCharacters += correctedText.count
        sessionDictations += 1
        
        // Update average
        averageProcessingTime = totalTimeUsed / Double(totalDictations)
        
        saveStatistics()
    }
    
    func startSession() {
        sessionStartTime = Date()
        sessionCharacters = 0
        sessionDictations = 0
    }
    
    func endSession() {
        sessionStartTime = nil
    }
    
    // MARK: - Persistence
    private func loadStatistics() {
        totalCharactersDictated = defaults.integer(forKey: "totalCharactersDictated")
        totalDictations = defaults.integer(forKey: "totalDictations")
        totalTimeUsed = defaults.double(forKey: "totalTimeUsed")
        
        if totalDictations > 0 {
            averageProcessingTime = totalTimeUsed / Double(totalDictations)
        }
    }
    
    private func saveStatistics() {
        defaults.set(totalCharactersDictated, forKey: "totalCharactersDictated")
        defaults.set(totalDictations, forKey: "totalDictations")
        defaults.set(totalTimeUsed, forKey: "totalTimeUsed")
    }
    
    func resetStatistics() {
        totalCharactersDictated = 0
        totalDictations = 0
        totalTimeUsed = 0
        averageProcessingTime = 0
        
        saveStatistics()
    }
    
    // MARK: - Computed Properties
    var sessionDuration: TimeInterval {
        guard let startTime = sessionStartTime else { return 0 }
        return Date().timeIntervalSince(startTime)
    }
    
    var charactersPerMinute: Double {
        guard totalTimeUsed > 0 else { return 0 }
        return Double(totalCharactersDictated) / (totalTimeUsed / 60)
    }
    
    var formattedAverageProcessingTime: String {
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.second, .nanosecond]
        formatter.unitsStyle = .abbreviated
        
        if averageProcessingTime < 1 {
            return String(format: "%.0fms", averageProcessingTime * 1000)
        } else {
            return String(format: "%.1fs", averageProcessingTime)
        }
    }
}

// MARK: - Status Display
extension DictationState {
    var statusIcon: String {
        if isDictating {
            return "🔴"
        } else if isProcessing {
            return "⏳"
        } else if isReady {
            return "🟢"
        } else {
            return "⚪"
        }
    }
    
    var statusText: String {
        if isDictating {
            return "Listening..."
        } else if isProcessing {
            return "Processing..."
        } else if isReady {
            return "Ready"
        } else {
            return statusMessage
        }
    }
}
