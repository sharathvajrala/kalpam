/// One continuous, gapless sequence of recordings (founder's playback
/// contract, 29 Nov 2026): the morning ritual's Sankalpam, the exact
/// 5.0-second name pause, the Archana, the closing slot and the day's song
/// play as ONE queue that runs to the end by itself.
///
/// * Every segment is loaded up front, so the next file is always preloaded
///   and joins have no dead air (just_audio's gapless playlist).
/// * Repeat and shuffle are always off; [repeat] cannot be changed.
/// * The name pause is a bundled 5.000-second silent WAV, so its length is
///   exact and does not depend on a timer or a frame.
/// * The queue and every segment start are logged with timestamps
///   (`KALPAM_QUEUE`, `KALPAM_SEQ`) for the playback proof.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import 'audio_program.dart';

/// The exact 5.0 s Sankalpam name pause (founder decision, 29 Nov 2026).
const pauseAsset = 'assets/audio/pause-5s.wav';
const namePauseDuration = Duration(seconds: 5);

/// One part of the queue.
class Segment {
  const Segment({required this.id, required this.title, required this.asset});
  final String id;
  final String title;
  final String asset;
  bool get isPause => asset == pauseAsset;
}

/// The gapless player behind a [SequenceProgram] (just_audio in the app, a
/// fake in tests).
abstract class SequencePlayer {
  /// Loads every asset as one gapless queue with repeat and shuffle off.
  Future<void> load(List<String> assets);
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration position, {int? index});

  /// 1.0 normal; a notification ping dips it for a moment.
  Future<void> setVolume(double v);

  /// Index of the segment playing now.
  int get index;
  Duration get position;

  /// Duration of segment [i], once known.
  Duration? durationOf(int i);

  /// True once the last segment has played out.
  bool get completed;
  Future<void> dispose();
}

/// Test seam: replaces the gapless player.
SequencePlayer Function()? debugSequencePlayer;

class SequenceProgram extends AudioProgram {
  SequenceProgram({
    required this.id,
    required List<Segment> segments,
    required this.title,
    required this.artist,
    required SequencePlayer Function() player,
    this.tick = const Duration(milliseconds: 50),
  }) : segments = QueueGuard.once(id, segments, (s) => s.asset),
       _player = player();

  @override
  final String id;
  final List<Segment> segments;
  @override
  final String title;
  @override
  final String artist;
  final Duration tick;
  final SequencePlayer _player;

  /// Called when a segment starts (index), on the clock, also when locked.
  void Function(int index)? onSegment;

  bool _loaded = false;
  bool _playing = false;
  bool _finished = false;
  bool _finishedReported = false;
  bool _audible = false;
  int _index = 0;
  Timer? _clock;
  final _since = Stopwatch();
  final List<String> log = [];

  Segment get segment => segments[_index];

  /// Where the current segment is (for the Archana's name-by-name display).
  Duration get segmentPosition => _player.position;
  Duration? get segmentDuration => _player.durationOf(_index);

  /// Length of segment [i] (playback proof: join = next start - this end).
  Duration? durationOf(int i) => _player.durationOf(i);

  void _log(String line) {
    final s = 'KALPAM_SEQ $id +${_since.elapsedMilliseconds}ms $line';
    log.add(s);
    debugPrint(s);
  }

