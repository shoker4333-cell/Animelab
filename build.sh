#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
out="$tmp/Animelab.app"
mkdir -p "$out/Contents/MacOS" "$out/Contents/Resources" "$tmp/AppIcon.iconset"
plutil -lint Info.plist
cp Info.plist "$out/Contents/"
swift -module-cache-path /tmp/ani-modules Icon.swift "$tmp/AppIcon.iconset"
iconutil -c icns "$tmp/AppIcon.iconset" -o "$out/Contents/Resources/AppIcon.icns"
swiftc -O -target arm64-apple-macos14.0 -module-cache-path /tmp/ani-modules Apple/*.swift Catalog.swift Home.swift Details.swift Variants.swift Torrent.swift ReleasePanels.swift Player.swift AdFilter.swift Skip.swift Community.swift Account.swift PhoneLogin.swift ProfileStats.swift Vault.swift Sync.swift Discover.swift Trending.swift TrendingView.swift -o "$out/Contents/MacOS/Animelab"
codesign --force --sign - --options runtime "$out"
codesign --verify --strict --verbose=2 "$out"
mkdir -p build
ditto "$out" "build/Animelab.app"
codesign --verify --strict "build/Animelab.app"
