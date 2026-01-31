#!/bin/bash
#
# LocalDictate Model Download Script
# Downloads AI models for speech recognition and text correction
#

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODELS_DIR="$HOME/Library/Application Support/LocalDictate/Models"
WHISPER_DIR="$MODELS_DIR/Whisper"
LLM_DIR="$MODELS_DIR/LLM"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

print_status() {
    echo -e "${GREEN}[✓]${NC} $1"
}

print_info() {
    echo -e "${BLUE}[i]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[!]${NC} $1"
}

print_error() {
    echo -e "${RED}[✗]${NC} $1"
}

# Create directories
mkdir -p "$WHISPER_DIR"
mkdir -p "$LLM_DIR"

echo "========================================"
echo "    LocalDictate Model Downloader"
echo "========================================"
echo ""
print_info "Models will be saved to: $MODELS_DIR"
echo ""

# Whisper models
declare -A WHISPER_MODELS
WHISPER_MODELS["tiny"]="https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-tiny.bin"
WHISPER_MODELS["base"]="https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.bin"
WHISPER_MODELS["small"]="https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-small.bin"
WHISPER_MODELS["medium"]="https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-medium.bin"
WHISPER_MODELS["large-v3"]="https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-large-v3.bin"

# LLM models (GGUF format)
declare -A LLM_MODELS
LLM_MODELS["phi3-mini"]="https://huggingface.co/microsoft/Phi-3-mini-4k-instruct-gguf/resolve/main/Phi-3-mini-4k-instruct-q4.gguf"
LLM_MODELS["qwen2.5-1.5b"]="https://huggingface.co/Qwen/Qwen2.5-1.5B-Instruct-GGUF/resolve/main/qwen2.5-1.5b-instruct-q4_k_m.gguf"
LLM_MODELS["tinyllama"]="https://huggingface.co/TheBloke/TinyLlama-1.1B-Chat-v1.0-GGUF/resolve/main/tinyllama-1.1b-chat-v1.0.Q4_K_M.gguf"

download_file() {
    local url="$1"
    local output="$2"
    local name="$3"
    
    if [ -f "$output" ]; then
        print_status "$name already downloaded"
        return 0
    fi
    
    print_info "Downloading $name..."
    curl -L --progress-bar "$url" -o "$output.tmp"
    mv "$output.tmp" "$output"
    print_status "$name downloaded successfully"
}

show_menu() {
    echo "Select models to download:"
    echo ""
    echo "=== Whisper (Speech Recognition) ==="
    echo "  1) Tiny    (75MB)  - Fastest, lowest accuracy"
    echo "  2) Base    (142MB) - Fast, good accuracy [RECOMMENDED]"
    echo "  3) Small   (466MB) - Balanced"
    echo "  4) Medium  (1.5GB) - Accurate"
    echo "  5) Large   (2.9GB) - Most accurate, slowest"
    echo ""
    echo "=== LLM (Text Correction) ==="
    echo "  6) TinyLlama  (637MB) - Fastest"
    echo "  7) Qwen 2.5   (1.1GB) - Fast, good quality"
    echo "  8) Phi-3 Mini (2.3GB) - Best quality [RECOMMENDED]"
    echo ""
    echo "=== Presets ==="
    echo "  9) Quick Start (Base + TinyLlama) - ~780MB"
    echo " 10) Recommended (Base + Phi-3) - ~2.4GB"
    echo " 11) Maximum Quality (Large + Phi-3) - ~5.2GB"
    echo ""
    echo "  0) Exit"
    echo ""
}

download_whisper() {
    local model="$1"
    local url="${WHISPER_MODELS[$model]}"
    local output="$WHISPER_DIR/ggml-$model.bin"
    download_file "$url" "$output" "Whisper $model"
}

download_llm() {
    local model="$1"
    local url="${LLM_MODELS[$model]}"
    local filename=$(basename "$url")
    local output="$LLM_DIR/$filename"
    download_file "$url" "$output" "LLM $model"
}

# Main menu loop
while true; do
    show_menu
    read -p "Enter your choice (comma-separated for multiple): " choice
    
    case $choice in
        0)
            print_info "Exiting..."
            exit 0
            ;;
        1)
            download_whisper "tiny"
            ;;
        2)
            download_whisper "base"
            ;;
        3)
            download_whisper "small"
            ;;
        4)
            download_whisper "medium"
            ;;
        5)
            download_whisper "large-v3"
            ;;
        6)
            download_llm "tinyllama"
            ;;
        7)
            download_llm "qwen2.5-1.5b"
            ;;
        8)
            download_llm "phi3-mini"
            ;;
        9)
            # Quick Start
            download_whisper "base"
            download_llm "tinyllama"
            ;;
        10)
            # Recommended
            download_whisper "base"
            download_llm "phi3-mini"
            ;;
        11)
            # Maximum Quality
            download_whisper "large-v3"
            download_llm "phi3-mini"
            ;;
        *)
            # Handle comma-separated choices
            IFS=',' read -ra CHOICES <<< "$choice"
            for c in "${CHOICES[@]}"; do
                c=$(echo "$c" | xargs) # trim whitespace
                case $c in
                    1) download_whisper "tiny" ;;
                    2) download_whisper "base" ;;
                    3) download_whisper "small" ;;
                    4) download_whisper "medium" ;;
                    5) download_whisper "large-v3" ;;
                    6) download_llm "tinyllama" ;;
                    7) download_llm "qwen2.5-1.5b" ;;
                    8) download_llm "phi3-mini" ;;
                    *) print_warning "Unknown choice: $c" ;;
                esac
            done
            ;;
    esac
    
    echo ""
    read -p "Download more models? (y/n) " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        break
    fi
    echo ""
done

echo ""
print_status "All downloads complete!"
echo ""
print_info "Models saved to: $MODELS_DIR"
print_info "Whisper models: $(ls -1 "$WHISPER_DIR" 2>/dev/null | wc -l | xargs)"
print_info "LLM models: $(ls -1 "$LLM_DIR" 2>/dev/null | wc -l | xargs)"
echo ""
print_info "You can now launch LocalDictate and start dictating!"
