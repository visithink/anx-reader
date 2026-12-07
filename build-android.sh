#!/bin/bash
# =============================================
# Novel Front Android App Build Script
# =============================================
# Usage: ./build-android.sh [dev|prod] [clean]
#   dev   - Development build (default), uses http://10.0.2.2:18083
#   prod  - Production build, uses configured production API URL
#   clean - Clean before build
# =============================================

set -e

PROFILE="dev"
CLEAN=false
SKIP_SYNC=false

# Parse arguments
for arg in "$@"; do
    case $arg in
        dev)
            PROFILE="dev"
            ;;
        prod)
            PROFILE="prod"
            ;;
        clean)
            CLEAN=true
            ;;
        skip-sync)
            SKIP_SYNC=true
            ;;
        *)
            echo "Unknown argument: $arg"
            echo "Usage: $0 [dev|prod] [clean] [skip-sync]"
            exit 1
            ;;
    esac
done

echo "=============================================="
echo "Novel Front Android Build"
echo "Profile: $PROFILE"
echo "Clean: $CLEAN"
echo "Skip Capacitor Sync: $SKIP_SYNC"
echo "=============================================="

# Check prerequisites
echo "Checking prerequisites..."

if ! command -v mvn &> /dev/null; then
    echo "ERROR: Maven not found. Please install Maven 3.6+"
    exit 1
fi

if ! command -v node &> /dev/null; then
    echo "ERROR: Node.js not found. Please install Node.js 18+"
    exit 1
fi

if ! command -v npx &> /dev/null; then
    echo "ERROR: npx not found. Please install Node.js with npm"
    exit 1
fi

# Check Java version
JAVA_VERSION=$(java -version 2>&1 | head -1 | cut -d'"' -f2 | cut -d'.' -f1)
if [ "$JAVA_VERSION" -lt 17 ]; then
    echo "WARNING: Java 17+ recommended (found Java $JAVA_VERSION)"
fi

# Navigate to novel-front directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FRONT_DIR="$SCRIPT_DIR/novel-front"
MOBILE_DIR="$FRONT_DIR/mobile-app"

if [ ! -d "$FRONT_DIR" ]; then
    echo "ERROR: novel-front directory not found at $FRONT_DIR"
    exit 1
fi

cd "$FRONT_DIR"

# Clean if requested
if [ "$CLEAN" = true ]; then
    echo "Cleaning previous builds..."
    mvn clean -q
    if [ -d "$MOBILE_DIR/www" ]; then
        rm -rf "$MOBILE_DIR/www"/*
        mkdir -p "$MOBILE_DIR/www"
    fi
    if [ -d "$MOBILE_DIR/android/app/build" ]; then
        rm -rf "$MOBILE_DIR/android/app/build"
    fi
fi

# Build mobile profile
echo "Building mobile profile: $PROFILE"
if [ "$PROFILE" = "prod" ]; then
    mvn clean package -Pmobile-prod -DskipTests -DskipCapacitorSync=true -q
else
    mvn clean package -Pmobile-dev -DskipTests -DskipCapacitorSync=true -q
fi

if [ $? -ne 0 ]; then
    echo "ERROR: Maven build failed"
    exit 1
fi

echo "Maven build completed successfully"

# Check if www directory has content
if [ ! -d "$MOBILE_DIR/www" ] || [ -z "$(ls -A $MOBILE_DIR/www)" ]; then
    echo "ERROR: www directory is empty after build"
    exit 1
fi

# Install npm dependencies if needed
cd "$MOBILE_DIR"
if [ ! -d "node_modules" ]; then
    echo "Installing npm dependencies..."
    npm install --silent
fi

# Sync Capacitor
if [ "$SKIP_SYNC" = false ]; then
    echo "Syncing Capacitor..."
    npx cap sync android
    if [ $? -ne 0 ]; then
        echo "ERROR: Capacitor sync failed"
        exit 1
    fi
    echo "Capacitor sync completed"
fi

# Build Android APK
echo "Building Android APK..."
cd "$MOBILE_DIR/android"
./gradlew assembleDebug --quiet

if [ $? -ne 0 ]; then
    echo "ERROR: Gradle build failed"
    exit 1
fi

# Find and show APK location
APK_PATH=$(find "$MOBILE_DIR/android/app/build/outputs/apk" -name "*.apk" | head -1)
if [ -n "$APK_PATH" ]; then
    echo "=============================================="
    echo "BUILD SUCCESSFUL!"
    echo "APK location: $APK_PATH"
    echo "=============================================="
    echo ""
    echo "To install on device/emulator:"
    echo "  adb install -r $APK_PATH"
    echo ""
    echo "To open in Android Studio:"
    echo "  npx cap open android"
else
    echo "WARNING: APK built but location not found"
fi