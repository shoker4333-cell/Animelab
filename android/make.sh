#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export JAVA_HOME=/opt/homebrew/opt/openjdk@17
export PATH="$JAVA_HOME/bin:$HOME/Library/Android/sdk/build-tools/36.0.0:$PATH"
android="$HOME/Library/Android/sdk/platforms/android-36/android.jar"
mkdir -p out
d=$(mktemp -d "$PWD/out/tmp.XXXXXX")
mkdir "$d/classes" "$d/dex"
aapt package -f -M AndroidManifest.xml -S res -A assets -I "$android" -F "$d/app.apk"
javac -encoding UTF-8 --release 11 -cp "$android:deps/*" -d "$d/classes" *.java
jar cf "$d/main.jar" -C "$d/classes" .
d8 --min-api 28 --lib "$android" --output "$d/dex" "$d/main.jar" deps/{jsoup,libtorrent4j,qr,web}.jar
for a in deps/libtorrent4j-android-*.jar;do unzip -qo "$a" 'lib/*' -d "$d"; done
(cd "$d"; zip -q -0 -r app.apk lib; cd dex; zip -q ../app.apk *.dex)
zipalign -P 16 -f 4 "$d/app.apk" "$d/aligned.apk"
keys="$HOME/.android/animelab-signing"
umask 077
mkdir -p "$keys"
if [ ! -e "$keys/app.jks" ]; then
 openssl rand -hex 30 >"$keys/pass"
 keytool -genkeypair -keystore "$keys/app.jks" -alias animelab -keyalg RSA -keysize 3072 -validity 11500 -dname "CN=Animelab Android" -storepass:file "$keys/pass"
fi
apksigner sign --ks "$keys/app.jks" --ks-pass file:"$keys/pass" --out Animelab-1.19-Android.apk "$d/aligned.apk"
apksigner verify --verbose Animelab-1.19-Android.apk
