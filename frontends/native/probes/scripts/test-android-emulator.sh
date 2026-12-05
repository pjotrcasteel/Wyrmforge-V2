#!/usr/bin/env bash
set -euo pipefail

# APK was already built by the preceding workflow step; do not rebuild it inside the emulator.
apkdir="frontends/native/probes/Wyrmforge.V2.NativeProbe.Android/bin/Debug/net10.0-android/android-x64"
apk="$(find "$apkdir" -maxdepth 1 -type f -name '*-Signed.apk' -print -quit)"
test -n "$apk" || { echo "No signed native Android APK in $apkdir"; exit 1; }

# Verify the debug certificate before attempting installation.
apksigner="$(find "${ANDROID_HOME:?ANDROID_HOME is required}/build-tools" -type f -name apksigner | sort | tail -n 1)"
test -n "$apksigner" || { echo "Android SDK apksigner missing"; exit 1; }
"$apksigner" verify --print-certs "$apk"

adb wait-for-device
adb install --no-incremental -r "$apk"
adb logcat -c
package=com.wyrmforge.v2.n00probe
component="$(adb shell cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.LAUNCHER "$package" | tr -d '\r' | tail -n 1)"
case "$component" in
  "$package/"*) ;;
  *) echo "Unable to resolve native launcher: $component"; exit 1 ;;
esac
adb shell am start -W -n "$component"

receipt=""
for attempt in $(seq 1 45); do
  receipt="$(adb logcat -d -s WyrmforgeN00Probe:I '*:S' || true)"
  if echo "$receipt" | grep -q 'status=PASS'; then
    break
  fi
  sleep 2
done
printf '%s\n' "$receipt" | tee /tmp/n00-android-emulator-receipt.txt
if ! grep -q 'status=PASS' /tmp/n00-android-emulator-receipt.txt; then
  adb logcat -d -t 1500
  adb shell dumpsys activity activities
  exit 1
fi
grep -q 'tick=2 accepted=1' /tmp/n00-android-emulator-receipt.txt
grep -q 'hash=99088D266569F833DC8E2B37A78209099F8DCB7AC3BD81B6B243D875F789E78B' /tmp/n00-android-emulator-receipt.txt
grep -q 'random=4063834449' /tmp/n00-android-emulator-receipt.txt
echo 'PASS: Android emulator launched real SDK app and executed shared C# replay vector'
