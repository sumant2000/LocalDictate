//
//  TextInjector.swift
//  LocalDictate
//
//  Injects text into ANY focused text field across all applications
//  Works with browsers, editors, terminals, remote desktop apps (Parsec, N-Desk, Zoom), etc.
//

import Foundation
import AppKit
import ApplicationServices

class TextInjector: ObservableObject {
    // MARK: - Properties
    @Published var hasAccessibilityPermission = false
    @Published var injectionMethod: InjectionMethod = .automatic
    
    // MARK: - Injection Methods
    enum InjectionMethod: String, CaseIterable {
        case automatic = "Automatic"
        case accessibility = "Accessibility API"
        case clipboard = "Clipboard + Paste"
        case keyboardEvents = "Keyboard Events"
        
        var description: String {
            switch self {
            case .automatic:
                return "Automatically choose the best method for each app"
            case .accessibility:
                return "Uses macOS Accessibility API (most reliable)"
            case .clipboard:
                return "Copies to clipboard then pastes (works everywhere)"
            case .keyboardEvents:
                return "Simulates keyboard typing (for remote desktop)"
            }
        }
    }
    
    // MARK: - Initialization
    init() {
        checkAccessibilityPermission()
    }
    
    // MARK: - Permissions
    func requestAccessibilityPermission() {
        // Only prompt if not already trusted
        if !AXIsProcessTrusted() {
            let options = [kAXTrustedCheckOptionPrompt.takeRetainedValue() as String: true] as CFDictionary
            AXIsProcessTrustedWithOptions(options)
        }
        checkAccessibilityPermission()
    }
    
    func checkAccessibilityPermission() {
        hasAccessibilityPermission = AXIsProcessTrusted()
    }
    
    // MARK: - Text Injection
    func injectText(_ text: String) async throws {
        guard !text.isEmpty else { return }
        
        // Refresh permission status
        checkAccessibilityPermission()
        
        switch injectionMethod {
        case .automatic:
            try await injectAutomatic(text)
        case .accessibility:
            try await injectViaAccessibility(text)
        case .clipboard:
            try await injectViaClipboard(text)
        case .keyboardEvents:
            try await injectViaKeyboardEvents(text)
        }
    }
    
    // MARK: - Automatic Injection
    private func injectAutomatic(_ text: String) async throws {
        // Get the frontmost app to determine best method
        guard let frontApp = NSWorkspace.shared.frontmostApplication else {
            print("❌ No frontmost application found!")
            throw InjectionError.noFocusedApp
        }
        
        let bundleIdentifier = frontApp.bundleIdentifier ?? ""
        let appName = frontApp.localizedName ?? "Unknown"
        print("🎯 Target app: \(appName) (\(bundleIdentifier))")
        
        // Remote desktop apps need keyboard events
        let remoteDesktopApps = [
            "com.parsec.www",           // Parsec
            "com.ndesk.ndesk",          // N-Desk
            "us.zoom.xos",              // Zoom
            "com.microsoft.rdc.macos",  // Microsoft Remote Desktop
            "com.teamviewer.TeamViewer", // TeamViewer
            "com.anydesk.anydesk",      // AnyDesk
            "com.citrix.XenAppViewer",  // Citrix
            "net.nomachine.nxplayer",   // NoMachine
        ]
        
        if remoteDesktopApps.contains(where: { bundleIdentifier.contains($0) }) {
            print("🎮 Using keyboard events for remote desktop app")
            try await injectViaKeyboardEvents(text)
            return
        }
        
        // For most apps, clipboard + paste is most reliable
        // Accessibility API often fails with web apps like WhatsApp Web, Chrome, etc.
        print("📋 Using clipboard injection method")
        try await injectViaClipboard(text)
    }
    
