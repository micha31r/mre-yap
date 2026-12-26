#!/bin/bash
# Builds and publishes Yap. See "Making a release" in the README.
#   release.sh          both apps
#   release.sh mac      build/Yap.zip, notarized, as a release on GitHub
#   release.sh phone    the iPhone app, uploaded to App Store Connect
#   release.sh --test   only build/Yap.zip, which other Macs block at first
set -euo pipefail
cd "$(dirname "$0")/.."

case "${1:-}" in
  "" | mac | phone | --test) ;;
  *) sed -n '2,6s/^# //p' "$0" >&2; exit 2 ;;
esac

stop() {
  echo "$1" >&2
  exit 1
}

# The active developer folder may be the command line tools, which cannot build an app.
if ! xcodebuild -version &> /dev/null; then
  export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
  xcodebuild -version > /dev/null ||
    stop "Install Xcode 27 or later as /Applications/Xcode.app, or set DEVELOPER_DIR."
fi

security show-keychain-info &> /dev/null ||
  stop "The keychain is locked, as it is over ssh. Run: security unlock-keychain"

version=$(sed -n 's/.*MARKETING_VERSION = \(.*\);/\1/p' Yap.xcodeproj/project.pbxproj | head -1)
build=$(git rev-list --count HEAD)

# archive <scheme> <platform> [xcodebuild option...]
archive() {
  xcodebuild -quiet -project Yap.xcodeproj -scheme "$1" -destination "generic/platform=$2" \
    -derivedDataPath "build/DerivedData/$1" -archivePath "build/$1.xcarchive" \
    CURRENT_PROJECT_VERSION="$build" "${@:3}" archive
}

zip_mac_app() {
  ditto -c -k --keepParent build/Yap.xcarchive/Products/Applications/Yap.app build/Yap.zip
}

if [ "${1:-}" = --test ]; then
  git diff --quiet HEAD || build+=".$(date +%m%d%H%M)"
  archive Yap macOS
  zip_mac_app
  echo "Ready: build/Yap.zip, build $build"
  exit
fi

if [ -f .env.release ]; then
  source .env.release
fi

: "${APP_STORE_KEY_ID:?Set it in .env.release}" "${APP_STORE_ISSUER_ID:?Set it in .env.release}"
key="$HOME/.appstoreconnect/private_keys/AuthKey_$APP_STORE_KEY_ID.p8"
[ -f "$key" ] || stop "Save the App Store Connect key as $key"

git fetch --quiet origin main
[ -z "$(git status --porcelain --untracked-files=no)" ] || stop "Commit your changes first."
[ "$(git rev-parse HEAD)" = "$(git rev-parse origin/main)" ] || stop "Push main first."

release_mac() {
  ! gh release view "v$version" &> /dev/null ||
    stop "v$version is already released. Raise MARKETING_VERSION in the project."

  archive Yap macOS
  zip_mac_app
  xcrun notarytool submit build/Yap.zip --wait \
    --key "$key" --key-id "$APP_STORE_KEY_ID" --issuer "$APP_STORE_ISSUER_ID"

  # The ticket is attached to the app, so the app is zipped again.
  xcrun stapler staple build/Yap.xcarchive/Products/Applications/Yap.app
  zip_mac_app
  spctl --assess --type execute build/Yap.xcarchive/Products/Applications/Yap.app

  gh release create "v$version" build/Yap.zip \
    --target "$(git rev-parse HEAD)" --title "Yap $version" --generate-notes
}

release_phone() {
  local account=(
    -allowProvisioningUpdates
    -authenticationKeyPath "$key"
    -authenticationKeyID "$APP_STORE_KEY_ID"
    -authenticationKeyIssuerID "$APP_STORE_ISSUER_ID"
  )
  archive YapPhone iOS "${account[@]}"
  xcodebuild -quiet -exportArchive -archivePath build/YapPhone.xcarchive \
    -exportOptionsPlist Config/AppStore.plist -exportPath build/YapPhone "${account[@]}"
  echo "Uploaded: the iPhone app $version, build $build"
}

if [ "${1:-}" != phone ]; then
  release_mac
fi

if [ "${1:-}" != mac ]; then
  release_phone
fi
