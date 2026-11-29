import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/core/audio/audio_program.dart';

import 'fakes.dart';

/// The Bhajans ×11 / ×21 / ×108 selector (founder, 29 Nov 2026): ×N plays
/// the recording exactly N times and then stops; no count loops forever.
void main() {
  late List<FakeTrack> tracks;
  PlaylistProgram one() => PlaylistProgram(
    id: 'pl',
    titles: const ['Harivarasanam'],
    artists: const ['Ayyappa'],
    build: (i) => recordingProgram(
      id: 'b$i',
      title: 'b$i',
      artist: 'x',
      lang: 'te',
      asset: 'assets/audio/x.mp3',
      player: () {
        final t = FakeTrack(const Duration(milliseconds: 40));
        tracks.add(t);
        return t;
      },
    ),
  )..repeat = Repeat.one;

  setUp(() => tracks = []);

  test('×11 plays the song 11 times on one loaded track, then stops', () async {
    final p = one()..passes = 11;
    final passes = <int>{};
    p.addListener(() => passes.add(p.pass));
    var done = 0;
    p.onFinished = () => done++;
    await p.play();
    await until(() => p.finished, timeout: const Duration(seconds: 10));
    expect(p.pass, 11);
    expect(passes, containsAll(List.generate(11, (i) => i + 1)));
    expect(p.playing, isFalse);
    expect(done, 1);
    expect(tracks, hasLength(1), reason: 'seamless: the same track loops, no reload');
    // Play again starts a fresh ×11 from 1.
    await p.play();
    expect(p.pass, 1);
    await p.pause();
  });

  test('×21 and ×108 count exactly', () async {
    for (final n in [21, 108]) {
      final p = one()..passes = n;
      await p.play();
      await until(() => p.finished, timeout: const Duration(seconds: 30));
      expect(p.pass, n);
      p.dispose();
    }
  });

  test('no count chosen: loops until paused, never finishes', () async {
    final p = one();
    expect(p.passes, isNull);
    await p.play();
    await until(() => p.pass >= 4, timeout: const Duration(seconds: 5));
    expect(p.finished, isFalse);
    expect(p.playing, isTrue);
    expect(tracks, hasLength(1));
    await p.pause();
    expect(p.playing, isFalse);
  });

  test('choosing a count mid-song restarts the count at 1', () async {
    final p = one();
    await p.play();
    await until(() => p.pass >= 3, timeout: const Duration(seconds: 5));
    p.passes = 11;
    expect(p.pass, 1);
    p.passes = null;
    expect(p.finished, isFalse);
    await p.pause();
  });
}
