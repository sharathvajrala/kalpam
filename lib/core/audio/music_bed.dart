import 'dart:async';

import 'package:flutter/foundation.dart';

/// The soft devotional bed under spoken chanting and guided ritual steps:
/// a seamless loop at ~15-20% volume, faded in at the start and out at the
/// end, voice always on top. Settings: on/off (default on) and volume.
///
/// Owners [hold] the bed (a chant program while it speaks, the ritual
/// screen for its whole run, the Sannidhanam while a pooja is active) and
/// [release] it; it fades out when the last owner lets go. While the bed is
/// switched off it keeps the same loop running at zero volume so iOS keeps
/// the app's audio session (and the chant) alive on the lock screen.
enum BedTrack { drone, om }

/// The looping player (just_audio in the app, a fake in tests).
abstract class BedPlayer {
  Future<void> load(String assetPath);
  Future<void> setVolume(double v);
  Future<void> play();
  Future<void> pause();
  Future<void> dispose();
}

class MusicBed extends ChangeNotifier {
  MusicBed({this.playerFactory, this.fadeIn = const Duration(milliseconds: 2500), this.fadeOut = const Duration(milliseconds: 1800)});

  static MusicBed instance = MusicBed();

  /// Default and range of the bed volume (fraction of full scale).
  static const defaultVolume = 0.18;
  static const maxVolume = 0.35;

  static const assets = {
    BedTrack.drone: 'assets/audio/bed/tanpura-drone.wav',
    BedTrack.om: 'assets/audio/om-chanting.mp3',
  };

  BedPlayer Function()? playerFactory;
  final Duration fadeIn, fadeOut;

  bool enabled = true;
  double volume = defaultVolume;
  BedTrack track = BedTrack.drone;

  /// Tracks whose file is in this build (Om chanting needs its MP3).
  Set<BedTrack> available = {BedTrack.drone};

  final Set<Object> _owners = {};
  bool _suspended = false;
  BedPlayer? _player;
  String? _loaded;
  double _level = 0;
  Timer? _fade;
  bool _running = false;

  bool get active => _owners.isNotEmpty && !_suspended;
  bool get running => _running;

  /// Current output level (0..volume), for tests and the debug overlay.
  double get level => _level;

  double get _target => enabled ? volume : 0;

  void configure({bool? enabled, double? volume, BedTrack? track}) {
    if (enabled != null) this.enabled = enabled;
    if (volume != null) this.volume = volume.clamp(0, maxVolume);
    if (track != null) this.track = available.contains(track) ? track : BedTrack.drone;
    if (_running) {
      if (_loaded != assets[this.track]) {
        unawaited(_restart());
      } else {
        _rampTo(_target, const Duration(milliseconds: 400));
      }
    }
    notifyListeners();
  }

  Future<void> hold(Object owner) async {
    _owners.add(owner);
    await _update();
  }

  Future<void> release(Object owner) async {
    _owners.remove(owner);
    await _update();
  }

  /// Lock-screen / call pause: everything goes quiet, owners are kept.
  Future<void> suspend() async {
    _suspended = true;
    await _update();
  }

  Future<void> resume() async {
    _suspended = false;
    await _update();
  }

  Future<void> _update() async {
    if (active && !_running) {
      await _start();
    } else if (!active && _running) {
      _stop();
    }
    notifyListeners();
  }

  Future<BedPlayer?> _ensure() async {
    final f = playerFactory;
    if (f == null) return null;
    final p = _player ??= f();
    final a = assets[track]!;
    if (_loaded != a) {
      await p.load(a);
      _loaded = a;
    }
    return p;
  }

  Future<void> _start() async {
    _running = true;
    try {
      final p = await _ensure();
      _level = 0;
      await p?.setVolume(0);
      await p?.play();
    } catch (e) {
      debugPrint('KALPAM_BED start failed: $e');
    }
    if (active) _rampTo(_target, fadeIn);
  }

  void _stop() {
    _running = false;
    _rampTo(0, fadeOut, then: () {
      if (!_running) unawaited(_player?.pause());
    });
  }

  Future<void> _restart() async {
    _fade?.cancel();
    await _player?.pause();
    _running = false;
    await _update();
  }

  void _rampTo(double to, Duration over, {VoidCallback? then}) {
    _fade?.cancel();
    if (playerFactory == null) {
      // No player (tests, web previews): settle at once, no timers.
      _level = to;
      then?.call();
      return;
    }
    final from = _level;
    final steps = (over.inMilliseconds / 50).ceil().clamp(1, 1000);
    var n = 0;
    _fade = Timer.periodic(const Duration(milliseconds: 50), (t) {
      n++;
      // Equal-power-ish curve: gentle at the start of a fade in.
      final x = n / steps;
      _level = from + (to - from) * (to > from ? x * x : 1 - (1 - x) * (1 - x));
      unawaited(_player?.setVolume(_level));
      if (n >= steps) {
        t.cancel();
        _level = to;
        then?.call();
      }
    });
  }

  @override
  void dispose() {
    _fade?.cancel();
    unawaited(_player?.dispose());
    super.dispose();
  }
}
