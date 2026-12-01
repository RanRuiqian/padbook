#!/bin/bash
# Build padbook.app (Intel / x86_64) and a DMG. Needs the Xcode Command Line Tools (xcode-select --install).
# Usage: ./build.sh            -> build/padbook.app and build/padbook-<version>-intel.dmg
#        SNAPSHOT=dir ./build.sh  -> also render screenshots of every screen into dir
set -euo pipefail
cd "$(dirname "$0")"
VERSION="${VERSION:-$(cat VERSION)}"
ARCH="${ARCH:-x86_64}"; MIN=13.0; T="$ARCH-apple-macos$MIN"
OUT=build; APP="$OUT/padbook.app"; E="$APP/Contents/Resources/engine"
rm -rf "$OUT"; mkdir -p "$E" "$APP/Contents/MacOS"
echo "== engine"
swiftc -O -target "$T" engine/sidecarctl.swift -o "$E/sidecarctl"
swiftc -O -target "$T" engine/padkeys.swift -o "$E/padkeys"
clang -fobjc-arc -O2 -arch "$ARCH" -mmacosx-version-min=$MIN -framework Foundation -framework CoreGraphics engine/vdisplay.m -o "$E/vdisplay"
cp engine/lib.sh engine/sidecar-watch.sh engine/sidecar-run.sh engine/do-sleep.sh engine/padbookctl "$E/"
chmod 755 "$E"/*
echo "== app"
swiftc -parse-as-library -O -target "$T" app/*.swift -o "$APP/Contents/MacOS/padbook"
sed "s/__VERSION__/$VERSION/g" app/Info.plist > "$APP/Contents/Info.plist"
[ -f app/AppIcon.icns ] && cp app/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
echo "== sign (ad-hoc)"
codesign --force --sign - "$E/sidecarctl" "$E/padkeys" "$E/vdisplay"
codesign --force --sign - "$APP"
if [ -n "${SNAPSHOT:-}" ]; then echo "== screenshots -> $SNAPSHOT"; "$APP/Contents/MacOS/padbook" --snapshot "$SNAPSHOT"; fi
echo "== dmg"
S="$OUT/dmg"; mkdir -p "$S"; cp -R "$APP" "$S/"; ln -s /Applications "$S/Applications"
cp docs/images/how-to-open-en.png "$S/How to open - read me first.png" 2>/dev/null || true
cp docs/images/how-to-open-zh.png "$S/如何打开 - 先看我.png" 2>/dev/null || true
hdiutil create -volname "padbook $VERSION" -srcfolder "$S" -ov -format UDZO "$OUT/padbook-$VERSION-intel.dmg" >/dev/null
echo "done: $OUT/padbook-$VERSION-intel.dmg"
