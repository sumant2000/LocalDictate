# LocalDictate 🎙️

A **100% local** voice dictation app for macOS inspired by [Wispr Flow](https://wisprflow.ai/r?SUMANT19). Speak naturally, get polished text in any app. No cloud, no subscription, complete privacy.

> 💡 **Want the original?** Try [Wispr Flow](https://wisprflow.ai/r?SUMANT19) - the commercial voice dictation app that inspired this project. Use this referral link for benefits!

![macOS](https://img.shields.io/badge/macOS-14.0+-blue) 
![License](https://img.shields.io/badge/license-MIT-green) 
![Swift](https://img.shields.io/badge/Swift-6.0-orange)
![Platform](https://img.shields.io/badge/platform-Apple%20Silicon-purple)

---

## 📸 Screenshots

### Main Window
![LocalDictate Main Window](screenshots/main-window.png)

*The control window shows dictation status, last transcription, and quick settings access.*

### Dictation in Action
![Dictation in Progress](screenshots/dictation-active.png)

*Real-time voice transcription with automatic text injection into any app.*

---

## ✨ Features

### 🎤 Voice-to-Text Anywhere
- **Works Everywhere**: WhatsApp, Chrome, VSCode, Terminal, Notion, Slack - any app with a text field
- **Push-to-Talk**: Hold hotkey → Speak → Release → Text appears at cursor
- **Real-time Processing**: Uses Apple's native Speech Recognition (offline capable)

### 🔒 100% Private
- **Runs Locally**: All processing on your Mac
- **No Cloud Required**: Works completely offline
- **No Subscriptions**: One-time setup, forever free

### 🧠 Smart Text Processing
- **Auto Punctuation**: Adds periods, commas, question marks
- **Grammar Correction**: Basic rule-based text cleanup
- **Context Aware**: Remembers which app you were using

### ⚡ Reliable Text Injection
- **Clipboard + Paste**: Most reliable method for all apps
- **Accessibility API**: Native macOS integration
- **Keyboard Events**: Works with remote desktop apps

---

## 🖥️ System Requirements

| Requirement | Minimum | Recommended |
|-------------|---------|-------------|
| macOS | 14.0 (Sonoma) | 15.0+ |
| Processor | Intel / Apple Silicon | Apple Silicon (M1+) |
| RAM | 4GB | 8GB+ |
| Storage | 500MB | 2GB (with models) |

---

## 🚀 Quick Start

### 1. Build from Source

```bash
# Clone the repository
git clone https://github.com/sumant2000/LocalDictate.git
cd LocalDictate

# Build with Xcode
xcodebuild -project LocalDictate.xcodeproj \
  -scheme LocalDictate \
  -configuration Debug \
  -derivedDataPath build

# Run the app
open build/Build/Products/Debug/LocalDictate.app
```

### 2. Grant Permissions

When first launched, grant these permissions in **System Settings → Privacy & Security**:

| Permission | Why Needed |
|------------|------------|
| **Microphone** | Capture your voice |
| **Speech Recognition** | Convert speech to text |
| **Accessibility** | Inject text into apps |

### 3. Start Dictating!

1. Open any app (WhatsApp, Notes, Chrome, etc.)
2. Click in a text field
3. Click **"Start Dictation"** or hold **⌥ + ⌘** (Option + Command)
4. Speak naturally
5. Click **"Stop Dictation"** or release the hotkey
6. Text appears in your app! ✨

---

## 🏗️ Architecture

```
┌───────────────┐
│ Microphone    │
└───────┬───────┘
        ↓
┌───────────────┐
│ Audio Engine  │  ← CoreAudio capture
└───────┬───────┘
        ↓
┌───────────────┐
│ STT Engine    │  ← Apple SFSpeechRecognizer (local)
└───────┬───────┘
        ↓
┌───────────────┐
│ Text Corrector│  ← Rule-based punctuation/grammar
└───────┬───────┘
        ↓
┌───────────────┐
│ Context Engine│  ← Tracks previous app for injection
└───────┬───────┘
        ↓
┌───────────────┐
│ Text Injector │  ← Clipboard + Cmd+V simulation
└───────┬───────┘
        ↓
┌───────────────┐
│ Target App    │  ← WhatsApp, Chrome, VSCode, etc.
└───────────────┘
```

---

## 📁 Project Structure

```
LocalDictate/
├── LocalDictate/
│   ├── AppDelegate.swift          # Main app lifecycle
│   ├── LocalDictateApp.swift      # SwiftUI app entry
│   ├── Core/
│   │   ├── AudioRecorder.swift    # Microphone capture
│   │   ├── NativeSpeechRecognizer.swift  # Apple STT
│   │   ├── TextCorrector.swift    # Grammar/punctuation
│   │   ├── TextInjector.swift     # Paste into apps
│   │   ├── HotkeyManager.swift    # Global hotkeys
│   │   └── MenuBarController.swift
│   ├── Models/
│   │   └── DictationState.swift   # App state
│   └── Views/
│       ├── ControlWindow.swift    # Main UI
│       └── SettingsView.swift
├── LocalDictate.xcodeproj/
├── scripts/
│   ├── build.sh
│   └── download-models.sh
└── screenshots/
```

---

## 🔧 Troubleshooting

### "No speech detected"
- Check Microphone permission in System Settings
- Check Speech Recognition permission
- Speak louder or closer to the mic

### Text not appearing in target app
- Check Accessibility permission for LocalDictate
- Make sure you clicked in a text field before starting dictation
- Try the app from the **build folder** (not /Applications) to preserve permissions

### Permissions reset after rebuild
- Run from `build/Build/Products/Debug/LocalDictate.app` instead of copying to /Applications
- The path stays the same, so permissions persist

---

## 🛣️ Roadmap

- [ ] **Local Whisper**: Integrate whisper.cpp for offline STT
- [ ] **LLM Integration**: GPT/Claude for smarter text correction
- [ ] **Voice Activity Detection**: Auto start/stop recording
- [ ] **Streaming Pipeline**: Real-time <300ms latency
- [ ] **Context Memory**: Learn user's vocabulary and style
- [ ] **Windows Support**: Cross-platform with Tauri

---

## 🤝 Contributing

Contributions welcome! See [CONTRIBUTING.md](CONTRIBUTING.md) for guidelines.

```bash
# Fork the repo, then:
git checkout -b feature/amazing-feature
git commit -m 'Add amazing feature'
git push origin feature/amazing-feature
# Open a Pull Request
```

---

## 📄 License

MIT License - see [LICENSE](LICENSE) for details.

---

## 🙏 Acknowledgments

- Inspired by [Wispr Flow](https://wisprflow.ai)
- Uses Apple's SFSpeechRecognizer for on-device transcription
- Built with SwiftUI and AppKit

---

<p align="center">
  <b>Made with ❤️ for privacy-conscious dictation</b>
</p>
