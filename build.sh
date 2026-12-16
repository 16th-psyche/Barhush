#!/bin/zsh
# Build Tidybar.app.
#   ./build.sh install   also copy it to /Applications and open it
#   ./build.sh dmg       also make build/Tidybar-<version>.dmg
set -euo pipefail
cd "${0:A:h}"
swift build -c release
APP=build/Tidybar.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/Tidybar "$APP/Contents/MacOS/Tidybar"
strip -x "$APP/Contents/MacOS/Tidybar"
cp Support/Info.plist "$APP/Contents/Info.plist"
[[ -f Support/AppIcon.icns ]] && cp Support/AppIcon.icns "$APP/Contents/Resources/"
[[ -f CREDITS.md ]] && cp CREDITS.md "$APP/Contents/Resources/"
codesign --force --sign - --identifier app.tidybar.mac "$APP"
echo "Built $APP"
if [[ "${1:-}" == install ]]; then
  pkill -x Tidybar && sleep 1 || true
  rm -rf /Applications/Tidybar.app
  ditto "$APP" /Applications/Tidybar.app
  # Let macOS finish registering the new copy. An app launched too soon can go
  # unrecognised, and its menu bar icon would be hidden with the rest.
  /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f /Applications/Tidybar.app
  sleep 3
  open /Applications/Tidybar.app
  echo "Installed /Applications/Tidybar.app"
fi
if [[ "${1:-}" == dmg ]]; then
  VERSION=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Support/Info.plist)
  DMG=build/Tidybar-$VERSION.dmg
  STAGE=$(mktemp -d)
  trap 'rm -rf "$STAGE"' EXIT
  ditto "$APP" "$STAGE/Tidybar.app"
  ln -s /Applications "$STAGE/Applications"
  hdiutil create -quiet -ov -volname "Tidybar $VERSION" -srcfolder "$STAGE" -format UDZO "$DMG"
  echo "Built $DMG"
fi
