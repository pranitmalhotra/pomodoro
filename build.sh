#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")"
app="$PWD/.build/Pomodoro.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources/Fonts"

build_for() {
    xcrun swiftc -O -target "$1-apple-macos14.0" Sources/*.swift -o "$2"
}

if [[ ${1:-} == --universal ]]; then
    build_for arm64 .build/Pomodoro-arm64
    build_for x86_64 .build/Pomodoro-x86_64
    xcrun lipo -create .build/Pomodoro-arm64 .build/Pomodoro-x86_64 -output "$app/Contents/MacOS/Pomodoro"
else
    build_for "$(uname -m)" "$app/Contents/MacOS/Pomodoro"
fi

cp Info.plist "$app/Contents/Info.plist"
cp Resources/Pomodoro.icns "$app/Contents/Resources/"
cp Resources/Fonts/* "$app/Contents/Resources/Fonts/"
codesign --force --sign - "$app"
printf '%s\n' "$app"
