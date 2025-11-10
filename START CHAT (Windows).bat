@echo off
REM AI Chat Interface Launcher for Windows
REM Double-click this file to start your AI assistant!

setlocal enabledelayedexpansion

echo.
echo ========================================
echo   AI Chat Interface Launcher
echo ========================================
echo.

REM Get the directory where this script is located
set SCRIPT_DIR=%~dp0
cd /d "%SCRIPT_DIR%"

echo [1/7] Working directory: %SCRIPT_DIR%
echo.

REM Add Ollama to PATH using standard Windows location
set "OLLAMA_PATH=%LOCALAPPDATA%\Programs\Ollama"
if exist "%OLLAMA_PATH%\ollama.exe" (
    set "PATH=%PATH%;%OLLAMA_PATH%"
    echo [2/7] Ollama found at %OLLAMA_PATH%
) else (
    echo [2/7] Checking system PATH for Ollama...
)

echo.

REM Check prerequisites
echo [3/7] Checking prerequisites...
echo.

REM Check if Ollama is available
where ollama >nul 2>&1
if errorlevel 1 (
    echo Ollama not found. Downloading installer...
    echo.
    
    REM Download Ollama installer
    set "OLLAMA_URL=https://ollama.com/download/OllamaSetup.exe"
    set "OLLAMA_INSTALLER=%TEMP%\OllamaSetup.exe"
    
    powershell -Command "Invoke-WebRequest -Uri '%OLLAMA_URL%' -OutFile '%OLLAMA_INSTALLER%'"
    if errorlevel 1 (
        echo ERROR: Failed to download Ollama installer!
        echo.
        echo Please download manually from: https://ollama.com/download
        echo.
        pause
        exit /b 1
    )
    
    echo Ollama installer downloaded to: %OLLAMA_INSTALLER%
    echo.
    echo Please run the installer and then close this window and try again.
    echo.
    start "" "%OLLAMA_INSTALLER%"
    pause
    exit /b 1
)

ollama --version >nul 2>&1
if errorlevel 1 (
    echo ERROR: Ollama command failed!
    echo.
    echo Please ensure Ollama is properly installed from: https://ollama.com/download
    echo.
    pause
    exit /b 1
)

echo    - Ollama: OK

REM Check if Node.js is available
where node >nul 2>&1
if errorlevel 1 (
    echo Node.js not found. Downloading installer...
    echo.
    
    REM Download Node.js installer (LTS version)
    set "NODE_URL=https://nodejs.org/dist/v20.11.0/node-v20.11.0-x64.msi"
    set "NODE_INSTALLER=%TEMP%\nodejs-installer.msi"
    
    powershell -Command "Invoke-WebRequest -Uri '%NODE_URL%' -OutFile '%NODE_INSTALLER%'"
    if errorlevel 1 (
        echo ERROR: Failed to download Node.js installer!
        echo.
        echo Please download manually from: https://nodejs.org/
        echo.
        pause
        exit /b 1
    )
    
    echo Node.js installer downloaded to: %NODE_INSTALLER%
    echo.
    echo Please run the installer and then close this window and try again.
    echo Make sure to check "Add to PATH" during installation!
    echo.
    start "" msiexec /i "%NODE_INSTALLER%"
    pause
    exit /b 1
)

node --version >nul 2>&1
if errorlevel 1 (
    echo ERROR: Node.js command failed!
    echo.
    echo Please ensure Node.js is properly installed.
    echo.
    pause
    exit /b 1
)

echo    - Node.js: OK

echo All prerequisites found
echo.

REM Check if model exists
echo [4/7] Checking for dolphin-llama3 model...
echo    (Checking your existing Ollama models...)
echo.

