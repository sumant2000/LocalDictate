//
//  ControlWindow.swift
//  LocalDictate
//
//  A small control window for the LocalDictate app
//

import SwiftUI

struct ControlWindow: View {
    @EnvironmentObject var dictationState: DictationState
    @EnvironmentObject var hotkeyManager: HotkeyManager
    
    @State private var isHovering = false
    
    var body: some View {
        VStack(spacing: 16) {
            // Header with app name and close button
            HStack {
                Image(systemName: "mic.fill")
                    .foregroundColor(.accentColor)
                    .font(.title2)
                
                Text("LocalDictate")
                    .font(.headline)
                    .fontWeight(.semibold)
                
                Spacer()
                
                Button(action: {
                    NSApplication.shared.terminate(nil)
                }) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.secondary)
                        .font(.title2)
                }
                .buttonStyle(.plain)
                .help("Quit LocalDictate")
            }
            
            Divider()
            
            // Status indicator
            HStack {
                Circle()
                    .fill(statusColor)
                    .frame(width: 10, height: 10)
                
                Text(dictationState.statusMessage)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                
                Spacer()
            }
            
            // Dictation control button
            Button(action: {
                if dictationState.isDictating {
                    NotificationCenter.default.post(name: .stopDictation, object: nil)
                } else {
                    NotificationCenter.default.post(name: .startDictation, object: nil)
                }
            }) {
                HStack {
                    Image(systemName: dictationState.isDictating ? "stop.fill" : "mic.fill")
                    Text(dictationState.isDictating ? "Stop Dictation" : "Start Dictation")
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .tint(dictationState.isDictating ? .red : .accentColor)
            
            // Hotkey hint
            Text("Hold \(hotkeyManager.currentHotkeyDescription) to dictate")
                .font(.caption)
                .foregroundColor(.secondary)
            
            // Transcription display area
            if !dictationState.lastCorrectedText.isEmpty || !dictationState.lastRawText.isEmpty {
                Divider()
                
                VStack(alignment: .leading, spacing: 4) {
                    Text("Last Transcription:")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    ScrollView {
                        Text(dictationState.lastCorrectedText.isEmpty ? dictationState.lastRawText : dictationState.lastCorrectedText)
                            .font(.body)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                    }
                    .frame(maxHeight: 80)
                    .padding(8)
                    .background(Color.secondary.opacity(0.1))
                    .cornerRadius(8)
                }
            }
            
            Divider()
            
            // Bottom buttons
            HStack(spacing: 12) {
                Button(action: {
                    NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
                }) {
                    Label("Settings", systemImage: "gear")
                }
                .buttonStyle(.bordered)
                
                Spacer()
                
                Button(action: {
                    NSApplication.shared.hide(nil)
                }) {
                    Label("Hide", systemImage: "minus.circle")
                }
                .buttonStyle(.bordered)
                
                Button(action: {
                    NSApplication.shared.terminate(nil)
                }) {
                    Label("Quit", systemImage: "power")
                }
                .buttonStyle(.bordered)
                .tint(.red)
            }
        }
        .padding(20)
        .frame(width: 320)
        .fixedSize(horizontal: false, vertical: true)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(.regularMaterial)
        )
    }
    
    private var statusColor: Color {
        if dictationState.isDictating {
            return .red
        } else if dictationState.isReady {
            return .green
        } else {
            return .yellow
        }
    }
}

// Notification names for dictation control
extension Notification.Name {
    static let startDictation = Notification.Name("startDictation")
    static let stopDictation = Notification.Name("stopDictation")
}

#Preview {
    ControlWindow()
        .environmentObject(DictationState())
        .environmentObject(HotkeyManager())
}
