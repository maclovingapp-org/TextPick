#!/usr/bin/env bash
# Builds TextPick and launches it as a foreground Mac app.
#
#   ./script/build_and_run.sh            stop any running copy, build (Release), launch
#   ./script/build_and_run.sh --verify   same, then confirm the build, the .app, and the running process
#   ./script/build_and_run.sh --test     run the unit tests first
#   ./script/build_and_run.sh --install  copy the Release build to /Applications and launch it from there
#   ./script/build_and_run.sh --debug    build the Debug configuration instead
#   ./script/build_and_run.sh --no-launch
#
# Versioning (see script/bump_version.sh): every Release build increments the build
# number; --install also increments the patch version. Override with --bump minor|major,
# or skip with --no-bump.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT="$ROOT/TextPick.xcodeproj"
SCHEME="TextPick"
APP_NAME="TextPick"
BUNDLE_ID="com.macloving.textpick"
CONFIGURATION="Release"
DERIVED_DATA="$ROOT/build/DerivedData"
LOG_DIR="$ROOT/build/logs"

VERIFY=0
RUN_TESTS=0
INSTALL=0
INSTALL_DIR="/Applications"
LAUNCH=1
BUMP=""
NO_BUMP=0
previous=""
for argument in "$@"; do
  if [[ "$previous" == "--bump" ]]; then
    BUMP="$argument"; previous=""; continue
  fi
  case "$argument" in
    --bump) previous="--bump" ;;
    --no-bump) NO_BUMP=1 ;;
    --verify) VERIFY=1 ;;
    --test) RUN_TESTS=1 ;;
    --install) INSTALL=1 ;;
    --debug) CONFIGURATION="Debug" ;;
    --no-launch) LAUNCH=0 ;;
    -h|--help) sed -n '2,14p' "$0"; exit 0 ;;
    *) echo "Unknown option: $argument" >&2; exit 64 ;;
  esac
done

[[ -z "$previous" ]] || { echo "--bump needs build, patch, minor, or major" >&2; exit 64; }
if [[ -z "$BUMP" ]]; then
  if [[ $INSTALL -eq 1 ]]; then BUMP="patch"; else BUMP="build"; fi
fi
[[ "$CONFIGURATION" == "Release" && $NO_BUMP -eq 0 ]] || BUMP=""

APP_PATH="$DERIVED_DATA/Build/Products/$CONFIGURATION/$APP_NAME.app"
EXECUTABLE="$APP_PATH/Contents/MacOS/$APP_NAME"
mkdir -p "$LOG_DIR"

step() { printf '\n==> %s\n' "$1"; }
fail() { printf 'error: %s\n' "$1" >&2; exit 1; }

running_pids() {
  # Match the executable path inside any TextPick.app bundle.
  pgrep -f "/$APP_NAME.app/Contents/MacOS/$APP_NAME\$" || true
}

stop_running_instance() {
  local pids
  pids="$(running_pids)"
  [[ -z "$pids" ]] && return 0
  step "Stopping running instance ($(echo "$pids" | tr '\n' ' '))"
  # SIGTERM lets AppKit terminate normally; escalate only if it doesn't exit.
  kill -TERM $pids 2>/dev/null || true
  for _ in $(seq 1 50); do
    [[ -z "$(running_pids)" ]] && return 0
    sleep 0.1
  done
  kill -KILL $(running_pids) 2>/dev/null || true
  sleep 0.3
}

command -v xcodebuild >/dev/null || fail "xcodebuild not found. Install Xcode and run xcode-select."

if [[ $RUN_TESTS -eq 1 ]]; then
  step "Running unit tests"
  if ! xcodebuild -project "$PROJECT" -scheme "$SCHEME" -configuration Debug \
      -derivedDataPath "$DERIVED_DATA" -destination 'platform=macOS' test \
      > "$LOG_DIR/test.log" 2>&1; then
    grep -E "error:|failed|✘" "$LOG_DIR/test.log" | tail -40 >&2 || true
    fail "Tests failed. Full log: $LOG_DIR/test.log"
  fi
  grep -E "Test run with|Executed [0-9]+ test" "$LOG_DIR/test.log" | tail -2 || true
fi

stop_running_instance

