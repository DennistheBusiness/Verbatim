#!/usr/bin/env bash
# Archive the iOS app with Swift size optimization (-Osize) applied to EVERY target,
# including Swift Package dependencies (RevenueCat). Xcode's Product → Archive ignores
# project-level settings for packages, so this only works from the command line.
# Result: ~1.1 MB smaller binary than a regular Xcode archive.
#
# Usage:
#   pnpm ios:archive            # archive, then open it in Xcode Organizer → Distribute App
#   pnpm ios:archive --upload   # archive and upload straight to App Store Connect
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

ARCHIVE_DIR="$HOME/Library/Developer/Xcode/Archives/$(date +%Y-%m-%d)"
ARCHIVE="$ARCHIVE_DIR/Verbatim $(date +%H.%M.%S).xcarchive"
mkdir -p "$ARCHIVE_DIR"

npx cap sync ios

xcodebuild \
  -project ios/App/App.xcodeproj \
  -scheme App \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -archivePath "$ARCHIVE" \
  -allowProvisioningUpdates \
  SWIFT_OPTIMIZATION_LEVEL=-Osize \
  archive

echo "Archived: $ARCHIVE"

if [[ "${1:-}" == "--upload" ]]; then
  xcodebuild -exportArchive \
    -archivePath "$ARCHIVE" \
    -exportOptionsPlist ios/ExportOptions.plist \
    -exportPath "$ROOT/ios/build/export" \
    -allowProvisioningUpdates
  echo "Uploaded to App Store Connect. Wait for the processing email, then submit in App Store Connect."
else
  open "$ARCHIVE"   # opens Xcode Organizer with this archive selected
fi
