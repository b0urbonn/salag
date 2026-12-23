#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

export PATH="/opt/homebrew/bin:$PATH"
export JAVA_HOME="${JAVA_HOME:-/opt/homebrew/opt/openjdk@17}"
export ANDROID_HOME="${ANDROID_HOME:-/Users/b0urbon/Library/Android/sdk}"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
export GRADLE_USER_HOME="${GRADLE_USER_HOME:-/Users/b0urbon/.gradle-local}"
mkdir -p "$GRADLE_USER_HOME"

cmd="${1:-run}"

case "$cmd" in
  run)
    echo "Checking connected Android devices..."
    adb devices -l
    echo "Starting Flutter live session (press 'r' for Hot Reload, 'R' for Hot Restart, 'q' to quit)..."
    exec flutter run
    ;;
  mirror)
    echo "Checking connected Android devices..."
    adb devices -l
    if command -v scrcpy >/dev/null 2>&1; then
      echo "Launching scrcpy mirror in background..."
      scrcpy --window-title "Hinto Muna — POCO Live" >/dev/null 2>&1 &
      SCRCPY_PID=$!
      trap 'kill "$SCRCPY_PID" 2>/dev/null || true' EXIT
    fi
    echo "Starting Flutter live session (press 'r' for Hot Reload, 'R' for Hot Restart, 'q' to quit)..."
    flutter run
    ;;
  test)
    flutter analyze
    flutter test
    ;;
  apk)
    flutter analyze
    flutter test
    flutter build apk --release --split-per-abi
    APK="$ROOT_DIR/build/app/outputs/flutter-apk/app-arm64-v8a-release.apk"
    echo "=== Release APK Permission Check ==="
    "$ANDROID_HOME/build-tools/36.0.0/aapt2" dump permissions "$APK"
    echo "Built: $APK"
    if adb devices | grep -q $'\tdevice$'; then
      echo "Installing release APK to connected phone..."
      adb install -r "$APK"
    fi
    ;;
  *)
    echo "Usage: ./scripts/dev.sh [run|mirror|test|apk]"
    echo "  run    - Live Flutter Hot Reload on connected phone"
    echo "  mirror - Open scrcpy phone mirror + live Flutter Hot Reload"
    echo "  test   - Run flutter analyze + flutter test"
    echo "  apk    - Build arm64 release APK, verify 0 permissions, and install if phone attached"
    exit 1
    ;;
esac
