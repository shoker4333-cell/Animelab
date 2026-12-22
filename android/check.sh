#!/bin/bash
set -eu
./make.sh >/tmp/albuildandroid.log 2>&1 || { tail -25 /tmp/albuildandroid.log;exit 1; }
tail -9 /tmp/albuildandroid.log
adb -s emulator-5580 install --no-incremental -r Animelab-1.19-Android.apk
adb -s emulator-5580 shell am start -W -n app.animelab.mobile/.Main
