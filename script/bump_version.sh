#!/usr/bin/env bash
# Bumps TextPick's version in the Xcode project (the single source of truth).
#
#   ./script/bump_version.sh build   1.2.3 (41) -> 1.2.3 (42)
#   ./script/bump_version.sh patch   1.2.3 (41) -> 1.2.4 (42)
#   ./script/bump_version.sh minor   1.2.3 (41) -> 1.3.0 (42)
#   ./script/bump_version.sh major   1.2.3 (41) -> 2.0.0 (42)
#   ./script/bump_version.sh show    prints the current version
#
# MARKETING_VERSION becomes CFBundleShortVersionString and CURRENT_PROJECT_VERSION
# becomes CFBundleVersion. Every bump also increments the build number.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PBXPROJ="$ROOT/TextPick.xcodeproj/project.pbxproj"
PART="${1:-build}"

current_marketing="$(grep -m1 -E 'MARKETING_VERSION = ' "$PBXPROJ" | sed -E 's/.*= "?([^";]+)"?;.*/\1/')"
current_build="$(grep -m1 -E 'CURRENT_PROJECT_VERSION = ' "$PBXPROJ" | sed -E 's/.*= "?([^";]+)"?;.*/\1/')"

IFS=. read -r major minor patch <<< "$current_marketing"
major="${major:-1}"; minor="${minor:-0}"; patch="${patch:-0}"

case "$PART" in
  show)
    echo "$major.$minor.$patch ($current_build)"
    exit 0 ;;
  build) ;;
  patch) patch=$((patch + 1)) ;;
  minor) minor=$((minor + 1)); patch=0 ;;
  major) major=$((major + 1)); minor=0; patch=0 ;;
  *) echo "Usage: $0 build|patch|minor|major|show" >&2; exit 64 ;;
esac

new_marketing="$major.$minor.$patch"
new_build=$((current_build + 1))

# Update every build configuration in place so Xcode and the scripts agree.
perl -pi -e "s/MARKETING_VERSION = [^;]+;/MARKETING_VERSION = $new_marketing;/g; s/CURRENT_PROJECT_VERSION = [^;]+;/CURRENT_PROJECT_VERSION = $new_build;/g" "$PBXPROJ"

echo "$new_marketing ($new_build)"
