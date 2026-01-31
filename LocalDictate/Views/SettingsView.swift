//
//  SettingsView.swift
//  LocalDictate
//
//  Settings and preferences interface
//

import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var dictationState: DictationState
    @EnvironmentObject var hotkeyManager: HotkeyManager
    @StateObject private var modelManager = ModelManager.shared
    
    @State private var selectedTab = 0
    
    var body: some View {
        TabView(selection: $selectedTab) {
            GeneralSettingsView()
                .tabItem {
                    Label("General", systemImage: "gear")
                }
                .tag(0)
            
            HotkeySettingsView()
                .environmentObject(hotkeyManager)
                .tabItem {
                    Label("Hotkeys", systemImage: "keyboard")
                }
                .tag(1)
            
            ModelsSettingsView()
                .environmentObject(modelManager)
                .tabItem {
                    Label("Models", systemImage: "brain")
                }
                .tag(2)
            
            TextCorrectionSettingsView()
                .tabItem {
                    Label("Correction", systemImage: "textformat.abc")
                }
                .tag(3)
            
            StatisticsView()
                .environmentObject(dictationState)
                .tabItem {
                    Label("Statistics", systemImage: "chart.bar")
                }
                .tag(4)
            
            AboutView()
                .tabItem {
                    Label("About", systemImage: "info.circle")
                }
                .tag(5)
        }
        .frame(width: 550, height: 450)
    }
}

// MARK: - General Settings
struct GeneralSettingsView: View {
    @AppStorage("launchAtLogin") private var launchAtLogin = false
    @AppStorage("showMenuBarIcon") private var showMenuBarIcon = true
    @AppStorage("playSoundOnComplete") private var playSoundOnComplete = true
    @AppStorage("showNotifications") private var showNotifications = true
    @AppStorage("injectionMethod") private var injectionMethodRaw = "automatic"
    
    var body: some View {
        Form {
            Section("Startup") {
                Toggle("Launch at Login", isOn: $launchAtLogin)
                Toggle("Show Menu Bar Icon", isOn: $showMenuBarIcon)
            }
            
            Section("Feedback") {
                Toggle("Play Sound on Completion", isOn: $playSoundOnComplete)
                Toggle("Show Notifications", isOn: $showNotifications)
            }
            
            Section("Text Injection") {
                Picker("Injection Method", selection: $injectionMethodRaw) {
                    ForEach(TextInjector.InjectionMethod.allCases, id: \.rawValue) { method in
                        Text(method.rawValue).tag(method.rawValue)
                    }
                }
                
                Text(injectionMethodDescription)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Section("Permissions") {
                PermissionRow(
                    title: "Accessibility",
                    description: "Required for text injection",
                    isGranted: AXIsProcessTrusted()
                ) {
                    openAccessibilitySettings()
                }
                
                PermissionRow(
                    title: "Microphone",
                    description: "Required for speech recognition",
                    isGranted: true // Check actual status
                ) {
                    openMicrophoneSettings()
                }
            }
        }
        .formStyle(.grouped)
        .padding()
    }
    
    private var injectionMethodDescription: String {
        TextInjector.InjectionMethod(rawValue: injectionMethodRaw)?.description ?? ""
    }
    
    private func openAccessibilitySettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
        NSWorkspace.shared.open(url)
    }
    
    private func openMicrophoneSettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone")!
        NSWorkspace.shared.open(url)
    }
}

struct PermissionRow: View {
    let title: String
    let description: String
    let isGranted: Bool
    let action: () -> Void
    
    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(title)
                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            if isGranted {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundColor(.green)
            } else {
                Button("Grant") {
                    action()
                }
            }
        }
    }
}

// MARK: - Hotkey Settings
struct HotkeySettingsView: View {
    @EnvironmentObject var hotkeyManager: HotkeyManager
    @State private var isRecording = false
    @State private var selectedModifiers: Set<ModifierKey> = [.option, .command]
    
