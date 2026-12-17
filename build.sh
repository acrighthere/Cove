#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app=build/Cove.app
cache=${SWIFT_MODULE_CACHE_PATH:-"$PWD/build/ModuleCache"}
flags=(-swift-version 6 -warnings-as-errors -target arm64-apple-macosx14.0 -module-cache-path "$cache")
mkdir -p "$cache" "$app/Contents/MacOS" "$app/Contents/Resources"
swiftc "${flags[@]}" Sources/Countdown.swift Tests/CountdownTests.swift -o "$cache/CountdownTests"
"$cache/CountdownTests"
swiftc "${flags[@]}" -O -whole-module-optimization Sources/*.swift -o "$app/Contents/MacOS/Cove"
cp Info.plist "$app/Contents/"
cp Cove.icns "$app/Contents/Resources/"
codesign --force --sign - --options runtime --entitlements Cove.entitlements "$app"
codesign --verify --deep --strict --verbose=2 "$app"
