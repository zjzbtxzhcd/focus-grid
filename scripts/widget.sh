#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
app="dist/专注悬浮窗.app/Contents"
mkdir -p "$app/MacOS" "$app/Resources"
cp mac/Info.plist "$app/"
cp mac/FocusGrid.icns "$app/Resources/"
sed '/<\/body>/,$d' src/index.html > "$app/Resources/index.html"
cat mac/widget.html >> "$app/Resources/index.html"
build=$(mktemp -d)
for arch in arm64 x86_64; do
    swiftc -O -target "$arch-apple-macos13.0" mac/main.swift -o "$build/$arch"
done
lipo -create "$build/arm64" "$build/x86_64" -output "$app/MacOS/FocusWidget"
rm "$build/arm64" "$build/x86_64"
rmdir "$build"
codesign --force --sign - "dist/专注悬浮窗.app"
ditto -c -k --norsrc --keepParent "dist/专注悬浮窗.app" dist/FocusWidget-macOS.zip