    var body: some View {
        Form {
            Section("Push-to-Dictate Hotkey") {
                HStack {
                    Text("Current Hotkey:")
                    Spacer()
                    Text(hotkeyManager.currentHotkey.displayString)
                        .foregroundColor(.accentColor)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.accentColor.opacity(0.1))
                        .cornerRadius(6)
                }
                
                HStack {
                    Button(isRecording ? "Press your hotkey..." : "Record New Hotkey") {
                        isRecording.toggle()
                    }
                    .disabled(isRecording)
                    
                    if isRecording {
                        Button("Cancel") {
                            isRecording = false
                        }
                    }
                }
                
                Text("Hold the hotkey to dictate, release to process and insert text.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Section("Modifier Keys") {
                ForEach(ModifierKey.allCases, id: \.self) { modifier in
                    Toggle(isOn: Binding(
                        get: { selectedModifiers.contains(modifier) },
                        set: { isOn in
                            if isOn {
                                selectedModifiers.insert(modifier)
                            } else {
                                selectedModifiers.remove(modifier)
                            }
                        }
                    )) {
                        HStack {
                            Text(modifier.symbol)
                                .font(.title2)
                                .frame(width: 30)
                            Text(modifier.rawValue.capitalized)
                        }
                    }
                }
            }
            
            Section("Presets") {
                Button("Fn + Option + Command (Default)") {
                    applyPreset(modifiers: [.function, .option, .command])
                }
                
                Button("Option + Space") {
                    applyPreset(modifiers: [.option], keyCode: 49)
                }
                
                Button("Control + Option + Space") {
                    applyPreset(modifiers: [.control, .option], keyCode: 49)
                }
            }
        }
        .formStyle(.grouped)
        .padding()
    }
    
    private func applyPreset(modifiers: Set<ModifierKey>, keyCode: UInt16 = 63) {
        let config = HotkeyConfiguration(keyCode: keyCode, modifiers: modifiers)
        hotkeyManager.setHotkey(config)
    }
}

// MARK: - Models Settings
struct ModelsSettingsView: View {
    @EnvironmentObject var modelManager: ModelManager
    
    var body: some View {
        Form {
            Section("Speech Recognition (Whisper)") {
                Picker("Model", selection: $modelManager.selectedWhisperModel) {
                    ForEach(WhisperEngine.WhisperModel.allCases, id: \.self) { model in
                        Text(model.displayName).tag(model)
                    }
                }
                
                HStack {
                    if WhisperEngine.isModelDownloaded(modelManager.selectedWhisperModel) {
                        Label("Downloaded", systemImage: "checkmark.circle.fill")
                            .foregroundColor(.green)
                    } else {
                        if modelManager.isDownloadingWhisper {
                            ProgressView(value: modelManager.whisperDownloadProgress)
                                .progressViewStyle(.linear)
                            Text("\(Int(modelManager.whisperDownloadProgress * 100))%")
                        } else {
                            Button("Download") {
                                Task {
                                    try? await modelManager.downloadWhisperModel()
                                }
                            }
                        }
                    }
                }
            }
            
            Section("Text Correction (LLM)") {
                Picker("Model", selection: $modelManager.selectedCorrectorModel) {
                    ForEach(TextCorrector.CorrectionModel.allCases, id: \.self) { model in
                        Text(model.displayName).tag(model)
                    }
                }
                
                HStack {
                    if TextCorrector.isModelDownloaded(modelManager.selectedCorrectorModel) {
                        Label("Downloaded", systemImage: "checkmark.circle.fill")
                            .foregroundColor(.green)
                    } else {
                        if modelManager.isDownloadingCorrector {
                            ProgressView(value: modelManager.correctorDownloadProgress)
                                .progressViewStyle(.linear)
                            Text("\(Int(modelManager.correctorDownloadProgress * 100))%")
                        } else {
                            Button("Download") {
                                Task {
                                    try? await modelManager.downloadCorrectorModel()
                                }
                            }
                        }
                    }
                }
                
                Text("Without an LLM model, rule-based correction will be used.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Section("Storage") {
                HStack {
                    Text("Used Storage:")
                    Spacer()
                    Text(modelManager.formatBytes(modelManager.getStorageUsed()))
                        .foregroundColor(.secondary)
                }
                
                Button("Delete All Models", role: .destructive) {
                    try? modelManager.deleteAllModels()
                }
            }
        }
        .formStyle(.grouped)
        .padding()
    }
}

// MARK: - Text Correction Settings
struct TextCorrectionSettingsView: View {
    @AppStorage("correctionLevel") private var correctionLevel = "Balanced"
    @AppStorage("preservePunctuation") private var preservePunctuation = true
    @AppStorage("autoCapitalize") private var autoCapitalize = true
    @AppStorage("fixContractions") private var fixContractions = true
    @AppStorage("removeFillers") private var removeFillers = true
    
