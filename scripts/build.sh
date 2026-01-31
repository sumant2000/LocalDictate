#!/bin/bash
#
# LocalDictate Build Script
# Builds the app for development or release
#

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
BUILD_DIR="$PROJECT_DIR/build"
ARCHIVE_PATH="$BUILD_DIR/LocalDictate.xcarchive"
EXPORT_PATH="$BUILD_DIR/export"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

print_status() {
    echo -e "${GREEN}[✓]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[!]${NC} $1"
}

print_error() {
    echo -e "${RED}[✗]${NC} $1"
}

# Parse arguments
BUILD_TYPE="debug"
CLEAN=false

while [[ $# -gt 0 ]]; do
    case $1 in
        --release)
            BUILD_TYPE="release"
            shift
            ;;
        --clean)
            CLEAN=true
            shift
            ;;
        --help)
            echo "Usage: $0 [--release] [--clean]"
            echo ""
            echo "Options:"
            echo "  --release  Build release configuration"
            echo "  --clean    Clean build directory before building"
            exit 0
            ;;
        *)
            print_error "Unknown option: $1"
            exit 1
            ;;
    esac
done

echo "========================================"
echo "     LocalDictate Build Script"
echo "========================================"
echo ""

# Clean if requested
if [ "$CLEAN" = true ]; then
    print_status "Cleaning build directory..."
    rm -rf "$BUILD_DIR"
fi

# Create build directory
mkdir -p "$BUILD_DIR"

# Check for Xcode
if ! command -v xcodebuild &> /dev/null; then
    print_error "Xcode command line tools not found. Please install Xcode."
    exit 1
fi

print_status "Xcode version: $(xcodebuild -version | head -1)"

# Build the project
cd "$PROJECT_DIR/LocalDictate"

if [ "$BUILD_TYPE" = "release" ]; then
    print_status "Building release configuration..."
    
    # Archive the app
    xcodebuild archive \
        -project LocalDictate.xcodeproj \
        -scheme LocalDictate \
        -configuration Release \
        -archivePath "$ARCHIVE_PATH" \
        -destination "platform=macOS,arch=arm64" \
        CODE_SIGN_IDENTITY="-" \
        CODE_SIGNING_REQUIRED=NO \
        CODE_SIGNING_ALLOWED=NO \
        | xcpretty || xcodebuild archive \
            -project LocalDictate.xcodeproj \
            -scheme LocalDictate \
            -configuration Release \
            -archivePath "$ARCHIVE_PATH" \
            -destination "platform=macOS,arch=arm64" \
            CODE_SIGN_IDENTITY="-" \
            CODE_SIGNING_REQUIRED=NO \
            CODE_SIGNING_ALLOWED=NO
    
    print_status "Archive created at: $ARCHIVE_PATH"
    
    # Export the app
    cat > "$BUILD_DIR/ExportOptions.plist" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>method</key>
    <string>developer-id</string>
    <key>signingStyle</key>
    <string>manual</string>
</dict>
</plist>
EOF
    
    # Copy app from archive
    mkdir -p "$EXPORT_PATH"
    cp -R "$ARCHIVE_PATH/Products/Applications/LocalDictate.app" "$EXPORT_PATH/"
    
    print_status "App exported to: $EXPORT_PATH/LocalDictate.app"
    
    # Create DMG
    print_status "Creating DMG..."
    DMG_PATH="$BUILD_DIR/LocalDictate.dmg"
    rm -f "$DMG_PATH"
    
    hdiutil create -volname "LocalDictate" \
        -srcfolder "$EXPORT_PATH/LocalDictate.app" \
        -ov -format UDZO \
        "$DMG_PATH"
    
    print_status "DMG created at: $DMG_PATH"
    
else
    print_status "Building debug configuration..."
    
    xcodebuild build \
        -project LocalDictate.xcodeproj \
        -scheme LocalDictate \
        -configuration Debug \
        -derivedDataPath "$BUILD_DIR/DerivedData" \
        -destination "platform=macOS,arch=arm64" \
        CODE_SIGN_IDENTITY="-" \
        CODE_SIGNING_REQUIRED=NO \
        CODE_SIGNING_ALLOWED=NO \
        | xcpretty || xcodebuild build \
            -project LocalDictate.xcodeproj \
            -scheme LocalDictate \
            -configuration Debug \
            -derivedDataPath "$BUILD_DIR/DerivedData" \
            -destination "platform=macOS,arch=arm64" \
            CODE_SIGN_IDENTITY="-" \
            CODE_SIGNING_REQUIRED=NO \
            CODE_SIGNING_ALLOWED=NO
    
    APP_PATH="$BUILD_DIR/DerivedData/Build/Products/Debug/LocalDictate.app"
    print_status "App built at: $APP_PATH"
    
    # Open the app
    echo ""
    read -p "Would you like to run the app? (y/n) " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        open "$APP_PATH"
    fi
fi

echo ""
print_status "Build completed successfully!"
