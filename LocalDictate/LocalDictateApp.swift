//
//  LocalDictateApp.swift
//  LocalDictate
//
//  A 100% local voice dictation app for macOS
//  Works like Wispr Flow but runs entirely offline
//

import SwiftUI

@main
struct LocalDictateApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    var body: some Scene {
        Settings {
            SettingsView()
                .environmentObject(appDelegate.dictationState)
                .environmentObject(appDelegate.hotkeyManager)
        }
    }
}
