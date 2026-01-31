//
//  MenuBarController.swift
//  LocalDictate
//
//  Manages the menu bar status item and popup menu
//

import SwiftUI
import AppKit

class MenuBarController: NSObject, ObservableObject {
    // MARK: - Properties
    private var statusItem: NSStatusItem?
    private var menu: NSMenu?
    private var dictationState: DictationState
    private var statusMenuItem: NSMenuItem?
    private var stateObservation: NSKeyValueObservation?
    
    private var onSettingsClick: () -> Void
    private var onQuitClick: () -> Void
    
    // MARK: - Initialization
    init(dictationState: DictationState,
         onSettingsClick: @escaping () -> Void,
         onQuitClick: @escaping () -> Void) {
        self.dictationState = dictationState
        self.onSettingsClick = onSettingsClick
        self.onQuitClick = onQuitClick
        super.init()
        
        setupStatusItem()
        setupMenu()
        observeDictationState()
    }
    
    // MARK: - Setup
    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        
        if let button = statusItem?.button {
            updateStatusButton(button, isDictating: false)
        }
        
        statusItem?.button?.action = #selector(statusItemClicked)
        statusItem?.button?.target = self
        statusItem?.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }
    
    private func setupMenu() {
        menu = NSMenu()
        
        // Status indicator
        statusMenuItem = NSMenuItem(title: "Status: Ready", action: nil, keyEquivalent: "")
        statusMenuItem?.isEnabled = false
        menu?.addItem(statusMenuItem!)
        
        menu?.addItem(NSMenuItem.separator())
        
        // Statistics section
        let statsItem = NSMenuItem(title: "Statistics", action: nil, keyEquivalent: "")
        statsItem.isEnabled = false
        menu?.addItem(statsItem)
        
        menu?.addItem(NSMenuItem.separator())
        
        // Settings
        let settingsItem = NSMenuItem(title: "Settings...", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu?.addItem(settingsItem)
        
        // Check for updates
        let updateItem = NSMenuItem(title: "Check for Updates...", action: #selector(checkUpdates), keyEquivalent: "")
        updateItem.target = self
        menu?.addItem(updateItem)
        
        menu?.addItem(NSMenuItem.separator())
        
        // Download Models
        let modelsItem = NSMenuItem(title: "Download AI Models...", action: #selector(downloadModels), keyEquivalent: "")
        modelsItem.target = self
        menu?.addItem(modelsItem)
        
        menu?.addItem(NSMenuItem.separator())
        
        // Quit
        let quitItem = NSMenuItem(title: "Quit LocalDictate", action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self
        menu?.addItem(quitItem)
    }
    
    private func observeDictationState() {
        // Observe dictation state changes
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(dictationStateChanged),
            name: .dictationStateChanged,
            object: nil
        )
    }
    
    // MARK: - UI Updates
    private func updateStatusButton(_ button: NSStatusBarButton, isDictating: Bool) {
        if isDictating {
            // Red recording indicator
            let config = NSImage.SymbolConfiguration(pointSize: 16, weight: .medium)
            let image = NSImage(systemSymbolName: "mic.fill", accessibilityDescription: "Dictating")?.withSymbolConfiguration(config)
            button.image = image
            button.contentTintColor = .systemRed
            button.title = ""
        } else {
            // Green ready indicator
            let config = NSImage.SymbolConfiguration(pointSize: 16, weight: .medium)
            let image = NSImage(systemSymbolName: "mic", accessibilityDescription: "Ready")?.withSymbolConfiguration(config)
            button.image = image
            button.contentTintColor = .systemGreen
            button.title = ""
        }
    }
    
    // MARK: - Actions
    @objc private func statusItemClicked(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else { return }
        
        if event.type == .rightMouseUp {
            // Right click - show menu
            statusItem?.menu = menu
            statusItem?.button?.performClick(nil)
            statusItem?.menu = nil
        } else {
            // Left click - show menu (or toggle dictation)
            statusItem?.menu = menu
            statusItem?.button?.performClick(nil)
            statusItem?.menu = nil
        }
    }
    
    @objc private func dictationStateChanged() {
        DispatchQueue.main.async { [weak self] in
            guard let self = self, let button = self.statusItem?.button else { return }
            self.updateStatusButton(button, isDictating: self.dictationState.isDictating)
            self.statusMenuItem?.title = "Status: \(self.dictationState.statusMessage)"
        }
    }
    
    @objc private func openSettings() {
        onSettingsClick()
    }
    
    @objc private func checkUpdates() {
        // Open GitHub releases page or check for updates
        if let url = URL(string: "https://github.com/yourusername/LocalDictate/releases") {
            NSWorkspace.shared.open(url)
        }
    }
    
    @objc private func downloadModels() {
        // Open model download interface
        let alert = NSAlert()
        alert.messageText = "Download AI Models"
        alert.informativeText = "Would you like to download the recommended AI models?\n\n• Whisper Medium (1.5GB) - Speech Recognition\n• Phi-3 Mini (2.3GB) - Text Correction\n\nModels will be downloaded to ~/Library/Application Support/LocalDictate/Models"
        alert.addButton(withTitle: "Download")
        alert.addButton(withTitle: "Cancel")
        alert.alertStyle = .informational
        
        if alert.runModal() == .alertFirstButtonReturn {
            Task {
                await ModelManager.shared.downloadAllModels()
            }
        }
    }
    
    @objc private func quit() {
        onQuitClick()
    }
}

// MARK: - Notification Names
extension Notification.Name {
    static let dictationStateChanged = Notification.Name("dictationStateChanged")
}
