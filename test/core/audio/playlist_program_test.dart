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

  test('loop all wraps to the first bhajan', () async {
    final sp = FakeSpeaker();
    final p = list(sp)..repeat = Repeat.all;
    await p.play();
    await until(() => sp.spoken.length >= 7);
    expect(sp.spoken[6], '0-a');
    await p.pause();
  });

  test('repeat one replays the current bhajan', () async {
    final sp = FakeSpeaker();
    final p = list(sp)..repeat = Repeat.one;
    await p.play();
    await until(() => sp.spoken.length >= 4);
    expect(sp.spoken.take(4), ['0-a', '0-b', '0-a', '0-b']);
    await p.pause();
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
