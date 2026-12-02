#!/usr/bin/env bash
# Android background-audio proof, run inside the emulator job.
#  * records the screen (chained 170 s segments) AND the emulator's audio
#    output (PulseAudio null sink monitor) so the video carries real sound;
#  * runs integration_test/audio_background_test.dart;
#  * when the test logs "KALPAM_CAPTURE lock-now": locks the phone, wakes it
#    to the lock screen, taps the lock-screen media buttons (Pause, Play,
#    Next) found in the UI dump, unlocks, then places and ends a simulated
#    phone call (adb emu gsm) to show pause-for-call / resume-after.
# Every action is logged with a timestamp to captures/android/actions.log.
set -uo pipefail
OUT=captures/android
mkdir -p "$OUT"
LOG="$OUT/actions.log"
: > "$LOG"
act() { echo "$(date -u +%H:%M:%S.%N | cut -c1-12) $*" | tee -a "$LOG"; }

adb shell settings put global hide_error_dialogs 1 || true
adb shell locksettings set-disabled false || true
adb shell settings put secure lock_screen_show_notifications 1 || true
adb shell settings put secure media_controls_lock_screen 1 || true
adb shell am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS >/dev/null 2>&1 || true
adb shell input keyevent KEYCODE_HOME || true
adb shell media volume --stream 3 --set 12 >/dev/null 2>&1 || adb shell cmd media_session volume --stream 3 --set 12 || true
# What TTS engines / voices the emulator has (for the report).
adb shell settings get secure tts_default_synth | sed 's/^/tts_default_synth: /' | tee -a "$LOG"
adb shell pm list packages | grep -i tts | tee -a "$LOG" || true

# Audio: everything the emulator plays goes to the "cap" null sink.
pactl list short sink-inputs | sed 's/^/pulse sink-input: /' | tee -a "$LOG"
pactl list short clients | sed 's/^/pulse client: /' | tee -a "$LOG"
parecord -d cap.monitor --file-format=wav "$OUT/audio.wav" &
AREC=$!
# Device-side capture as well: scrcpy records the phone's own playback
# (Android AudioPlaybackCapture) together with the screen into one file, so
# the clip has sound even when the emulator cannot open a host audio driver
# ("Could not init 'pa' audio driver" in run 2 left every pulse clip silent).
SCRCPY_PID=""
if [ -x "${SCRCPY_BIN:-}" ]; then
  SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy ADB="$(command -v adb)" "$SCRCPY_BIN" \
    --no-playback --no-window --max-size=1080 --video-bit-rate=2M \
    --audio-source=playback --audio-codec=aac --record="$OUT/device-run.mkv" > "$OUT/scrcpy.log" 2>&1 &
  SCRCPY_PID=$!
  act "device recording started (scrcpy: screen + the phone's own playback sound)"
fi
AUDIO_T0=$(date +%s.%N)
act "audio recording started"

# Screen: chained segments, host timestamp of each start kept for muxing.
( for i in 1 2 3 4 5; do
    echo "$i $(date +%s.%N)" >> "$OUT/segments.txt"
    adb shell screenrecord --bit-rate 4000000 --time-limit 170 /data/local/tmp/audio-$i.mp4
  done ) &
REC=$!
sleep 2

tap_desc() {  # tap the first node whose content-desc matches $1 (regex)
  adb shell uiautomator dump /data/local/tmp/ui.xml >/dev/null 2>&1
  adb shell cat /data/local/tmp/ui.xml > "$OUT/ui-$2.xml" 2>/dev/null
  local xy
  xy=$(python3 - "$1" "$OUT/ui-$2.xml" <<'PY'
import re, sys
pat, path = re.compile(sys.argv[1], re.I), sys.argv[2]
try:
    xml = open(path, encoding='utf-8', errors='ignore').read()
except OSError:
    sys.exit(0)
for m in re.finditer(r'<node [^>]*>', xml):
    n = m.group(0)
    d = re.search(r'content-desc="([^"]*)"', n)
    b = re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', n)
    if d and b and pat.search(d.group(1)):
        x1, y1, x2, y2 = map(int, b.groups())
        print((x1 + x2) // 2, (y1 + y2) // 2, d.group(1))
        break
PY
)
  if [ -n "$xy" ]; then
    set -- $xy
    adb shell input tap "$1" "$2"
    act "LOCK SCREEN BUTTON tapped: '${*:3}' at $1,$2"
    return 0
  fi
  return 1
}

media_key() {  # $1 = pause|play|next ; lock-screen button first, media key as fallback
  local re
  case "$1" in pause) re='^Pause$';; play) re='^Play$';; next) re='^Next( track)?$';; esac
  if ! tap_desc "$re" "$1"; then
    adb shell cmd media_session dispatch "$1"
    act "lock-screen button '$1' not found in UI dump; sent media key '$1' to the media session instead"
  fi
}

lockscreen_shot() { adb exec-out screencap -p > "$OUT/$1.png"; act "screenshot $1"; }

