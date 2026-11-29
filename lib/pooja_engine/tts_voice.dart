import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/audio/audio_program.dart';
import '../core/audio/kalpam_audio.dart';
import '../core/content/models.dart';
import '../core/voice/recitation.dart';
import '../core/voice/voice_guide.dart';
import 'pooja_session.dart';

/// The Sannidhanam's voice: each step plays its Guruswamy recording. Lines
/// without a recording go to [VoiceGuide], which stays silent while the
/// device TTS is off (decision of 28 Nov 2026); the text is on screen.
class TtsVoice implements VoicePort, PreloadingVoice, SeekableVoice, Interruptible {
  TtsVoice(this.lang) {
    KalpamAudio.interruptibles.add(this);
  }

  bool _held = false;

  /// A call or a ping: hold the recording where it is.
  @override
  bool get playingNow => _track != null && !_track!.completed && !_held;
  @override
  Future<void> pauseForInterruption() async {
    final t = _track;
    if (t == null) return;
    _held = true;
    _log('held for interruption at ${t.position.inMilliseconds}ms');
    await t.pause();
  }

  double _volume = 1;
  @override
  Future<void> setVolume(double v) async {
    _volume = v;
    await _track?.setVolume(v);
  }

  /// The call is over: carry on from the same word, by itself.
  @override
  Future<void> resumeAfterInterruption() async {
    final t = _track;
    _held = false;
    if (t == null) return;
    _log('resumed after interruption at ${t.position.inMilliseconds}ms');
    await t.play();
  }

  /// Timestamped voice log (`KALPAM_VOICE`, playback proof): when each
  /// recording really starts and when it has played out.
  static final List<String> log = [];
  static final _clock = Stopwatch();
  static void _log(String line) {
    if (!_clock.isRunning) _clock.start();
    final s = 'KALPAM_VOICE +${_clock.elapsedMilliseconds}ms $line';
    log.add(s);
    debugPrint(s);
  }

  final String lang;
  TrackPlayer? _track;

  /// The watchdog's margin over a recording's length.
  static Duration watchdogGrace = const Duration(seconds: 15);

  /// The current recording, for the ±10 s buttons.
  Duration get position => _track?.position ?? Duration.zero;
  Duration get duration => _track?.duration ?? Duration.zero;
  @override
  bool get hasTrack => _track != null && !_track!.completed;

  /// ±10 s (founder addendum 2): stays inside the current recording,
  /// clamped; never jumps steps. The step still ends at the player's end.
  @override
  Future<void> seekBy(Duration d) async {
    final t = _track;
    if (t == null) return;
    final len = t.duration;
    var to = t.position + d;
    if (to < Duration.zero) to = Duration.zero;
    // Clamp short of the very end so +10 s near the end finishes the
    // recording naturally rather than skipping the step.
    if (len != null && to > len - const Duration(milliseconds: 300)) to = len - const Duration(milliseconds: 300);
    if (to < Duration.zero) to = Duration.zero;
    await t.seek(to);
    _log('seek ${d.isNegative ? '' : '+'}${d.inSeconds}s to ${to.inMilliseconds}ms');
  }

  /// Recordings already loaded for the next step(s), so each join starts
  /// at once (founder contract: no dead air between steps).
  final Map<String, Future<TrackPlayer>> _ready = {};

  @override
  void speak(String text) => VoiceGuide.instance.speak(text, lang: lang);

  @override
  void preload(MediaRef ref) {
    final asset = Recitation.recordingFor(ref);
    final make = recordingPlayer;
    if (asset == null || make == null || _ready.containsKey(asset)) return;
    while (_ready.length >= 3) {
      final k = _ready.keys.first;
      unawaited(_ready.remove(k)!.then((t) => t.dispose()));
    }
    _ready[asset] = () async {
      final t = make();
      await t.load(asset);
      return t;
    }();
  }

  int _gen = 0;

  @override
  Future<void>? play(MediaRef ref) {
    final asset = Recitation.recordingFor(ref);
    final make = recordingPlayer;
    if (asset == null || make == null) return null;
    _release();
    final gen = ++_gen;
    final pre = _ready.remove(asset);
    return () async {
      TrackPlayer? t;
      try {
        if (pre != null) {
          t = await pre;
        } else {
          t = make();
          await t.load(asset);
        }
        if (gen != _gen) {
          unawaited(t.dispose());
          return;
        }
        _track = t;
        if (_volume != 1) await t.setVolume(_volume);
        await t.play();
        _log('play $asset preloaded=${pre != null}');
        // Watchdog (founder brief, 29 Nov 2026): nothing waits on a
        // recording longer than its length + 15 s of playing time. Time
        // held for a call does not count, so a paused step never skips.
        final length = t.duration;
        final limit = length == null ? null : length + watchdogGrace;
        final played = Stopwatch()..start();
        while (identical(_track, t) && !t.completed) {
          await Future<void>.delayed(const Duration(milliseconds: 40));
          if (_held) {
            played.stop();
          } else {
            played.start();
          }
          if (limit != null && played.elapsed > limit) {
            _log(
              'watchdog $asset: no end after ${played.elapsed.inMilliseconds}ms (length ${length!.inMilliseconds}ms), completed by itself',
            );
            break;
          }
        }
        if (identical(_track, t)) _log('done $asset');
      } catch (_) {}
    }();
  }

  @override
  Future<void> sayName(String te) => VoiceGuide.instance.speakSankalpamName(te);

  void _release() {
    final t = _track;
    _track = null;
    _held = false;
    if (t != null) unawaited(t.dispose());
  }

  @override
  void stop() {
    _gen++;
    _release();
    VoiceGuide.instance.stop();
  }

  /// Screen closed: drop the preloaded recordings too.
  void dispose() {
    KalpamAudio.interruptibles.remove(this);
    stop();
    for (final f in _ready.values) {
      unawaited(f.then((t) => t.dispose()));
    }
    _ready.clear();
  }
}
