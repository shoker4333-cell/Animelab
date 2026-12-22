#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
d="$(mktemp -d)"
sed '/^@main struct MainWindow/,$d' Home.swift > "$d/Home.swift"
swiftc -module-cache-path /tmp/ani-modules Apple/*.swift Catalog.swift "$d/Home.swift" Details.swift Variants.swift Torrent.swift ReleasePanels.swift Player.swift AdFilter.swift Skip.swift Community.swift Account.swift PhoneLogin.swift ProfileStats.swift Vault.swift Sync.swift Discover.swift Trending.swift TrendingView.swift CheckFeatures.swift -o "$d/check"
"$d/check" "$@"
