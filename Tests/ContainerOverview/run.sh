#!/bin/bash
# Run from a checkout with the PortainerKit submodule initialized.
# Pass the Debug products directory to reuse an existing macOS build.
set -euo pipefail
cd "$(dirname "$0")/../.."
temp="$(mktemp -d)"
trap 'rm -rf "$temp"' EXIT
products="${1:-$temp/Build/Products/Debug}"
if [[ $# == 0 ]]; then
    xcodebuild -project Harbour.xcodeproj -scheme Harbour -configuration Debug \
        -destination "platform=macOS,arch=$(uname -m)" -derivedDataPath "$temp" \
        CODE_SIGNING_ALLOWED=NO build
fi
xcrun swiftc -swift-version 6 -target "$(uname -m)-apple-macosx15.0" \
    -module-cache-path "$temp/ModuleCache" -I "$products" \
    "$products/PortainerKit.o" "$products/NetworkKit.o" "$products/CommonFoundation.o" \
    Shared/Extensions/PortainerKit/Container+.swift \
    Shared/Extensions/PortainerKit/ContainerLabel+.swift \
    Shared/ContainerOverview/ContainerOverview.swift \
    Tests/ContainerOverview/main.swift -o "$temp/checks"
"$temp/checks"
