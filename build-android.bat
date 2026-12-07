@echo off
REM =============================================
REM Novel Front Android App Build Script (Windows)
REM =============================================
REM Usage: build-android.bat [dev|prod] [clean] [skip-sync]
REM   dev       - Development build (default), uses http://10.0.2.2:18083
REM   prod      - Production build, uses configured production API URL
REM   clean     - Clean before build
REM   skip-sync - Skip Capacitor sync step
REM =============================================

setlocal enabledelayedexpansion

set PROFILE=dev
set CLEAN=false
set SKIP_SYNC=false

REM Parse arguments
for %%a in (%*) do (
    if "%%a"=="dev" set PROFILE=dev
    if "%%a"=="prod" set PROFILE=prod
    if "%%a"=="clean" set CLEAN=true
    if "%%a"=="skip-sync" set SKIP_SYNC=true
)

echo ==============================================
echo Novel Front Android Build
echo Profile: %PROFILE%
echo Clean: %CLEAN%
echo Skip Capacitor Sync: %SKIP_SYNC%
echo ==============================================

REM Check prerequisites
echo Checking prerequisites...

where mvn >nul 2>nul
if errorlevel 1 (
    echo ERROR: Maven not found. Please install Maven 3.6+ and add to PATH
    exit /b 1
)

where node >nul 2>nul
if errorlevel 1 (
    echo ERROR: Node.js not found. Please install Node.js 18+ and add to PATH
    exit /b 1
)

where npx >nul 2>nul
if errorlevel 1 (
    echo ERROR: npx not found. Please install Node.js with npm
    exit /b 1
)

REM Check Java version
for /f "tokens=3" %%i in ('java -version 2^>^&1 ^| findstr /r /c:"version"') do (
    set JAVA_VER=%%i
)
set JAVA_VER=%JAVA_VER:"=%
for /f "delims=." %%i in ("%JAVA_VER%") do set JAVA_MAJOR=%%i
if %JAVA_MAJOR% lss 17 (
    echo WARNING: Java 17+ recommended (found Java %JAVA_MAJOR%)
)

REM Navigate to novel-front directory
set SCRIPT_DIR=%~dp0
set FRONT_DIR=%SCRIPT_DIR%novel-front
set MOBILE_DIR=%FRONT_DIR%\mobile-app

if not exist "%FRONT_DIR%" (
    echo ERROR: novel-front directory not found at %FRONT_DIR%
    exit /b 1
)

cd /d "%FRONT_DIR%"

REM Clean if requested
if "%CLEAN%"=="true" (
    echo Cleaning previous builds...
    call mvn clean -q
    if exist "%MOBILE_DIR%\www" (
        rmdir /s /q "%MOBILE_DIR%\www" 2>nul
        mkdir "%MOBILE_DIR%\www"
    )
    if exist "%MOBILE_DIR%\android\app\build" (
        rmdir /s /q "%MOBILE_DIR%\android\app\build" 2>nul
    )
)

REM Build mobile profile
echo Building mobile profile: %PROFILE%
if "%PROFILE%"=="prod" (
    call mvn clean package -Pmobile-prod -DskipTests -DskipCapacitorSync=true -q
) else (
    call mvn clean package -Pmobile-dev -DskipTests -DskipCapacitorSync=true -q
)

if errorlevel 1 (
    echo ERROR: Maven build failed
    exit /b 1
)

echo Maven build completed successfully

REM Check if www directory has content
if not exist "%MOBILE_DIR%\www" (
    echo ERROR: www directory not found after build
    exit /b 1
)

dir /b "%MOBILE_DIR%\www" >nul 2>nul
if errorlevel 1 (
    echo ERROR: www directory is empty after build
    exit /b 1
)

REM Install npm dependencies if needed
cd /d "%MOBILE_DIR%"
if not exist "node_modules" (
    echo Installing npm dependencies...
    call npm install --silent
)

REM Sync Capacitor
if "%SKIP_SYNC%"=="false" (
    echo Syncing Capacitor...
    call npx cap sync android
    if errorlevel 1 (
        echo ERROR: Capacitor sync failed
        exit /b 1
    )
    echo Capacitor sync completed
)

REM Build Android APK
echo Building Android APK...
cd /d "%MOBILE_DIR%\android"
call gradlew.bat assembleDebug --quiet

if errorlevel 1 (
    echo ERROR: Gradle build failed
    exit /b 1
)

REM Find and show APK location
for /r "%MOBILE_DIR%\android\app\build\outputs\apk" %%f in (*.apk) do (
    set APK_PATH=%%f
    goto :found_apk
)

:found_apk
if defined APK_PATH (
    echo ==============================================
    echo BUILD SUCCESSFUL!
    echo APK location: %APK_PATH%
    echo ==============================================
    echo.
    echo To install on device/emulator:
    echo   adb install -r %APK_PATH%
    echo.
    echo To open in Android Studio:
    echo   npx cap open android
) else (
    echo WARNING: APK built but location not found
)

endlocal