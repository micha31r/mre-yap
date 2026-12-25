#!/bin/bash
# Builds build/Yap.zip, which opens on any Mac without a warning.
set -euo pipefail
cd "$(dirname "$0")/.."

archive=build/Yap.xcarchive
app="$archive/Products/Applications/Yap.app"

xcodebuild -project Yap.xcodeproj -scheme Yap -destination "generic/platform=macOS" \
  -archivePath "$archive" archive

ditto -c -k --keepParent "$app" build/Yap.zip
xcrun notarytool submit build/Yap.zip --keychain-profile Yap --wait
xcrun stapler staple "$app"

# The ticket is attached to the app, so the app is zipped again.
ditto -c -k --keepParent "$app" build/Yap.zip
echo "Ready: build/Yap.zip"
