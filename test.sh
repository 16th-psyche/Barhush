#!/bin/zsh
# Run the tests. Command Line Tools keep the Testing framework off the default search path.
set -euo pipefail
cd "${0:A:h}"
trap 'rm -f ~/Library/Preferences/TidybarTests-*.plist(N) ~/Library/Preferences/TidybarClock-*.plist(N)' EXIT
DEV="$(xcode-select -p)/Library/Developer"
if [[ -d "$DEV/Frameworks/Testing.framework" ]]; then
  swift test -Xswiftc -F -Xswiftc "$DEV/Frameworks" -Xlinker -F -Xlinker "$DEV/Frameworks" \
    -Xlinker -rpath -Xlinker "$DEV/Frameworks" -Xlinker -rpath -Xlinker "$DEV/usr/lib" "$@"
else
  swift test "$@"
fi
