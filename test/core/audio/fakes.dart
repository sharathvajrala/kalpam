import 'package:kalpam/core/audio/audio_program.dart';
import 'package:kalpam/core/audio/music_bed.dart';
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

class FakeBedPlayer implements BedPlayer {
  String? loaded;
  double volume = -1;
  bool playing = false;
  @override
  Future<void> load(String assetPath) async => loaded = assetPath;
  @override
  Future<void> setVolume(double v) async => volume = v;
  @override
  Future<void> play() async => playing = true;
  @override
  Future<void> pause() async => playing = false;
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
