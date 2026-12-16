#!/bin/zsh
# Build Barhush.app.
#   ./build.sh install   also copy it to /Applications and open it
#   ./build.sh release   also make the disk image and the signed update, for a GitHub release
set -euo pipefail
cd "${0:A:h}"
swift build -c release
APP=build/Barhush.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/Barhush "$APP/Contents/MacOS/Barhush"
strip -x "$APP/Contents/MacOS/Barhush"
cp Support/Info.plist "$APP/Contents/Info.plist"
[[ -f Support/AppIcon.icns ]] && cp Support/AppIcon.icns "$APP/Contents/Resources/"
cp CREDITS.md LICENSE "$APP/Contents/Resources/"
codesign --force --sign - --identifier app.barhush.mac "$APP"
echo "Built $APP"
if [[ "${1:-}" == install ]]; then
  pkill -x Barhush && sleep 1 || true
  rm -rf /Applications/Barhush.app
  ditto "$APP" /Applications/Barhush.app
  # Let macOS finish registering the new copy. An app launched too soon can go
  # unrecognised, and its menu bar icon would be hidden with the rest.
  /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f /Applications/Barhush.app
  sleep 3
  open /Applications/Barhush.app
  echo "Installed /Applications/Barhush.app"
fi
if [[ "${1:-}" == release ]]; then
  VERSION=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Support/Info.plist)
  DMG=build/Barhush.dmg  # No version, so the README can always link to the latest one.
  STAGE=$(mktemp -d)
  trap 'rm -rf "$STAGE"' EXIT
  ditto --norsrc --noextattr "$APP" "$STAGE/Barhush.app"
  ln -s /Applications "$STAGE/Applications"
  hdiutil create -quiet -ov -volname "Barhush $VERSION" -srcfolder "$STAGE" -format UDZO "$DMG"
  # What installed copies download. They refuse it without a matching signature.
  ZIP=build/Barhush-$VERSION.zip
  rm -f "$ZIP" "$ZIP.sig"
  ditto -c -k --norsrc --noextattr --keepParent "$APP" "$ZIP"
  swift Support/sign-update.swift sign "$ZIP"
  echo "Built $DMG, $ZIP and its signature"
  shasum -a 256 "$DMG" "$ZIP"
fi
