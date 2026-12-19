#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build dist
swiftc -swift-version 6 -module-cache-path build/cache Sources/Model.swift Tests/main.swift -o build/tests
build/tests
bash build.sh
version=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" Info.plist)
name="WorkTracker-$version-macOS-universal.zip"
ditto -c -k --norsrc --keepParent WorkTracker.app "dist/$name"
cd dist
shasum -a 256 "$name" > "$name.sha256"
shasum -a 256 -c "$name.sha256"