REM First, try to list models (this might fail if Ollama server isn't running yet)
ollama list > "%TEMP%\ollama_list.txt" 2>&1
if errorlevel 1 (
    echo    Note: Could not check models (Ollama server may not be running yet)
    echo    We'll start the server and check again...
    echo.
) else (
    REM Check if dolphin-llama3 is in the list
    findstr /i "dolphin-llama3" "%TEMP%\ollama_list.txt" >nul 2>&1
    if not errorlevel 1 (
        echo    Model 'dolphin-llama3' found in your Ollama installation!
        echo    (Skipping download - using your existing model)
        echo.
        goto model_ready
    )
    REM Also check for variations like dolphin-llama3:latest, etc.
    findstr /i "dolphin.*llama" "%TEMP%\ollama_list.txt" >nul 2>&1
    if not errorlevel 1 (
        echo    Found dolphin-llama model in your installation!
        type "%TEMP%\ollama_list.txt"
        echo.
        goto model_ready
    )
    REM Check for regular llama3 as fallback
    findstr /i "llama3" "%TEMP%\ollama_list.txt" >nul 2>&1
    if not errorlevel 1 (
        echo    Found llama3 model (but not dolphin-llama3). Showing available models:
        type "%TEMP%\ollama_list.txt"
        echo.
        echo    Note: The app uses dolphin-llama3. You may want to run: ollama pull dolphin-llama3
        echo.
        goto model_ready
    )
)

REM If we get here, model not found - download it
echo    Model 'dolphin-llama3' not found in your Ollama installation.
echo    Downloading dolphin-llama3 model...
echo    (This may take 5-10 minutes on first run)
echo.
ollama pull dolphin-llama3
if errorlevel 1 (
    echo ERROR: Failed to download model!
    echo.
    echo Make sure you have:
    echo - Internet connection
    echo - At least 4GB free disk space
    echo - Ollama properly installed
    echo.
    pause
    exit /b 1
)

:model_ready
del "%TEMP%\ollama_list.txt" >nul 2>&1
echo.

REM Clean up existing Ollama process
echo [5/7] Cleaning up existing processes...
taskkill /f /im ollama.exe >nul 2>&1
timeout /t 2 /nobreak >nul

REM Start Ollama server
echo [6/7] Starting Ollama server...
start "Ollama Server" /min ollama serve

REM Wait for Ollama server to start (max 30 seconds)
echo    Waiting for Ollama server to start...
set /a wait_count=0
:wait_ollama
timeout /t 1 /nobreak >nul
netstat -an | findstr ":11434" >nul 2>&1
if not errorlevel 1 (
    echo    Ollama server is running on port 11434
    goto ollama_ready
)
set /a wait_count+=1
if %wait_count% geq 30 (
    echo ERROR: Ollama server failed to start after 30 seconds!
    echo.
    echo Please check if port 11434 is available or if Ollama is working.
    echo.
    pause
    exit /b 1
)
goto wait_ollama

:ollama_ready
echo.

REM Start chat server
echo [7/7] Starting chat and web servers...
cd /d "%SCRIPT_DIR%"
if not exist "chat-server.js" (
    echo ERROR: chat-server.js not found in %SCRIPT_DIR%
    echo.
    pause
    exit /b 1
)

REM Install Node.js dependencies if needed
if not exist "node_modules" (
    echo Installing Node.js dependencies...
    call npm install
    if errorlevel 1 (
        echo WARNING: npm install failed, continuing anyway...
    )
)

start "Chat Server" /min node chat-server.js
if errorlevel 1 (
    echo ERROR: Failed to start chat server!
    echo.
    pause
    exit /b 1
)

REM Wait a moment for chat server to start
echo Waiting for chat server to start...
timeout /t 3 /nobreak >nul

REM Verify chat server is running
powershell -Command "try { $response = Invoke-WebRequest -Uri 'http://localhost:3000/api/health' -Method Get -UseBasicParsing -TimeoutSec 5; exit 0 } catch { exit 1 }" >nul 2>&1
if errorlevel 1 (
    echo WARNING: Chat server may not be running properly!
    echo Check the Chat Server window for errors.
    echo You can manually start it with: node chat-server.js
    echo.
) else (
    echo Chat server is running on port 3000
)

REM Start web server
start "Web Server" /min npm run web-server
if errorlevel 1 (
    echo ERROR: Failed to start web server!
    echo.
    pause
    exit /b 1
)

REM Wait a moment for web server to start
timeout /t 3 /nobreak >nul

REM Verify web server is running
powershell -Command "try { $response = Invoke-WebRequest -Uri 'http://localhost:8000/chat.html' -Method Head -UseBasicParsing -TimeoutSec 5; exit 0 } catch { exit 1 }" >nul 2>&1
if errorlevel 1 (
    echo WARNING: Web server may not be fully ready yet. Continuing anyway...
    timeout /t 2 /nobreak >nul
)

echo.
echo ========================================
echo   AI Chat is ready!
echo ========================================
echo.
echo   Chat Interface: http://localhost:8000/chat.html
echo   AI Model: dolphin-llama3
echo   Storage: Local JSON files in chats/ directory
echo.
echo   Your browser should open automatically...
echo.
echo   To stop all services: Press any key in this window
echo.

REM Open browser
timeout /t 2 /nobreak >nul
start http://localhost:8000/chat.html

REM Wait for user input to stop
echo.
echo ========================================
echo   Press any key to stop all services...
echo ========================================
pause >nul

REM Cleanup - stop Ollama and servers
echo.
echo Stopping services...
taskkill /f /im ollama.exe >nul 2>&1
taskkill /f /fi "WINDOWTITLE eq Chat Server*" >nul 2>&1
taskkill /f /im node.exe >nul 2>&1
taskkill /f /fi "WINDOWTITLE eq Web Server*" >nul 2>&1
pkill -f "http-server" >nul 2>&1
echo.
echo All services stopped.
echo.
pause