    // MARK: - Accessibility API Injection
    private func injectViaAccessibility(_ text: String) async throws {
        guard hasAccessibilityPermission else {
            throw InjectionError.noAccessibilityPermission
        }
        
        return try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.main.async {
                do {
                    // Get the focused element
                    guard let focusedElement = self.getFocusedElement() else {
                        throw InjectionError.noFocusedElement
                    }
                    
                    // Check if element is editable
                    guard self.isElementEditable(focusedElement) else {
                        throw InjectionError.elementNotEditable
                    }
                    
                    // Get current text and selection
                    var currentValue: AnyObject?
                    AXUIElementCopyAttributeValue(focusedElement, kAXValueAttribute as CFString, &currentValue)
                    
                    var selectedRange: AnyObject?
                    AXUIElementCopyAttributeValue(focusedElement, kAXSelectedTextRangeAttribute as CFString, &selectedRange)
                    
                    // Insert text at cursor position
                    if let range = selectedRange, CFGetTypeID(range) == AXValueGetTypeID() {
                        var cfRange = CFRange()
                        AXValueGetValue(range as! AXValue, .cfRange, &cfRange)
                        
                        // Set selected text to our new text (replaces selection)
                        let result = AXUIElementSetAttributeValue(
                            focusedElement,
                            kAXSelectedTextAttribute as CFString,
                            text as CFTypeRef
                        )
                        
                        if result == .success {
                            continuation.resume()
                            return
                        }
                    }
                    
                    // Fallback: append to value
                    if let currentString = currentValue as? String {
                        let newValue = currentString + text
                        let result = AXUIElementSetAttributeValue(
                            focusedElement,
                            kAXValueAttribute as CFString,
                            newValue as CFTypeRef
                        )
                        
                        if result == .success {
                            continuation.resume()
                        } else {
                            throw InjectionError.accessibilityFailed
                        }
                    } else {
                        // Set new value directly
                        let result = AXUIElementSetAttributeValue(
                            focusedElement,
                            kAXValueAttribute as CFString,
                            text as CFTypeRef
                        )
                        
                        if result == .success {
                            continuation.resume()
                        } else {
                            throw InjectionError.accessibilityFailed
                        }
                    }
                    
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }
    
    private func getFocusedElement() -> AXUIElement? {
        guard let app = NSWorkspace.shared.frontmostApplication else {
            return nil
        }
        
        let appElement = AXUIElementCreateApplication(app.processIdentifier)
        
        var focusedElement: AnyObject?
        let result = AXUIElementCopyAttributeValue(
            appElement,
            kAXFocusedUIElementAttribute as CFString,
            &focusedElement
        )
        
        guard result == .success else { return nil }
        
        return (focusedElement as! AXUIElement)
    }
    
    private func isElementEditable(_ element: AXUIElement) -> Bool {
        var role: AnyObject?
        AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &role)
        
        if let roleString = role as? String {
            let editableRoles: [String] = [
                kAXTextFieldRole as String,
                kAXTextAreaRole as String,
                kAXComboBoxRole as String,
                "AXSearchField"
            ]
            return editableRoles.contains(roleString)
        }
        
        // Also check if element is editable
        var isEditable: AnyObject?
        AXUIElementCopyAttributeValue(element, "AXEditable" as CFString, &isEditable)
        return (isEditable as? Bool) ?? false
    }
    
    // MARK: - Clipboard Injection
    private func injectViaClipboard(_ text: String) async throws {
        print("📋 Injecting via clipboard: \"\(text)\"")
        
        // Save current clipboard content
        let pasteboard = NSPasteboard.general
        let previousContent = pasteboard.string(forType: .string)
        
        // Copy text to clipboard
        pasteboard.clearContents()
        let success = pasteboard.setString(text, forType: .string)
        print("📋 Clipboard set success: \(success)")
        
        // Small delay to ensure clipboard is updated
        try await Task.sleep(nanoseconds: 100_000_000) // 100ms
        
        // Simulate Cmd+V to paste
        print("📋 Simulating Cmd+V paste...")
        simulatePaste()
        
        // Wait for paste to complete
        try await Task.sleep(nanoseconds: 200_000_000) // 200ms
        
        print("📋 Paste command sent!")
        
        // Restore previous clipboard content after a delay
        if let previous = previousContent {
            try await Task.sleep(nanoseconds: 1_000_000_000) // 1 second
            pasteboard.clearContents()
            pasteboard.setString(previous, forType: .string)
            print("📋 Restored previous clipboard content")
        }
    }
    
    private func simulatePaste() {
        let source = CGEventSource(stateID: .hidSystemState)
        
        // Key down: Cmd+V
        if let keyDown = CGEvent(keyboardEventSource: source, virtualKey: 0x09, keyDown: true) { // V key
            keyDown.flags = .maskCommand
            keyDown.post(tap: .cghidEventTap)
            print("📋 Cmd+V keyDown posted")
        } else {
            print("❌ Failed to create keyDown event")
        }
        
        // Small delay between key down and up
        usleep(50000) // 50ms
        
        // Key up: Cmd+V
        if let keyUp = CGEvent(keyboardEventSource: source, virtualKey: 0x09, keyDown: false) {
            keyUp.flags = .maskCommand
            keyUp.post(tap: .cghidEventTap)
            print("📋 Cmd+V keyUp posted")
        } else {
            print("❌ Failed to create keyUp event")
        }
    }
    
    // MARK: - Keyboard Events Injection
    private func injectViaKeyboardEvents(_ text: String) async throws {
        // This method simulates individual key presses
        // Best for remote desktop applications
        
        let source = CGEventSource(stateID: .hidSystemState)
        
        for character in text {
            try await typeCharacter(character, source: source)
            
            // Small delay between characters for reliability
            try await Task.sleep(nanoseconds: 10_000_000) // 10ms
        }
    }
    
    private func typeCharacter(_ char: Character, source: CGEventSource?) async throws {
        let string = String(char)
        
        // Create key event with unicode
        if let keyDown = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: true) {
            keyDown.keyboardSetUnicodeString(stringLength: string.count, unicodeString: Array(string.utf16))
            keyDown.post(tap: .cghidEventTap)
        }
        
        if let keyUp = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: false) {
            keyUp.keyboardSetUnicodeString(stringLength: string.count, unicodeString: Array(string.utf16))
            keyUp.post(tap: .cghidEventTap)
        }
    }
}

// MARK: - Errors
enum InjectionError: LocalizedError {
    case noFocusedApp
    case noFocusedElement
    case noAccessibilityPermission
    case elementNotEditable
    case accessibilityFailed
    case clipboardFailed
    case keyboardEventsFailed
    
    var errorDescription: String? {
        switch self {
        case .noFocusedApp:
            return "No application is currently focused"
        case .noFocusedElement:
            return "No text field is currently focused"
        case .noAccessibilityPermission:
            return "Accessibility permission not granted"
        case .elementNotEditable:
            return "The focused element is not editable"
        case .accessibilityFailed:
            return "Failed to inject text via accessibility API"
        case .clipboardFailed:
            return "Failed to inject text via clipboard"
        case .keyboardEventsFailed:
            return "Failed to inject text via keyboard events"
        }
    }
}
