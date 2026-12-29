#!/bin/zsh
# Builds Claude Titel, puts it into ~/Applications and starts it. Run it again to update.
set -e
cd "${0:A:h}"

if ! xcrun --find swiftc >/dev/null 2>&1; then
  echo "Apple's command line tools are missing. Confirm the window that opens now, wait until it is done, then start this again."
  xcode-select --install 2>/dev/null || true
  exit 1
fi

APP="$HOME/Applications/Claude Titel.app"
echo "Building the app …"
mkdir -p build
swiftc -O -swift-version 5 Sources/*.swift -o build/ClaudeTitel
pkill -x ClaudeTitel || true
mkdir -p "$APP/Contents/MacOS"
cp Info.plist "$APP/Contents/Info.plist"
cp build/ClaudeTitel "$APP/Contents/MacOS/ClaudeTitel"
codesign --force --sign - "$APP" 2>/dev/null
open -g "$APP"
echo "Claude Titel is running. Look for the tag in your menu bar."

if command -v claude >/dev/null; then
  read -r "answer?Add the /titel command to Claude Code too? [Y/n] "
  if [[ "$answer" != [nN]* ]]; then
    claude plugin marketplace add ju1iuss/claude-titel
    claude plugin install titel@claude-titel
    echo "Done. Open a new Claude Code session and type: /titel Edit red"
  fi
fi
