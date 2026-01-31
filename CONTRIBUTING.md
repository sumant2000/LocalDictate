# Contributing to LocalDictate

Thank you for your interest in contributing to LocalDictate! This document provides guidelines for contributing to the project.

## Getting Started

1. Fork the repository
2. Clone your fork: `git clone https://github.com/yourusername/LocalDictate.git`
3. Create a feature branch: `git checkout -b feature/your-feature-name`
4. Make your changes
5. Test thoroughly
6. Commit with clear messages
7. Push and create a Pull Request

## Development Setup

### Requirements
- macOS 14.0 (Sonoma) or later
- Xcode 15.0 or later
- Swift 5.9

### Building

```bash
# Open in Xcode
open LocalDictate/LocalDictate.xcodeproj

# Or build from command line
./scripts/build.sh
```

### Testing

Before submitting a PR, please ensure:
- [ ] The app builds without warnings
- [ ] Basic dictation workflow works
- [ ] Settings are properly saved/loaded
- [ ] No memory leaks in Instruments

## Code Style

- Follow Swift API Design Guidelines
- Use meaningful variable and function names
- Add comments for complex logic
- Keep functions focused and small
- Use SwiftUI for new UI components

## Pull Request Guidelines

1. **Title**: Use a clear, descriptive title
2. **Description**: Explain what the PR does and why
3. **Testing**: Describe how you tested the changes
4. **Screenshots**: Include screenshots for UI changes
5. **Breaking Changes**: Clearly mark any breaking changes

## Areas for Contribution

### High Priority
- [ ] Whisper.cpp native integration
- [ ] Llama.cpp native integration
- [ ] Performance optimizations
- [ ] Better error handling

### Features
- [ ] Multiple language support
- [ ] Custom vocabulary
- [ ] Voice commands
- [ ] Real-time transcription preview

### Infrastructure
- [ ] Automated testing
- [ ] CI/CD pipeline
- [ ] Documentation improvements

## Reporting Issues

When reporting issues, please include:
- macOS version
- Hardware (Intel/Apple Silicon)
- Steps to reproduce
- Expected vs actual behavior
- Console logs if applicable

## Code of Conduct

- Be respectful and inclusive
- Focus on constructive feedback
- Help others learn and grow
- Maintain a welcoming environment

## License

By contributing, you agree that your contributions will be licensed under the MIT License.
