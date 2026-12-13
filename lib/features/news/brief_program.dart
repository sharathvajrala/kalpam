/// The Ghanta Naadam brief as an [AudioProgram] (build 1.2.4): one
/// streamed MP3, played through the app's one audio service so the
/// lock-screen controls, the interruption handling and the
/// one-audio-at-a-time rule all behave exactly as they do for a
/// bhajan or a chant. Queue semantics are a single item's: next,
/// previous and skip have nowhere to go.
library;

import 'dart:async';

import '../../core/audio/audio_program.dart';
import '../../core/audio/kalpam_audio.dart';

class BriefProgram extends AudioProgram {
  BriefProgram({
    required this.url,
    required this.title,
    required this.artist,
    TrackPlayer Function()? player,
    this.tick = const Duration(milliseconds: 250),
  }) : _playerFactory = player ?? urlTrackPlayer;

  /// The brief MP3's URL (the feed's telugu_url / english_url).
  final String url;

  @override
  final String title;

  /// Lock-screen subtitle ("Kalpam — Temple News").
  @override
  final String artist;

  final Duration tick;
  final TrackPlayer Function()? _playerFactory;

  TrackPlayer? _player;
  bool _loading = false;
  bool _playing = false;
  bool _finished = false;
  bool _failed = false;
  bool _disposed = false;
  Timer? _clock;

  /// notifyListeners, silenced after dispose: the audio service's
  /// detach can land a stop() after the owner has disposed us, and a
  /// disposed program has nothing left to announce.
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// The stream could not be loaded (offline, dead URL): the card
  /// falls back to its quiet "connect to listen" line.
  bool get failed => _failed;
  bool get loading => _loading;

  @override
  String get id => 'ghanta-naadam-brief';
  @override
  String get detail => artist;
  @override
  List<String> get queueTitles => [title];
  @override
  int get queueIndex => 0;
  @override
  bool get playing => _playing;
  @override
  bool get finished => _finished;
  @override
  Duration get position => _player?.position ?? Duration.zero;
  @override
  Duration get duration => _player?.duration ?? Duration.zero;

  @override
  Repeat get repeat => Repeat.none;
  @override
  set repeat(Repeat r) {}

  @override
  Future<void> setVolume(double v) async => _player?.setVolume(v);

  Future<bool> _ensurePlayer() async {
    if (_player != null) return true;
    final f = _playerFactory;
    if (f == null) {
      _failed = true;
      return false;
    }
    _loading = true;
    _notify();
    try {
      final p = f();
      await p.load(url);
      _player = p;
      _failed = false;
      return true;
    } catch (_) {
      _failed = true;
      return false;
    } finally {
      _loading = false;
      _notify();
    }
  }

  @override
  Future<void> play() async {
    if (_finished) {
      await _player?.seek(Duration.zero);
      _finished = false;
    }
    if (!await _ensurePlayer()) {
      _notify();
      return;
    }
    await _player!.play();
    _playing = true;
    _startClock();
    _notify();
  }

  @override
  Future<void> pause() async {
    await _player?.pause();
    _playing = false;
    _stopClock();
    _notify();
  }

  @override
  Future<void> next() async {}
  @override
  Future<void> previous() async {}
  @override
  Future<void> skipTo(int index) async {}

  @override
  Future<void> seek(Duration d) async => _player?.seek(d);

  @override
  Future<void> stop() async {
    _stopClock();
    _playing = false;
    await _player?.pause();
    _notify();
  }

  void _startClock() {
    _clock?.cancel();
    _clock = Timer.periodic(tick, (_) {
      final p = _player;
      if (p == null) return;
      if (p.completed) {
        _stopClock();
        _playing = false;
        _finished = true;
        _notify();
        onFinished?.call();
        return;
      }
      _notify();
    });
  }

  void _stopClock() {
    _clock?.cancel();
    _clock = null;
  }

  @override
  void dispose() {
    _disposed = true;
    _stopClock();
    _player?.dispose();
    super.dispose();
  }
}
