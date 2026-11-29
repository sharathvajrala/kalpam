#!/usr/bin/env bash
# Android emulator job of sanctum-captures.yml: records the screen while
# integration_test/sanctum_test.dart performs a pooja, and grabs a
# screenshot from the emulator screen each time the test prints KALPAM_SHOT
# (adb screencap sees the Unity view; Flutter's screenshot API does not).
set -uo pipefail
mkdir -p captures/android
adb shell settings put global hide_error_dialogs 1 || true
adb shell am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS >/dev/null 2>&1 || true
adb shell input keyevent KEYCODE_HOME || true
sleep 5
adb shell 'for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14; do screenrecord --bit-rate 4000000 --time-limit 170 /data/local/tmp/sanctum-$i.mp4; done' &
REC=$!
sleep 2
CAPTURE_DIR=android flutter drive ${DART_DEFINES:-} --driver test_driver/integration_test.dart --target integration_test/${SANCTUM_TARGET:-sanctum}_test.dart 2>&1 \
  | while IFS= read -r line; do
      echo "$line"
      case "$line" in
        *KALPAM_SHOT*) n="${line##*KALPAM_SHOT }"; adb exec-out screencap -p > "captures/android/${n}.png" 2>/dev/null & ;;
      esac
    done | tee captures/android/drive.log
STATUS=${PIPESTATUS[0]}
adb shell pkill -INT screenrecord || true
sleep 4
kill $REC 2>/dev/null || true
for i in $(seq 1 14); do adb pull /data/local/tmp/sanctum-$i.mp4 captures/android/ 2>/dev/null || true; done
adb logcat -d -s Unity:V 2>/dev/null | tail -200 > captures/android/unity-logcat.txt || true
# Every [Kalpam] line (dhoop smoke rate/alive once a second, stopAll, tier drops).
adb logcat -d 2>/dev/null | grep -F "[Kalpam]" > captures/android/unity-kalpam.txt || true
ls -la captures/android
exit $STATUS
