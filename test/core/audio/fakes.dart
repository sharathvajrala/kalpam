import 'package:kalpam/core/audio/audio_program.dart';
import 'package:kalpam/core/audio/sequence_program.dart';
import 'package:kalpam/core/content/localized.dart';
import 'package:kalpam/core/content/models.dart';

TextLine line(String s) => TextLine(id: s, script: s, translit: s, meaning: const LocalizedText({}));

class FakeSpeaker implements Speaker {
  FakeSpeaker({this.speech = const Duration(milliseconds: 4)});
  final Duration speech;
  final spoken = <String>[];
  int stops = 0;
  @override
  Future<void> line(TextLine line, {required String lang}) async {
    spoken.add(line.script);
    await Future<void>.delayed(speech);
  }

  @override
  Future<void> stop() async => stops++;
}

class FakeTrack implements TrackPlayer {
  FakeTrack(this.length);
  final Duration length;
  final _w = Stopwatch();
  Duration _base = Duration.zero;
  bool playingNow = false;
  @override
  Future<Duration?> load(String assetPath) async => length;
  @override
  Future<void> play() async {
    playingNow = true;
    _w.start();
  }

  @override
  Future<void> pause() async {
    playingNow = false;
    _w.stop();
  }

  @override
  Future<void> seek(Duration d) async {
    _base = d;
    _w.reset();
  }

  double volume = 1;
  @override
  Future<void> setVolume(double v) async => volume = v;
  @override
  Duration? get duration => length;

  /// Jumps time forward (simulates audio playing while locked).
  void skipAhead(Duration d) => _base += d;

  @override
  Duration get position {
    final p = _base + _w.elapsed;
    return p > length ? length : p;
  }

  @override
  bool get completed => position >= length;
  @override
  Future<void> dispose() async {}
}

Future<void> until(bool Function() ok, {Duration timeout = const Duration(seconds: 3)}) async {
  final w = Stopwatch()..start();
  while (!ok()) {
    if (w.elapsed > timeout) throw StateError('condition not met in $timeout');
    await Future<void>.delayed(const Duration(milliseconds: 2));
  }
}

/// A gapless queue on a virtual clock: [advance] plays time forward
/// across segment joins (tests drive it; nothing runs on the real clock).
class FakeSequence implements SequencePlayer {
  FakeSequence({Duration Function(String asset)? lengthOf}) : lengthOf = lengthOf ?? ((_) => const Duration(seconds: 3));
  final Duration Function(String asset) lengthOf;
  List<String> assets = const [];
  final List<Duration> lengths = [];
  Duration _t = Duration.zero;
  bool playingNow = false;
  int loads = 0;

  @override
  Future<void> load(List<String> a) async {
    loads++;
    assets = a;
    lengths
      ..clear()
      ..addAll(a.map(lengthOf));
  }

  Duration get _total => lengths.fold(Duration.zero, (x, y) => x + y);
  Duration _startOf(int i) => lengths.take(i).fold(Duration.zero, (x, y) => x + y);

  /// Plays [d] of audio (only while playing).
  void advance(Duration d) {
    if (!playingNow) return;
    _t += d;
    if (_t > _total) _t = _total;
  }

  @override
  Future<void> play() async => playingNow = true;
  @override
  Future<void> pause() async => playingNow = false;
  @override
  Future<void> seek(Duration position, {int? index}) async => _t = _startOf(index ?? this.index) + position;
  double volume = 1;
  @override
  Future<void> setVolume(double v) async => volume = v;

  @override
  int get index {
    for (var i = 0; i < lengths.length; i++) {
      if (_t < _startOf(i + 1)) return i;
    }
    return lengths.isEmpty ? 0 : lengths.length - 1;
  }

  @override
  Duration get position => _t - _startOf(index);
  @override
  Duration? durationOf(int i) => i >= 0 && i < lengths.length ? lengths[i] : null;
  @override
  bool get completed => lengths.isNotEmpty && _t >= _total;
  @override
  Future<void> dispose() async {}
}
