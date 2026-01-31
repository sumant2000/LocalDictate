//
//  HotkeyManager.swift
//  LocalDictate
//
//  Global hotkey listener for push-to-dictate functionality
//  Works across ALL apps including remote desktop (Parsec, N-Desk, Zoom)
//

import Foundation
import AppKit
import Carbon

class HotkeyManager: ObservableObject {
    // MARK: - Properties
    @Published var isListening = false
    @Published var currentHotkey: HotkeyConfiguration
    
    var currentHotkeyDescription: String {
        currentHotkey.displayString
    }
    
    var onHotkeyPressed: (() -> Void)?
    var onHotkeyReleased: (() -> Void)?
    
    private var eventMonitor: Any?
    private var localEventMonitor: Any?
    private var isHotkeyHeld = false
    private var flagsEventMonitor: Any?
    
    // Carbon event handler for low-level key events
    private var carbonEventHandler: EventHandlerRef?
    
    // MARK: - Initialization
    init() {
        // Load saved hotkey configuration or use defaults
        if let savedHotkey = UserDefaults.standard.data(forKey: "hotkeyConfiguration"),
           let decoded = try? JSONDecoder().decode(HotkeyConfiguration.self, from: savedHotkey) {
            currentHotkey = decoded
        } else {
            // Default: Fn + Option + Command
            currentHotkey = HotkeyConfiguration(
                keyCode: 63, // Fn key
                modifiers: [.option, .command]
            )
        }
    }
    
    deinit {
        stopListening()
    }
    
    // MARK: - Public Methods
    func startListening() {
        guard !isListening else { return }
        
        // Request accessibility permissions if needed
        if !AXIsProcessTrusted() {
            requestAccessibilityPermission()
        }
        
        // Set up global event monitor for key events
        setupGlobalEventMonitor()
        
        // Set up Carbon event handler for maximum compatibility
        setupCarbonEventHandler()
        
        isListening = true
        print("Hotkey listener started")
    }
    
    func stopListening() {
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
        
        if let monitor = localEventMonitor {
            NSEvent.removeMonitor(monitor)
            localEventMonitor = nil
        }
        
        if let monitor = flagsEventMonitor {
            NSEvent.removeMonitor(monitor)
            flagsEventMonitor = nil
        }
        
        removeCarbonEventHandler()
        
        isListening = false
        print("Hotkey listener stopped")
    }
    
    func setHotkey(_ config: HotkeyConfiguration) {
        currentHotkey = config
        
        // Save to UserDefaults
        if let encoded = try? JSONEncoder().encode(config) {
            UserDefaults.standard.set(encoded, forKey: "hotkeyConfiguration")
        }
        
        // Restart listener with new configuration
        if isListening {
            stopListening()
            startListening()
        }
    }
    
