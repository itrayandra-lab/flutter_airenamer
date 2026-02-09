@echo off
echo ========================================
echo RAYMAIZING - Windows Build Script
echo ========================================
echo.

echo [1/5] Cleaning previous build...
call flutter clean
if %errorlevel% neq 0 (
    echo ERROR: Flutter clean failed!
    pause
    exit /b %errorlevel%
)
echo Done!
echo.

echo [2/5] Getting dependencies...
call flutter pub get
if %errorlevel% neq 0 (
    echo ERROR: Flutter pub get failed!
    pause
    exit /b %errorlevel%
)
echo Done!
echo.

echo [3/5] Building Windows Release...
call flutter build windows --release
if %errorlevel% neq 0 (
    echo ERROR: Flutter build failed!
    pause
    exit /b %errorlevel%
)
echo Done!
echo.

echo [4/5] Checking build output...
if exist "build\windows\x64\runner\Release\RAYMAIZING.exe" (
    echo SUCCESS: RAYMAIZING.exe created!
    echo Location: build\windows\x64\runner\Release\
) else (
    echo ERROR: RAYMAIZING.exe not found!
    pause
    exit /b 1
)
echo.

echo [5/5] Build Summary
echo ========================================
echo Application: RAYMAIZING
echo Version: 1.0.0
echo Build Type: Release
echo Platform: Windows x64
echo Output: build\windows\x64\runner\Release\
echo ========================================
echo.

echo Build completed successfully!
echo.
echo Next steps:
echo 1. Test the application: cd build\windows\x64\runner\Release ^&^& RAYMAIZING.exe
echo 2. Create installer: Open installer.iss with Inno Setup
echo 3. Or create ZIP: See BUILD_INSTRUCTIONS.md
echo.

pause
