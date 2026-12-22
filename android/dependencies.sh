#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p deps
central=https://repo.maven.apache.org/maven2
for a in libtorrent4j libtorrent4j-android-arm64 libtorrent4j-android-arm; do
  curl -fsSL "$central/org/libtorrent4j/$a/2.1.0-39/$a-2.1.0-39.jar" -o "deps/$a.jar"
done
curl -fsSL "$central/com/google/zxing/core/3.5.3/core-3.5.3.jar" -o deps/qr.jar
curl -fsSL "$central/org/jsoup/jsoup/1.18.3/jsoup-1.18.3.jar" -o deps/jsoup.jar
curl -fsSL https://dl.google.com/dl/android/maven2/androidx/webkit/webkit/1.12.1/webkit-1.12.1.aar -o deps/web.aar
unzip -p deps/web.aar classes.jar > deps/web.jar
shasum -a 256 -c dependencies.sha256