PBXPROJ="$PROJECT/project.pbxproj"
PBXPROJ_BACKUP=""
if [[ -n "$BUMP" ]]; then
  PBXPROJ_BACKUP="$(mktemp)"
  cp "$PBXPROJ" "$PBXPROJ_BACKUP"
  step "Version $("$ROOT/script/bump_version.sh" show) -> $("$ROOT/script/bump_version.sh" "$BUMP")"
fi

step "Building $APP_NAME ($CONFIGURATION)"
if ! xcodebuild -project "$PROJECT" -scheme "$SCHEME" -configuration "$CONFIGURATION" \
    -derivedDataPath "$DERIVED_DATA" -destination 'platform=macOS' build \
    > "$LOG_DIR/build.log" 2>&1; then
  grep -E "error:" "$LOG_DIR/build.log" | sort -u | tail -40 >&2 || true
  # A failed build doesn't consume a version number.
  [[ -n "$PBXPROJ_BACKUP" ]] && cp "$PBXPROJ_BACKUP" "$PBXPROJ"
  fail "Build failed. Full log: $LOG_DIR/build.log"
fi
[[ -n "$PBXPROJ_BACKUP" ]] && rm -f "$PBXPROJ_BACKUP"
echo "Build succeeded."

[[ -d "$APP_PATH" ]] || fail "Expected app bundle not found at $APP_PATH"
[[ -x "$EXECUTABLE" ]] || fail "App executable missing at $EXECUTABLE"

if [[ $VERIFY -eq 1 ]]; then
  step "Verifying bundle"
  plutil -lint "$APP_PATH/Contents/Info.plist" >/dev/null || fail "Info.plist is invalid"
  actual_id="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP_PATH/Contents/Info.plist")"
  [[ "$actual_id" == "$BUNDLE_ID" ]] || fail "Unexpected bundle identifier: $actual_id"
  package_type="$(/usr/libexec/PlistBuddy -c 'Print :CFBundlePackageType' "$APP_PATH/Contents/Info.plist")"
  [[ "$package_type" == "APPL" ]] || fail "Unexpected package type: $package_type"
  minimum="$(/usr/libexec/PlistBuddy -c 'Print :LSMinimumSystemVersion' "$APP_PATH/Contents/Info.plist")"
  codesign --verify --strict "$APP_PATH" || fail "Code signature is invalid"
  echo "Bundle:     $APP_PATH"
  version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP_PATH/Contents/Info.plist")"
  build_number="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$APP_PATH/Contents/Info.plist")"
  echo "Identifier: $actual_id (APPL, macOS $minimum+)"
  echo "Version:    $version ($build_number)"
  echo "Signature:  valid ($(codesign -dv "$APP_PATH" 2>&1 | grep -E '^Signature=' | cut -d= -f2))"
fi

if [[ $INSTALL -eq 1 ]]; then
  [[ "$CONFIGURATION" == "Release" ]] || fail "--install requires the Release configuration."
  INSTALLED_APP="$INSTALL_DIR/$APP_NAME.app"
  step "Installing to $INSTALLED_APP"
  rm -rf "$INSTALLED_APP"
  ditto "$APP_PATH" "$INSTALLED_APP"
  codesign --verify --strict "$INSTALLED_APP" || fail "Installed copy has an invalid signature"
  # Keep LaunchServices pointing at the installed copy, not the build products.
  LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
  "$LSREGISTER" -u "$APP_PATH" >/dev/null 2>&1 || true
  "$LSREGISTER" -f "$INSTALLED_APP" >/dev/null 2>&1 || true
  APP_PATH="$INSTALLED_APP"
  echo "Installed."
fi

[[ $LAUNCH -eq 1 ]] || exit 0

step "Launching $APP_NAME"
# Launch through LaunchServices so it starts as a normal foreground app.
open "$APP_PATH"

if [[ $VERIFY -eq 1 ]]; then
  for _ in $(seq 1 100); do
    pid="$(running_pids | head -1)"
    [[ -n "$pid" ]] && break
    sleep 0.1
  done
  [[ -n "${pid:-}" ]] || fail "The app did not start."
  sleep 1
  [[ -n "$(running_pids)" ]] || fail "The app exited right after launch."
  echo "Running:    pid $pid"
  echo "Verified: build succeeded, app bundle exists, and the app is running."
fi
