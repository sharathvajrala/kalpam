import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/core/audio/audio_program.dart';
import 'package:kalpam/core/chant/chant_engine.dart';

import 'fakes.dart';

void main() {
  PlaylistProgram list(FakeSpeaker sp) => PlaylistProgram(
        id: 'pl',
        titles: const ['one', 'two', 'three'],
        artists: const ['Rama', 'Rama', 'Shiva'],
        build: (i) => ChantProgram(
          id: 'b$i',
          engine: ChantEngine(lines: [line('$i-a'), line('$i-b')]),
          title: 'b$i',
          artist: 'x',
          lang: 'te',
          speaker: sp,
          pauseAfterLine: const Duration(milliseconds: 2),
          tick: const Duration(milliseconds: 5),
        ),
      );

  test('queue auto-advances to the end', () async {
    final sp = FakeSpeaker();
    final p = list(sp);
    var done = 0;
    p.onFinished = () => done++;
    await p.play();
    await until(() => p.finished);
    expect(sp.spoken, ['0-a', '0-b', '1-a', '1-b', '2-a', '2-b']);
    expect(done, 1);
    expect(p.queueIndex, 2);
    expect(p.artist, 'Shiva');
  });

  test('repetition guard: no repeat mode replays a bhajan; the queue ends once', () async {
    for (final r in [Repeat.all, Repeat.one]) {
      final sp = FakeSpeaker();
      final p = list(sp)..repeat = r;
      expect(p.repeat, Repeat.none, reason: 'repeat modes are gone');
      await p.play();
      await until(() => p.finished);
      expect(sp.spoken, ['0-a', '0-b', '1-a', '1-b', '2-a', '2-b']);
    }
  });

  test('repetition guard: a file already played is skipped on auto-advance, and logged', () async {
    final sp = FakeSpeaker();
    final files = ['x.mp3', 'y.mp3', 'x.mp3'];
    final p = PlaylistProgram(
      id: 'dupe',
      titles: const ['one', 'two', 'three'],
      artists: const ['a', 'a', 'a'],
      build: (i) => ChantProgram(
        id: 'b$i', engine: ChantEngine(lines: [line('$i-a')]), title: 'b$i', artist: 'x', lang: 'te',
        speaker: sp, recordingAsset: files[i], player: () => FakeTrack(const Duration(milliseconds: 40)),
        pauseAfterLine: const Duration(milliseconds: 2), tick: const Duration(milliseconds: 5),
      ),
    );
    QueueGuard.log.clear();
    final visited = <int>{};
    p.addListener(() => visited.add(p.queueIndex));
    await p.play();
    await until(() => p.finished);
    expect(visited, {0, 1}, reason: 'x.mp3 never plays a second time');
    expect(QueueGuard.log.single, contains('KALPAM_REPEAT_BLOCKED playlist:dupe x.mp3'));
    expect(QueueGuard.once('q', ['a', 'b', 'a'], (s) => s), ['a', 'b']);
  });

  test('next / previous / skipTo move through the queue', () async {
    final sp = FakeSpeaker(speech: const Duration(milliseconds: 30));
    final p = list(sp);
    await p.play();
    await p.next();
    expect(p.queueIndex, 1);
    expect(p.playing, isTrue);
    await p.previous();
    expect(p.queueIndex, 0);
    await p.skipTo(2);
    expect(p.queueIndex, 2);
    await p.pause();
  });
}
