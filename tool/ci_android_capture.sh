#!/usr/bin/env bash
# Runs inside the Android emulator job: records the screen (screenrecord
# stops at 3 minutes, so segments are chained) while the capture test runs.
set -euo pipefail
mkdir -p captures/android
adb shell settings put global window_animation_scale 1
# The emulator's launcher often throws an "isn't responding" dialog on a cold
# boot; hide system error dialogs so they never cover the recording.
adb shell settings put global hide_error_dialogs 1 || true
adb shell am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS >/dev/null 2>&1 || true
adb shell input keyevent KEYCODE_HOME || true
sleep 5
adb shell am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS >/dev/null 2>&1 || true
adb shell 'for i in 1 2 3 4; do screenrecord --bit-rate 4000000 --time-limit 170 /data/local/tmp/run-$i.mp4; done' &
REC=$!
sleep 2
set +e
CAPTURE_DIR=android flutter drive --driver test_driver/integration_test.dart --target integration_test/captures_test.dart
STATUS=$?
set -e
adb shell pkill -INT screenrecord || true
sleep 4
kill $REC 2>/dev/null || true
for i in 1 2 3 4; do adb pull /data/local/tmp/run-$i.mp4 captures/android/ 2>/dev/null || true; done
adb exec-out screencap -p > captures/android/zz-last-frame.png || true
# Icon check: the launcher's app drawer with Kalpam installed.
adb shell am force-stop com.kalpamapp.kalpam || true
adb shell input keyevent KEYCODE_HOME || true
sleep 3
adb shell input swipe 540 2000 540 400 300 || true
sleep 3
adb exec-out screencap -p > captures/android/zz-app-drawer.png || true
ls -la captures/android
exit $STATUS
