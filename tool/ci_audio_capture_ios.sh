#!/usr/bin/env bash
# iOS Simulator background-audio proof (see tool/ci_audio_capture.sh for
# Android). Records the Simulator screen (simctl) and its sound (BlackHole
# virtual output, ffmpeg), runs integration_test/audio_background_test.dart,
# and on "KALPAM_CAPTURE lock-now" locks the simulated phone (Device > Lock,
# Cmd+L), screenshots the lock screen, then returns to the app.
# What a Simulator cannot do is logged plainly in actions.log.
set -uo pipefail
OUT=captures/ios
# Which test to drive and what to call the muxed clip (defaults: the
# background-audio archana proof).
TARGET="${KALPAM_TARGET:-integration_test/audio_background_test.dart}"
CLIP="${KALPAM_CLIP:-archana-locked}"
mkdir -p "$OUT"
LOG="$OUT/actions.log"
: > "$LOG"
act() { echo "$(date -u +%H:%M:%S) $*" | tee -a "$LOG"; }

# Wall-clock timestamps + async resampling: without them the BlackHole
# recorder drifts and stops at ~288 s (run 2), cutting long flows short.
ffmpeg -nostdin -hide_banner -loglevel warning -use_wallclock_as_timestamps 1 -f avfoundation -i ":BlackHole 2ch" \
  -af aresample=async=1000 -ac 2 -ar 44100 "$OUT/audio.wav" 2> "$OUT/ffmpeg.log" &
AREC=$!
AUDIO_T0=$(python3 -c 'import time; print(time.time())')
act "audio recording started (BlackHole 2ch)"
xcrun simctl io "$UDID" recordVideo --codec=h264 --force "$OUT/run.mp4" &
VREC=$!
VIDEO_T0=$(python3 -c 'import time; print(time.time())')
sleep 2

key() {  # $1 = keystroke, $2 = modifiers (AppleScript), to the Simulator window
  osascript -e 'tell application "Simulator" to activate' \
            -e "tell application \"System Events\" to keystroke \"$1\" using {$2}" 2>>"$LOG"
}
shot() { xcrun simctl io "$UDID" screenshot "$OUT/$1.png" >/dev/null 2>&1; act "screenshot $1"; }

choreography() {
  act "archana started: locking in 3 s"
  sleep 3
  if key l "command down"; then
    act "PHONE LOCKED (Simulator Device > Lock, Cmd+L)"
    LOCKED=1
  else
    act "Cmd+L refused (no Accessibility permission for System Events on this runner): sending the app to the background instead (Settings app opened)"
    xcrun simctl launch "$UDID" com.apple.Preferences >/dev/null
    LOCKED=0
  fi
  sleep 3
  shot l1-lock-screen-playing
  sleep 6
  shot l2-lock-screen-still-playing
  act "lock-screen buttons: the iOS Simulator offers no way to press Now Playing controls from a script; not exercised on iOS"
  sleep 6
  shot l3-lock-screen-later
  if [ "$LOCKED" = 1 ]; then
    key h "command down, shift down" && act "Home pressed (Cmd+Shift+H): unlocking"
    sleep 2
    key h "command down, shift down" || true
  fi
  xcrun simctl launch "$UDID" com.kalpamapp.kalpam >/dev/null && act "BACK IN THE APP"
}

DRIVE_LOG="$OUT/drive.log"
# flutter drive does not forward the app's logs on iOS: the test also writes
# its markers to tmp/kalpam-capture.log inside the app's data container.
watch_markers() {
  local f="" seen=0
  for _ in $(seq 1 "${KALPAM_WATCH_SECONDS:-1500}"); do
    if [ -z "$f" ]; then
      local c; c=$(xcrun simctl get_app_container "$UDID" com.kalpamapp.kalpam data 2>/dev/null) && f="$c/tmp/kalpam-capture.log"
    fi
    if [ -n "$f" ] && [ -f "$f" ]; then
      local n; n=$(wc -l < "$f")
      if [ "$n" -gt "$seen" ]; then
        tail -n +"$((seen + 1))" "$f" | head -n "$((n - seen))" | while IFS= read -r line; do
          case "$line" in
            *"KALPAM_CAPTURE lock-now"*) act "app: ${line#*KALPAM_}"; choreography & ;;
            *KALPAM_NOW_PLAYING*) echo "$line" >> "$OUT/app-log.txt" ;;
            *KALPAM_*) act "app: ${line#*KALPAM_}"; echo "$line" >> "$OUT/app-log.txt" ;;
          esac
        done
        seen=$n
      fi
      grep -q "KALPAM_CAPTURE end" "$f" && break
    fi
    sleep 1
  done
}
: > "$OUT/app-log.txt"
watch_markers &
WATCH=$!
flutter drive -d "$UDID" --driver test_driver/integration_test.dart --target "$TARGET" \
  --dart-define=KALPAM_LANG="${KALPAM_LANG:-te}" > "$DRIVE_LOG" 2>&1
STATUS=$?
sleep 3
kill $WATCH 2>/dev/null || true
sleep 2
kill -INT $VREC 2>/dev/null || true
kill -INT $AREC 2>/dev/null || true
sleep 4
# Mux: the audio slice that played while the video was recording.
OFF=$(python3 -c "print(max(0.0, $VIDEO_T0 - $AUDIO_T0))")
if [ -s "$OUT/audio.wav" ] && [ -s "$OUT/run.mp4" ]; then
  ffmpeg -loglevel error -y -i "$OUT/run.mp4" -ss "$OFF" -i "$OUT/audio.wav" -map 0:v -map 1:a -c:v copy -c:a aac -b:a 160k -shortest "$OUT/$CLIP.mp4" \
    && act "muxed $CLIP.mp4 (video + Simulator sound)"
  python3 - "$OUT/audio.wav" <<'PY' | tee -a "$LOG"
import sys, wave, struct, math
w = wave.open(sys.argv[1]); n = w.getnframes(); ch = w.getnchannels(); sw = w.getsampwidth()
step = w.getframerate()  # 1 s windows
loud = 0; total = 0
while True:
    b = w.readframes(step)
    if not b: break
    total += 1
    if sw == 2:
        v = struct.unpack('<%dh' % (len(b) // 2), b)
        rms = math.sqrt(sum(x * x for x in v[::ch * 8]) / max(1, len(v[::ch * 8])))
        if rms > 150: loud += 1
print(f"audio check: {total} s recorded, {loud} s with sound above the noise floor")
PY
else
  act "no audio file recorded (ffmpeg could not open BlackHole: likely no microphone permission on this runner)"
  cp "$OUT/run.mp4" "$OUT/$CLIP-video-only.mp4" 2>/dev/null || true
fi
echo "----- flutter drive log (tail) -----"; grep -vE "^\s*$" "$DRIVE_LOG" | tail -70
ls -la "$OUT"
exit $STATUS
