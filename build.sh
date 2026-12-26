#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p .build
swift=(xcrun swiftc -target "$(uname -m)-apple-macos13.0" -swift-version 5 -parse-as-library -import-objc-header Sources/WindowIDs.h)
if [[ "${1:-}" == test ]]; then
    "${swift[@]}" Sources/*.swift Tests/*.swift -D TESTING -o .build/tests
    exec .build/tests
fi
if [[ ! -f Resources/Layer.icns || Tools/Icon.swift -nt Resources/Layer.icns || Sources/Mark.swift -nt Resources/Layer.icns ]]; then
    mkdir -p .build/Layer.iconset
    "${swift[@]}" Sources/Mark.swift Tools/Icon.swift -o .build/icon
    .build/icon
    iconutil -c icns .build/Layer.iconset -o Resources/Layer.icns
fi
"${swift[@]}" -Osize -whole-module-optimization Sources/*.swift -o .build/Layer
xcrun strip -x .build/Layer
bundle=Layer.app/Contents
mkdir -p "$bundle"/{MacOS,Resources}
cp Resources/Info.plist "$bundle/"
cp Resources/Layer.icns "$bundle/Resources/"
cp LICENSE "$bundle/Resources/LICENSE"
mv .build/Layer "$bundle/MacOS/"
codesign --force --sign - --identifier local.layer.desktopnote Layer.app
codesign --verify --strict Layer.app
du -sh Layer.app
