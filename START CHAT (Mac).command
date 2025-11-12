# Corrected START CHAT (Mac).command Script

COPY STUFF BETWEEN ```


```bash
#!/bin/bash

# AI Chat Interface Launcher for macOS
# Double-click this file to start your AI assistant!

set -e  # Exit on any error

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Get the directory where this script is located
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo -e "${BLUE}AI Chat Interface${NC}"
echo -e "${BLUE}================================${NC}"
echo ""

# Function to check if a command exists
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# Function to check if Homebrew exists
homebrew_exists() {
    command_exists brew
}

# Check prerequisites
echo -e "${YELLOW}Checking prerequisites...${NC}"

# Check for Homebrew first, install if missing
if ! homebrew_exists; then
    echo -e "${YELLOW}Homebrew not found. Installing Homebrew...${NC}"
    echo "This may take a few minutes and may require your password."
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    
    # Add Homebrew to PATH (for Apple Silicon Macs, it's in /opt/homebrew, for Intel it's /usr/local)
    if [ -f "/opt/homebrew/bin/brew" ]; then
        eval "$(/opt/homebrew/bin/brew shellenv)"
    elif [ -f "/usr/local/bin/brew" ]; then
        eval "$(/usr/local/bin/brew shellenv)"
    fi
    
    # Verify Homebrew is now available
    if ! homebrew_exists; then
        echo -e "${RED}ERROR: Homebrew installation may have failed. Please install manually:${NC}"
        echo '   /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"'
        exit 1
    fi
    echo -e "${GREEN}Homebrew installed successfully${NC}"
fi

# Check for Node.js, install if missing
if ! command_exists node; then
    echo -e "${YELLOW}Node.js not found. Installing via Homebrew...${NC}"
    brew install node
    echo -e "${GREEN}Node.js installed successfully${NC}"
fi

# Check for Ollama, install if missing
if ! command_exists ollama; then
    echo -e "${YELLOW}Ollama not found. Installing via Homebrew...${NC}"
    brew install ollama
    echo -e "${GREEN}Ollama installed successfully${NC}"
fi

echo -e "${GREEN}All prerequisites found${NC}"
echo ""

# Clean up any existing processes
echo -e "${YELLOW}Cleaning up existing processes...${NC}"
pkill -f "ollama serve" 2>/dev/null || true
pkill -f "http-server" 2>/dev/null || true
pkill -f "chat-server.js" 2>/dev/null || true
sleep 2

# Start Ollama server FIRST (before checking for model)
echo -e "${YELLOW}Starting Ollama server...${NC}"
ollama serve &
OLLAMA_PID=$!

# Wait for Ollama server to start
echo "Waiting for Ollama server to start..."
MAX_WAIT=30
WAIT_COUNT=0
while ! nc -z localhost 11434 2>/dev/null; do
    sleep 1
    WAIT_COUNT=$((WAIT_COUNT + 1))
    if [ $WAIT_COUNT -ge $MAX_WAIT ]; then
        echo -e "${RED}ERROR: Ollama server failed to start within $MAX_WAIT seconds${NC}"
        exit 1
    fi
done
echo -e "${GREEN}Ollama server running on port 11434${NC}"
echo ""

# NOW check if model exists (server must be running first)
echo -e "${YELLOW}Checking dolphin-llama3 model...${NC}"
if ! ollama list | grep -q "dolphin-llama3"; then
    echo -e "${YELLOW}Downloading dolphin-llama3 model (this may take a while)...${NC}"
    ollama pull dolphin-llama3
fi
echo -e "${GREEN}Model ready${NC}"
echo ""

# Start chat server
echo -e "${YELLOW}Starting chat server...${NC}"
cd "$SCRIPT_DIR"

# Install Node.js dependencies if needed
if [ ! -d "node_modules" ]; then
    echo -e "${YELLOW}Installing Node.js dependencies...${NC}"
    npm install
fi

node chat-server.js &
CHAT_SERVER_PID=$!

# Wait for chat server to start
sleep 2
echo -e "${GREEN}Chat server running on port 3000${NC}"

# Start web server
echo -e "${YELLOW}Starting web server...${NC}"
cd "$SCRIPT_DIR"
npm run web-server > /dev/null 2>&1 &
SERVER_PID=$!
sleep 2

# Verify web server is running
if curl -s -I http://localhost:8000/chat.html | grep -q "200 OK"; then
    echo -e "${GREEN}Web server running on port 8000${NC}"
else
    echo -e "${RED}ERROR: Failed to start web server${NC}"
    kill $OLLAMA_PID 2>/dev/null
    kill $CHAT_SERVER_PID 2>/dev/null
    exit 1
fi

echo ""
echo -e "${GREEN}AI Chat is ready!${NC}"
echo -e "${GREEN}================================${NC}"
echo -e "${BLUE}Chat Interface:${NC} http://localhost:8000/chat.html"
echo -e "${BLUE}AI Model:${NC} dolphin-llama3"
echo -e "${BLUE}Storage:${NC} Local JSON files in chats/ directory"
echo -e "${BLUE}Privacy:${NC} 100% local, no external data"
echo ""
echo -e "${YELLOW}Tip: Your browser should open automatically${NC}"
echo -e "${YELLOW}   Press Ctrl+C to stop all services${NC}"
echo ""

# Open browser
if command_exists open; then
    open "http://localhost:8000/chat.html"
fi

# Cleanup function
cleanup() {
    echo ""
    echo -e "${YELLOW}Stopping services...${NC}"
    kill $OLLAMA_PID 2>/dev/null || true
    kill $CHAT_SERVER_PID 2>/dev/null || true
    pkill -f "node chat-server.js" 2>/dev/null || true
    kill $SERVER_PID 2>/dev/null || true
    pkill -f "ollama serve" 2>/dev/null || true
    echo -e "${GREEN}Services stopped${NC}"
    exit 0
}

# Set trap to cleanup on script exit
trap cleanup SIGINT SIGTERM

# Keep the script running
wait
```

## Key Changes Made:

1. **Fixed Order**: Ollama server now starts BEFORE checking for the model (this was the main issue causing "ollama server not responding" errors)

2. **Full Auto-Installation**: 
   - Automatically installs Homebrew if it doesn't exist
   - Automatically installs Node.js via Homebrew if missing
   - Automatically installs Ollama via Homebrew if missing
   - Handles both Apple Silicon (`/opt/homebrew`) and Intel (`/usr/local`) Mac paths

3. **Better Error Handling**: 
   - Verifies Homebrew installation succeeded before proceeding
   - Adds Homebrew to PATH after installation
   - Added timeout for Ollama server startup (30 seconds max wait)

4. **Improved Cleanup**: Added `pkill -f "ollama serve"` to cleanup function to ensure Ollama server is stopped

## To Use This Script:

1. Copy the script content (everything between the ```bash markers)
2. Replace the content of `START CHAT (Mac).command` with this corrected version
3. Make sure it's executable: `chmod +x "START CHAT (Mac).command"`
4. Remove quarantine if needed: `xattr -d com.apple.quarantine "START CHAT (Mac).command"`

