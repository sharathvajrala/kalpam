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
class TtsVoice implements VoicePort, PreloadingVoice, Interruptible {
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
        await t.play();
        _log('play $asset preloaded=${pre != null}');
        while (identical(_track, t) && !t.completed) {
          await Future<void>.delayed(const Duration(milliseconds: 40));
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