    var body: some View {
        Form {
            Section("Correction Level") {
                Picker("Level", selection: $correctionLevel) {
                    ForEach(TextCorrector.CorrectionLevel.allCases, id: \.rawValue) { level in
                        Text(level.rawValue).tag(level.rawValue)
                    }
                }
                .pickerStyle(.segmented)
                
                Text(correctionLevelDescription)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Section("Options") {
                Toggle("Preserve Punctuation", isOn: $preservePunctuation)
                Toggle("Auto-Capitalize Sentences", isOn: $autoCapitalize)
                Toggle("Fix Contractions (dont → don't)", isOn: $fixContractions)
                Toggle("Remove Filler Words (um, uh, like)", isOn: $removeFillers)
            }
            
            Section("Custom Replacements") {
                Text("Coming soon: Define custom text replacements and shortcuts")
                    .foregroundColor(.secondary)
            }
        }
        .formStyle(.grouped)
        .padding()
    }
    
    private var correctionLevelDescription: String {
        switch correctionLevel {
        case "Minimal":
            return "Only fix obvious errors, preserve original style"
        case "Balanced":
            return "Fix errors and improve grammar while keeping your voice"
        case "Aggressive":
            return "Full polish with professional formatting"
        default:
            return ""
        }
    }
}

// MARK: - Statistics View
struct StatisticsView: View {
    @EnvironmentObject var dictationState: DictationState
    
    var body: some View {
        Form {
            Section("All Time") {
                StatRow(label: "Total Dictations", value: "\(dictationState.totalDictations)")
                StatRow(label: "Total Characters", value: "\(dictationState.totalCharactersDictated)")
                StatRow(label: "Characters/Minute", value: String(format: "%.1f", dictationState.charactersPerMinute))
                StatRow(label: "Avg Processing Time", value: dictationState.formattedAverageProcessingTime)
            }
            
            Section("This Session") {
                StatRow(label: "Dictations", value: "\(dictationState.sessionDictations)")
                StatRow(label: "Characters", value: "\(dictationState.sessionCharacters)")
            }
            
            Section("Last Dictation") {
                if !dictationState.lastRawText.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Raw:")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Text(dictationState.lastRawText)
                            .font(.system(.body, design: .monospaced))
                        
                        Divider()
                        
                        Text("Corrected:")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Text(dictationState.lastCorrectedText)
                            .font(.system(.body, design: .monospaced))
                    }
                } else {
                    Text("No dictation yet")
                        .foregroundColor(.secondary)
                }
            }
            
            Section {
                Button("Reset Statistics", role: .destructive) {
                    dictationState.resetStatistics()
                }
            }
        }
        .formStyle(.grouped)
        .padding()
    }
}

struct StatRow: View {
    let label: String
    let value: String
    
    var body: some View {
        HStack {
            Text(label)
            Spacer()
            Text(value)
                .foregroundColor(.secondary)
        }
    }
}

// MARK: - About View
struct AboutView: View {
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "waveform.circle.fill")
                .font(.system(size: 80))
                .foregroundColor(.accentColor)
            
            Text("LocalDictate")
                .font(.largeTitle)
                .fontWeight(.bold)
            
            Text("Version 1.0.0")
                .foregroundColor(.secondary)
            
            Text("100% local voice dictation with AI-powered text correction")
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
            
            Divider()
                .padding(.horizontal, 40)
            
            VStack(spacing: 8) {
                Text("Powered by:")
                    .font(.headline)
                
                HStack(spacing: 20) {
                    Link("Whisper.cpp", destination: URL(string: "https://github.com/ggerganov/whisper.cpp")!)
                    Link("llama.cpp", destination: URL(string: "https://github.com/ggerganov/llama.cpp")!)
                }
            }
            
            Spacer()
            
            HStack(spacing: 20) {
                Button("GitHub") {
                    NSWorkspace.shared.open(URL(string: "https://github.com/yourusername/LocalDictate")!)
                }
                
                Button("Report Issue") {
                    NSWorkspace.shared.open(URL(string: "https://github.com/yourusername/LocalDictate/issues")!)
                }
            }
            
            Text("© 2026 LocalDictate. Open Source under MIT License.")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Preview
#Preview {
    SettingsView()
        .environmentObject(DictationState())
        .environmentObject(HotkeyManager())
}
