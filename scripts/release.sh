#!/bin/bash
# Builds build/Yap.zip, which opens on any Mac without a warning.
# With --test it is not notarized, and a Mac that downloads it blocks it at first.
set -euo pipefail
cd "$(dirname "$0")/.."

case "${1:-}" in
  "") notarize=true ;;
  --test) notarize=false ;;
  *) echo "Usage: scripts/release.sh [--test]" >&2; exit 2 ;;
esac

# The active developer folder may be the command line tools, which cannot build an app.
if ! xcodebuild -version &> /dev/null; then
  export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
  if ! xcodebuild -version > /dev/null; then
    echo "Install Xcode 27 or later as /Applications/Xcode.app, or set DEVELOPER_DIR." >&2
    exit 1
  fi
fi

if ! security show-keychain-info &> /dev/null; then
  echo "The keychain is locked, as it is over ssh. Run: security unlock-keychain" >&2
  exit 1
fi

archive=build/Yap.xcarchive
app="$archive/Products/Applications/Yap.app"

build=$(git rev-list --count HEAD)
git diff --quiet HEAD || build+=".$(date +%m%d%H%M)"

xcodebuild -quiet -project Yap.xcodeproj -scheme Yap -destination "generic/platform=macOS" \
  -derivedDataPath build/DerivedData -archivePath "$archive" \
  CURRENT_PROJECT_VERSION="$build" archive

ditto -c -k --keepParent "$app" build/Yap.zip

if $notarize; then
  xcrun notarytool submit build/Yap.zip --keychain-profile Yap --wait
  xcrun stapler staple "$app"

  # The ticket is attached to the app, so the app is zipped again.
  ditto -c -k --keepParent "$app" build/Yap.zip
fi

echo "Ready: build/Yap.zip, build $build"