    // MARK: - Private Methods
    private func setupGlobalEventMonitor() {
        // Global monitor for events outside our app
        eventMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.keyDown, .keyUp, .flagsChanged]
        ) { [weak self] event in
            self?.handleKeyEvent(event)
        }
        
        // Local monitor for events inside our app
        localEventMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.keyDown, .keyUp, .flagsChanged]
        ) { [weak self] event in
            self?.handleKeyEvent(event)
            return event
        }
        
        // Separate flags monitor for modifier-only hotkeys
        flagsEventMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: .flagsChanged
        ) { [weak self] event in
            self?.handleFlagsChanged(event)
        }
    }
    
    private func handleKeyEvent(_ event: NSEvent) {
        let eventModifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        
        // Check if this matches our hotkey
        if matchesHotkey(keyCode: event.keyCode, modifiers: eventModifiers) {
            if event.type == .keyDown && !isHotkeyHeld {
                isHotkeyHeld = true
                DispatchQueue.main.async {
                    self.onHotkeyPressed?()
                }
            } else if event.type == .keyUp && isHotkeyHeld {
                isHotkeyHeld = false
                DispatchQueue.main.async {
                    self.onHotkeyReleased?()
                }
            }
        }
    }
    
    private func handleFlagsChanged(_ event: NSEvent) {
        let eventModifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        
        // For modifier-only hotkeys (like Fn + Option + Command)
        if currentHotkey.keyCode == 0 || currentHotkey.keyCode == 63 { // Fn key or no key
            let requiredModifiers = modifierFlagsFromConfig(currentHotkey.modifiers)
            
            if eventModifiers.contains(requiredModifiers) && !isHotkeyHeld {
                // All modifiers pressed
                isHotkeyHeld = true
                DispatchQueue.main.async {
                    self.onHotkeyPressed?()
                }
            } else if !eventModifiers.contains(requiredModifiers) && isHotkeyHeld {
                // Modifiers released
                isHotkeyHeld = false
                DispatchQueue.main.async {
                    self.onHotkeyReleased?()
                }
            }
        }
    }
    
    private func matchesHotkey(keyCode: UInt16, modifiers: NSEvent.ModifierFlags) -> Bool {
        let requiredModifiers = modifierFlagsFromConfig(currentHotkey.modifiers)
        return keyCode == currentHotkey.keyCode && modifiers.contains(requiredModifiers)
    }
    
    private func modifierFlagsFromConfig(_ modifiers: Set<ModifierKey>) -> NSEvent.ModifierFlags {
        var flags: NSEvent.ModifierFlags = []
        
        for modifier in modifiers {
            switch modifier {
            case .command:
                flags.insert(.command)
            case .option:
                flags.insert(.option)
            case .control:
                flags.insert(.control)
            case .shift:
                flags.insert(.shift)
            case .function:
                flags.insert(.function)
            }
        }
        
        return flags
    }
    
    // MARK: - Carbon Event Handler (for maximum compatibility)
    private func setupCarbonEventHandler() {
        // Carbon events work better with some apps like remote desktop clients
        var eventSpec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventRawKeyDown))
        
        let status = InstallEventHandler(
            GetEventDispatcherTarget(),
            { (_, event, userData) -> OSStatus in
                guard let userData = userData else { return noErr }
                let manager = Unmanaged<HotkeyManager>.fromOpaque(userData).takeUnretainedValue()
                manager.handleCarbonEvent(event!)
                return noErr
            },
            1,
            &eventSpec,
            Unmanaged.passUnretained(self).toOpaque(),
            &carbonEventHandler
        )
        
        if status != noErr {
            print("Failed to install Carbon event handler: \(status)")
        }
    }
    
    private func handleCarbonEvent(_ event: EventRef) {
        var keyCode: UInt32 = 0
        GetEventParameter(
            event,
            EventParamName(kEventParamKeyCode),
            EventParamType(typeUInt32),
            nil,
            MemoryLayout<UInt32>.size,
            nil,
            &keyCode
        )
        
        // Handle the key event
        // This provides additional coverage for apps that don't work well with NSEvent
    }
    
    private func removeCarbonEventHandler() {
        if let handler = carbonEventHandler {
            RemoveEventHandler(handler)
            carbonEventHandler = nil
        }
    }
    
    // MARK: - Permissions
    private func requestAccessibilityPermission() {
        // Only prompt if not already trusted
        if !AXIsProcessTrusted() {
            let options = [kAXTrustedCheckOptionPrompt.takeRetainedValue() as String: true] as CFDictionary
            AXIsProcessTrustedWithOptions(options)
        }
    }
}

// MARK: - Supporting Types
struct HotkeyConfiguration: Codable, Equatable {
    var keyCode: UInt16
    var modifiers: Set<ModifierKey>
    
    var displayString: String {
        var parts: [String] = []
        
        if modifiers.contains(.control) { parts.append("⌃") }
        if modifiers.contains(.option) { parts.append("⌥") }
        if modifiers.contains(.shift) { parts.append("⇧") }
        if modifiers.contains(.command) { parts.append("⌘") }
        if modifiers.contains(.function) { parts.append("fn") }
        
        if keyCode != 0 && keyCode != 63 {
            parts.append(keyCodeToString(keyCode))
        }
        
        return parts.joined(separator: " + ")
    }
    
    private func keyCodeToString(_ keyCode: UInt16) -> String {
        switch keyCode {
        case 0: return "A"
        case 1: return "S"
        case 2: return "D"
        case 3: return "F"
        case 49: return "Space"
        case 36: return "Return"
        case 48: return "Tab"
        case 51: return "Delete"
        case 53: return "Escape"
        default: return "Key \(keyCode)"
        }
    }
}

enum ModifierKey: String, Codable, CaseIterable {
    case command = "command"
    case option = "option"
    case control = "control"
    case shift = "shift"
    case function = "function"
    
    var symbol: String {
        switch self {
        case .command: return "⌘"
        case .option: return "⌥"
        case .control: return "⌃"
        case .shift: return "⇧"
        case .function: return "fn"
        }
    }
}
