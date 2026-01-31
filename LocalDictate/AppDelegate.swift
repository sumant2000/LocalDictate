//
//  AppDelegate.swift
//  LocalDictate
//
//  Main application delegate managing the menu bar and core services
//

import SwiftUI
import AppKit

class AppDelegate: NSObject, NSApplicationDelegate, ObservableObject {
    // MARK: - Properties
    var statusItem: NSStatusItem?
    var popover: NSPopover?
    
    let dictationState = DictationState()
    let hotkeyManager = HotkeyManager()
    let nativeSpeechRecognizer = NativeSpeechRecognizer()  // Uses Apple's built-in speech recognition
    let textCorrector = TextCorrector()
    let textInjector = TextInjector()
    let audioRecorder = AudioRecorder()
    let modelManager = ModelManager()
    
    private var menuBarController: MenuBarController?
    private var controlWindow: NSWindow?
    
    // Track the app that was focused before LocalDictate became frontmost
    // This gets updated continuously whenever another app becomes frontmost
    private var lastExternalApp: NSRunningApplication?
    private var workspaceObserver: NSObjectProtocol?
    
    // MARK: - Application Lifecycle
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Initialize menu bar
        setupMenuBar()
        
        // Initialize hotkey listener
        setupHotkeyListener()
        
        // Setup notification observers for dictation control from UI
        setupNotificationObservers()
        
        // Show control window
        showControlWindow()
        
        // Start tracking frontmost app changes
        setupAppTracker()
        
        // Load AI models
        Task {
            await loadModels()
        }
        
        // Request necessary permissions
        requestPermissions()
        
