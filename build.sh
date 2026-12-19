#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app=WorkTracker.app/Contents
mkdir -p "$app/MacOS" "$app/Resources" build/WorkTracker.iconset
for arch in arm64 x86_64; do
    swiftc -O -swift-version 6 -target "$arch-apple-macosx14.0" -module-cache-path build/cache Sources/*.swift -o "build/WorkTracker-$arch"
done
lipo -create build/WorkTracker-arm64 build/WorkTracker-x86_64 -output build/WorkTracker
mv -f build/WorkTracker "$app/MacOS/WorkTracker"
cp Info.plist "$app/"
swift -module-cache-path build/cache Icon.swift
iconutil -c icns build/WorkTracker.iconset -o "$app/Resources/WorkTracker.icns"
codesign --force --sign - WorkTracker.app
codesign --verify --strict WorkTracker.app
lipo "$app/MacOS/WorkTracker" -verify_arch arm64 x86_64