choreography() {
  # The 16-name archana takes about 45 s: lock, use the lock-screen
  # buttons, unlock and take a call all while it is still running.
  act "archana started: locking in 3 s"
  sleep 3
  adb shell input keyevent KEYCODE_SLEEP; act "PHONE LOCKED (screen off)"
  sleep 4
  adb shell input keyevent KEYCODE_WAKEUP; act "screen woken: lock screen showing"
  sleep 1
  lockscreen_shot l1-lock-screen-playing
  media_key pause; sleep 1; lockscreen_shot l2-lock-screen-paused
  sleep 3
  media_key play; sleep 2; lockscreen_shot l3-lock-screen-resumed
  media_key next; sleep 1; lockscreen_shot l4-lock-screen-next-name
  adb shell input keyevent KEYCODE_SLEEP; act "screen off again (still locked)"
  sleep 3
  adb shell input keyevent KEYCODE_WAKEUP
  adb shell wm dismiss-keyguard; act "UNLOCKED: back in the app"
  sleep 4
  adb emu gsm call 5551234; act "INCOMING CALL (simulated)"
  sleep 2; lockscreen_shot l5-during-call
  sleep 4
  adb emu gsm cancel 5551234; act "CALL ENDED"
  sleep 2; lockscreen_shot l6-after-call
}

DRIVE_LOG="$OUT/drive.log"
# Crash evidence even when the run hangs: stream logcat to a file and echo
# fatal lines into the job log as they happen.
adb logcat -c || true
adb logcat -v time > "$OUT/logcat.txt" 2>/dev/null &
LOGCAT_PID=$!
( tail -F "$OUT/logcat.txt" 2>/dev/null | grep --line-buffered -E "FATAL|AndroidRuntime|Caused by|F DEBUG|F libc|Abort message|lowmemorykiller|has died|ANR in" | sed -u 's/^/logcat: /' ) &
LOGCAT_TAIL=$!
timeout "${KALPAM_DRIVE_TIMEOUT:-5400}" flutter drive --driver test_driver/integration_test.dart --target "${KALPAM_TARGET:-integration_test/audio_background_test.dart}" \
  --dart-define=KALPAM_LANG="${KALPAM_LANG:-te}" 2>&1 | tee "$DRIVE_LOG" | while IFS= read -r line; do
    case "$line" in
      *"KALPAM_CAPTURE lock-now"*) choreography & ;;
      *KALPAM_CAPTURE*|*KALPAM_REPORT*|*KALPAM_PROOF*|*KALPAM_INPUT*) act "app: ${line#*KALPAM_}" ;;
    esac
  done
STATUS=${PIPESTATUS[0]}
kill $LOGCAT_PID $LOGCAT_TAIL 2>/dev/null || true
gzip -f "$OUT/logcat.txt" || true
sleep 1
sleep 2
adb shell pkill -INT screenrecord || true
sleep 4
kill $REC 2>/dev/null || true
kill -INT $AREC 2>/dev/null || true
[ -n "$SCRCPY_PID" ] && kill -INT "$SCRCPY_PID" 2>/dev/null || true
sleep 4
if [ -s "$OUT/device-run.mkv" ]; then
  # Small enough for the captures branch (GitHub's 100 MB file limit).
  ffmpeg -loglevel error -y -i "$OUT/device-run.mkv" -vf scale=-2:960 -r 15 -c:v libx264 -preset veryfast -crf 30 \
    -c:a aac -b:a 128k -movflags +faststart \
    "$OUT/${KALPAM_CLIP:-archana-locked}-device.mp4" && act "wrote ${KALPAM_CLIP:-archana-locked}-device.mp4 (screen + device sound)"
  ffmpeg -loglevel error -y -i "$OUT/device-run.mkv" -vn -ac 1 -ar 16000 "$OUT/device-audio.wav" || true
  python3 - "$OUT/device-audio.wav" <<'PY' | tee -a "$LOG"
import sys, wave, struct, math
try:
    w = wave.open(sys.argv[1])
except Exception as e:
    print("device audio check failed:", e); sys.exit(0)
rate = w.getframerate(); loud = total = 0
while True:
    b = w.readframes(rate)
    if not b: break
    total += 1
    v = struct.unpack('<%dh' % (len(b) // 2), b)[::8]
    if v and math.sqrt(sum(x * x for x in v) / len(v)) > 150: loud += 1
print(f"device audio check: {total} s recorded, {loud} s with sound above the noise floor")
PY
else
  act "scrcpy wrote no device recording (see scrcpy.log)"
fi
for i in 1 2 3 4 5; do adb pull /data/local/tmp/audio-$i.mp4 "$OUT/" >/dev/null 2>&1 || true; done
echo "$AUDIO_T0" > "$OUT/audio_t0.txt"
grep -E "KALPAM_(NOW_PLAYING|REPORT|VOICE|CAPTURE|SEQ|QUEUE|JOIN|PROOF|INPUT|SHOT|SANKALPAM|AUDIT|RITUAL)" "$DRIVE_LOG" > "$OUT/app-log.txt" || true
python3 tool/mux_capture.py "$OUT" 2>&1 | tee -a "$LOG" || true
echo "----- flutter drive log (tail) -----"; grep -vE "^\s*$" "$DRIVE_LOG" | tail -70
ls -la "$OUT"
exit $STATUS