        print("LocalDictate started successfully")
    }
    
    func applicationWillTerminate(_ notification: Notification) {
        hotkeyManager.stopListening()
        audioRecorder.stopRecording()
        if let observer = workspaceObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
        }
    }
    
    // MARK: - Setup Methods
    private func setupAppTracker() {
        // Observe when apps become frontmost
        workspaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let self = self else { return }
            guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
            
            // Only track if it's NOT our app
            if app.bundleIdentifier != Bundle.main.bundleIdentifier {
                self.lastExternalApp = app
                print("📱 Tracked external app: \(app.localizedName ?? "unknown")")
            }
        }
        
        // Also capture current frontmost app if it's not us
        if let currentApp = NSWorkspace.shared.frontmostApplication,
           currentApp.bundleIdentifier != Bundle.main.bundleIdentifier {
            lastExternalApp = currentApp
            print("📱 Initial external app: \(currentApp.localizedName ?? "unknown")")
        }
    }
    
    private func setupMenuBar() {
        menuBarController = MenuBarController(
            dictationState: dictationState,
            onSettingsClick: { [weak self] in
                self?.openSettings()
            },
            onQuitClick: {
                NSApplication.shared.terminate(nil)
            }
        )
    }
    
    private func setupHotkeyListener() {
        hotkeyManager.onHotkeyPressed = { [weak self] in
            self?.startDictation()
        }
        
        hotkeyManager.onHotkeyReleased = { [weak self] in
            self?.stopDictation()
        }
        
        hotkeyManager.startListening()
    }
    
    private func loadModels() async {
        await MainActor.run {
            dictationState.statusMessage = "Initializing..."
        }
        
        // Using Apple's native speech recognition - no model download needed!
        // Just wait for authorization
        try? await Task.sleep(nanoseconds: 500_000_000) // Small delay for speech auth
        
        await MainActor.run {
            dictationState.isReady = true
            dictationState.statusMessage = "Ready (Native Speech)"
        }
    }
    
    private func requestPermissions() {
        // Request microphone access
        audioRecorder.requestMicrophonePermission { [weak self] granted in
            if !granted {
                DispatchQueue.main.async {
                    self?.dictationState.statusMessage = "Microphone access denied"
                }
            }
        }
        
        // Request accessibility access for text injection
        textInjector.requestAccessibilityPermission()
    }
    
    // MARK: - Dictation Control
    private func startDictation() {
        // lastExternalApp is already being tracked continuously
        // It will contain the last app that was focused before LocalDictate
        print("📱 Will inject into: \(lastExternalApp?.localizedName ?? "unknown")")
        
        DispatchQueue.main.async { [weak self] in
            self?.dictationState.isDictating = true
            self?.dictationState.statusMessage = "Listening..."
        }
        
        audioRecorder.startRecording()
    }
    
    private func stopDictation() {
        guard dictationState.isDictating else { return }
        
        DispatchQueue.main.async { [weak self] in
            self?.dictationState.isDictating = false
            self?.dictationState.statusMessage = "Processing..."
        }
        
        audioRecorder.stopRecording()
        
        Task {
            await processDictation()
        }
    }
    
    private func processDictation() async {
        do {
            // Get recorded audio samples
            let samples = audioRecorder.getRecordedSamples()
            
            print("🎤 Got \(samples.count) audio samples")
            
            guard !samples.isEmpty else {
                await updateStatus("No audio recorded")
                print("❌ No audio samples recorded")
                return
            }
            
            // Transcribe with Apple's native speech recognition (NO MODEL NEEDED!)
            await updateStatus("Transcribing...")
            print("🔄 Starting transcription...")
            let rawText = try await nativeSpeechRecognizer.transcribe(samples: samples, sampleRate: 16000)
            
            print("📝 Raw transcription: \"\(rawText)\"")
            
            guard !rawText.isEmpty else {
                await updateStatus("No speech detected")
                print("❌ No speech detected in audio")
                return
            }
            
            // Store raw text for display
            await MainActor.run {
                dictationState.lastRawText = rawText
            }
            
            // Apply basic text corrections (rule-based, no LLM needed)
            await updateStatus("Correcting text...")
            let correctedText = try await textCorrector.correct(text: rawText)
            
            print("✏️ Corrected text: \"\(correctedText)\"")
            
            await MainActor.run {
                dictationState.lastCorrectedText = correctedText
            }
            
            // Restore focus to the last external app before injecting text
            await updateStatus("Injecting text...")
            if let targetApp = lastExternalApp {
                print("🔄 Restoring focus to: \(targetApp.localizedName ?? "unknown")")
                await MainActor.run {
                    targetApp.activate(options: .activateIgnoringOtherApps)
                }
                // Give the app time to become frontmost and focus the text field
                try await Task.sleep(nanoseconds: 300_000_000) // 300ms
            } else {
                print("⚠️ No target app to inject into")
            }
            
            try await textInjector.injectText(correctedText)
            
            await updateStatus("Ready (Native Speech)")
            
            // Update statistics
            await MainActor.run {
                dictationState.totalCharactersDictated += correctedText.count
                dictationState.totalDictations += 1
            }
            
            print("✅ Dictation complete: \"\(correctedText)\"")
            
        } catch {
            print("❌ Dictation error: \(error)")
            await updateStatus("Error: \(error.localizedDescription)")
        }
    }
    
    private func updateStatus(_ message: String) async {
        await MainActor.run {
            dictationState.statusMessage = message
        }
    }
    
    // MARK: - Actions
    private func openSettings() {
        NSApp.activate(ignoringOtherApps: true)
        if #available(macOS 14.0, *) {
            if let settingsItem = NSApp.mainMenu?.items.first?.submenu?.items.first(where: { $0.title == "Settings…" }) {
                _ = settingsItem.target?.perform(settingsItem.action, with: settingsItem)
            }
        } else {
            NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
        }
    }
    
    private func setupNotificationObservers() {
        NotificationCenter.default.addObserver(
            forName: .startDictation,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.startDictation()
        }
        
        NotificationCenter.default.addObserver(
            forName: .stopDictation,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.stopDictation()
        }
    }
    
    private func showControlWindow() {
        let contentView = ControlWindow()
            .environmentObject(dictationState)
            .environmentObject(hotkeyManager)
        
        let hostingController = NSHostingController(rootView: contentView)
        
        controlWindow = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 300, height: 220),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        
        controlWindow?.title = "LocalDictate"
        controlWindow?.contentViewController = hostingController
        controlWindow?.isReleasedWhenClosed = false
        controlWindow?.center()
        controlWindow?.makeKeyAndOrderFront(nil)
        
        NSApp.activate(ignoringOtherApps: true)
    }
}