  Future<void> _ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    debugPrint(
      'KALPAM_QUEUE $id repeat=off shuffle=off ${segments.length} segments: '
      '${[for (final (i, s) in segments.indexed) '${i + 1}.${s.id}'].join(' ')}',
    );
    await _player.load([for (final s in segments) s.asset]);
  }

  @override
  String get detail => segment.title;
  @override
  List<String> get queueTitles => [for (final s in segments) s.title];
  @override
  int get queueIndex => _index;
  @override
  bool get playing => _playing;
  @override
  bool get finished => _finished;
  @override
  Duration get position => _player.position;
  @override
  Duration get duration => _player.durationOf(_index) ?? Duration.zero;

  /// Repeat is always off in these flows (founder contract): setting it
  /// does nothing.
  @override
  Repeat get repeat => Repeat.none;
  @override
  set repeat(Repeat r) {}

  void _startClock() {
    _clock?.cancel();
    _clock = Timer.periodic(tick, (_) => _onTick());
  }

  /// Watchdog margin (founder brief, 29 Nov 2026): no segment holds the
  /// queue longer than its length + 15 s of playing time.
  static Duration watchdogGrace = const Duration(seconds: 15);
  Duration _segPlayed = Duration.zero;

  /// Stall guard (build 20 defect): while playing, the position must move.
  /// When it has not moved for [stallAfter], the player is nudged to go on
  /// from the SAME position (never the start of the step); after
  /// [stallNudges] nudges with no movement the queue moves to the next
  /// segment. The name pause is a fixed 5.0 s: it is never held longer
  /// than [pauseCap].
  static Duration stallAfter = const Duration(seconds: 4);
  static int stallNudges = 2;
  static Duration pauseCap = const Duration(milliseconds: 6000);
  Duration _still = Duration.zero;
  int _nudges = 0;
  int _lastPos = -1;

  void _onTick() {
    if (_player.completed) {
      _end();
      return;
    }
    if (_playing) {
      _segPlayed += tick;
      if (segments[_index].isPause && _segPlayed > pauseCap && _player.index == _index) {
        _log('pause #${_index + 1} held ${_segPlayed.inMilliseconds}ms: going on to the next segment by itself');
        _segPlayed = Duration.zero;
        if (_index + 1 >= segments.length) {
          unawaited(_player.pause());
          _end();
        } else {
          unawaited(_goTo(_index + 1, reason: 'pause-cap'));
        }
        return;
      }
      final now = _player.position.inMilliseconds;
      if (now == _lastPos && _player.index == _index) {
        _still += tick;
        if (_still >= stallAfter) {
          _still = Duration.zero;
          if (_nudges < stallNudges) {
            _nudges++;
            _log('stall #${_index + 1} ${segments[_index].id} at ${now}ms: resuming from the same position (nudge $_nudges)');
            unawaited(_player.seek(Duration(milliseconds: now), index: _index).then((_) => _player.play()));
          } else if (_index + 1 >= segments.length) {
            _log('stall #${_index + 1} ${segments[_index].id} at ${now}ms: last segment, ending');
            unawaited(_player.pause());
            _end();
            return;
          } else {
            _log('stall #${_index + 1} ${segments[_index].id} at ${now}ms: moving on to the next segment');
            _nudges = 0;
            unawaited(_goTo(_index + 1, reason: 'stall'));
            return;
          }
        }
      } else {
        _still = Duration.zero;
        _lastPos = now;
      }
      final len = _player.durationOf(_index) ?? (segments[_index].isPause ? namePauseDuration : null);
      if (len != null && _segPlayed > len + watchdogGrace) {
        _log(
          'watchdog #${_index + 1} ${segments[_index].id}: no end after ${_segPlayed.inMilliseconds}ms '
          '(length ${len.inMilliseconds}ms), moving on by itself',
        );
        _segPlayed = Duration.zero;
        if (_index + 1 >= segments.length) {
          unawaited(_player.pause());
          _end();
        } else {
          unawaited(_goTo(_index + 1));
        }
        return;
      }
    }
    final pos = _player.position.inMilliseconds;
    if (!_audible && pos > 0) {
      // The first sound: the Play tap to here is the start-up time; the
      // segment really began [pos] ms before this tick.
      _audible = true;
      _log('audible #${_player.index + 1} at=${_since.elapsedMilliseconds - pos}ms');
    }
    final i = _player.index;
    if (i != _index) {
      _index = i;
      _segPlayed = Duration.zero;
      _nudges = 0;
      _still = Duration.zero;
      // at= the real start (this tick minus how far the segment already is),
      // so joins are measured without the 50 ms tick.
      _log('start #${i + 1} ${segments[i].id} at=${_since.elapsedMilliseconds - pos}ms');
      onSegment?.call(i);
      notifyListeners();
    }
  }

  void _end() {
    _clock?.cancel();
    _clock = null;
    _playing = false;
    if (!_finished) {
      _finished = true;
      _log('end of queue');
    }
    notifyListeners();
    if (!_finishedReported) {
      _finishedReported = true;
      onFinished?.call();
    }
  }

  @override
  Future<void> play() async {
    if (_finished || _playing) return;
    await _ensureLoaded();
    if (!_since.isRunning) {
      _since.start();
      _log('start #1 ${segments.first.id}');
      onSegment?.call(0);
    }
    _playing = true;
    _startClock();
    notifyListeners();
    await _player.play();
  }

  @override
  Future<void> pause() async {
    if (!_playing) return;
    _playing = false;
    _clock?.cancel();
    _clock = null;
    _log('paused in #${_index + 1}');
    notifyListeners();
    await _player.pause();
  }

  @override
  Future<void> setVolume(double v) => _player.setVolume(v);

  Future<void> _goTo(int i, {String reason = 'skip'}) async {
    if (i < 0 || i >= segments.length) return;
    await _ensureLoaded();
    await _player.seek(Duration.zero, index: i);
    _index = i;
    _segPlayed = Duration.zero;
    _nudges = 0;
    _still = Duration.zero;
    _lastPos = -1;
    _log('${reason == 'skip' ? 'skip to' : 'start'} #${i + 1} ${segments[i].id}${reason == 'skip' ? '' : ' ($reason)'}');
    if (_playing) unawaited(_player.play());
    onSegment?.call(i);
    notifyListeners();
  }

  @override
  Future<void> next() => _goTo(_index + 1);
  @override
  Future<void> previous() => _goTo(_index - 1);
  @override
  Future<void> skipTo(int index) => _goTo(index);
  @override
  Future<void> seek(Duration d) => _player.seek(d, index: _index);

  /// ±10 s works on a Guruswamy recording, not on the silent pause.
  bool get canSeek => !segment.isPause && !_finished;

  /// ±10 s (founder addendum 2): inside the current recording, clamped;
  /// never jumps a segment. The next segment starts at this one's real end.
  Future<void> seekBy(Duration d) async {
    if (!canSeek) return;
    final len = _player.durationOf(_index);
    var to = _player.position + d;
    if (len != null && to > len - const Duration(milliseconds: 300)) to = len - const Duration(milliseconds: 300);
    if (to < Duration.zero) to = Duration.zero;
    // Seeking back replays audio: the watchdog counts what is left.
    _segPlayed = to;
    await _player.seek(to, index: _index);
    _log('seek ${d.isNegative ? '' : '+'}${d.inSeconds}s in #${_index + 1} to ${to.inMilliseconds}ms');
    notifyListeners();
  }

  @override
  Future<void> stop() async {
    await pause();
  }

  @override
  void dispose() {
    _clock?.cancel();
    unawaited(_player.dispose());
    super.dispose();
  }
}
