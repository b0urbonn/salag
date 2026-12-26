#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

export PATH="/opt/homebrew/bin:$PATH"
if [ -z "${JAVA_HOME:-}" ]; then
  if [ -d "/opt/homebrew/opt/openjdk@21" ]; then
    export JAVA_HOME="/opt/homebrew/opt/openjdk@21"
  else
    export JAVA_HOME="/opt/homebrew/opt/openjdk@17"
  fi
fi
export PATH="$JAVA_HOME/bin:$PATH"
export ANDROID_HOME="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
export GRADLE_USER_HOME="${GRADLE_USER_HOME:-$HOME/.gradle-local}"
mkdir -p "$GRADLE_USER_HOME"

cmd="${1:-run}"
flavor="${2:-direct}"

case "$cmd" in
  emu)
    AVD="${AVD_NAME:-HintoMuna_Phone}"
    if ! adb devices | grep -q "emulator-"; then
      echo "Booting virtual Android phone ($AVD)..."
      nohup "$ANDROID_HOME/emulator/emulator" -avd "$AVD" -no-snapshot-load -gpu auto >/tmp/hinto_muna_emu.log 2>&1 &
      adb wait-for-device
      until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = "1" ]; do
        sleep 1
      done
    fi
    echo "Virtual Android phone ready. Starting live Flutter Hot Reload (flavor=$flavor)..."
    exec flutter run -d emulator-5554 --flavor "$flavor"
    ;;
  run)
    echo "Checking connected Android devices..."
    adb devices -l
    echo "Starting Flutter live session (flavor=$flavor; press 'r' for Hot Reload, 'R' for Hot Restart, 'q' to quit)..."
    exec flutter run --flavor "$flavor"
    ;;
  mirror)
    echo "Checking connected Android devices..."
    adb devices -l
    if command -v scrcpy >/dev/null 2>&1; then
      echo "Launching scrcpy mirror in background..."
      scrcpy --window-title "Guardia — Live" >/dev/null 2>&1 &
      SCRCPY_PID=$!
      trap 'kill "$SCRCPY_PID" 2>/dev/null || true' EXIT
    fi
    echo "Starting Flutter live session (flavor=$flavor; press 'r' for Hot Reload, 'R' for Hot Restart, 'q' to quit)..."
    flutter run --flavor "$flavor"
    ;;
  test)
    python3 scripts/build_web_guard_lists.py --verify
    flutter analyze
    flutter test
    (cd android && ./gradlew testPlayDebugUnitTest testDirectDebugUnitTest --no-daemon)
    ;;
  apk)
    python3 scripts/build_web_guard_lists.py --verify
    flutter analyze
    flutter test
    (cd android && ./gradlew testPlayDebugUnitTest testDirectDebugUnitTest --no-daemon)
    flutter build apk --release --flavor "$flavor" --split-per-abi
    APK="$ROOT_DIR/build/app/outputs/flutter-apk/app-arm64-v8a-${flavor}-release.apk"
    echo "=== Release APK Permission Check ($flavor) ==="
    "$ANDROID_HOME/build-tools/36.0.0/aapt2" dump permissions "$APK"
    echo "Built: $APK"
    if adb devices | grep -q $'\tdevice$'; then
      echo "Installing release APK to connected phone..."
      adb install -r "$APK"
    fi
    ;;
  bundle)
    python3 scripts/build_web_guard_lists.py --verify
    flutter analyze
    flutter test
    (cd android && ./gradlew testPlayDebugUnitTest testDirectDebugUnitTest --no-daemon)
    flutter build appbundle --release --flavor play
    AAB="$ROOT_DIR/build/app/outputs/bundle/playRelease/app-play-release.aab"
    echo "=== Google Play Release App Bundle Built ==="
    ls -lh "$AAB"
    ;;
  *)
    echo "Usage: ./scripts/dev.sh [emu|run|mirror|test|apk|bundle] [play|direct]"
    echo "  emu    - Boot virtual Android phone (HintoMuna_Phone) + live Flutter Hot Reload"
    echo "  run    - Live Flutter Hot Reload on connected phone (default flavor: direct)"
    echo "  mirror - Open scrcpy phone mirror + live Flutter Hot Reload"
    echo "  test   - Verify Web Guard lists + flutter analyze + flutter test"
    echo "  apk    - Build arm64 release APK (play or direct), verify permissions, install if attached"
    echo "  bundle - Build signed Google Play App Bundle (.aab, always flavor=play)"
    exit 1
    ;;
esac
