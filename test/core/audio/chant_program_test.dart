import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/core/audio/audio_program.dart';
import 'package:kalpam/core/chant/chant_engine.dart';

import 'fakes.dart';

void main() {
  ChantProgram voiced(List<String> names, FakeSpeaker sp, {int repeat = 1}) => ChantProgram(
        id: 't',
        engine: ChantEngine(lines: names.map(line).toList(), repeat: repeat),
        title: 'Archana',
        artist: 'Shiva',
        lang: 'te',
        speaker: sp,
        pauseAfterLine: const Duration(milliseconds: 3),
        tick: const Duration(milliseconds: 5),
      );

  test('voice-driven: each name is spoken in full, then a breath, then the next', () async {
    final sp = FakeSpeaker();
    final p = voiced(['a', 'b', 'c'], sp);
    var done = 0;
    p.onFinished = () => done++;
    await p.play();
    await until(() => p.finished);
    expect(sp.spoken, ['a', 'b', 'c']);
    expect(done, 1);
    expect(p.playing, isFalse);
    expect(p.wantsBed, isTrue);
  });

  test('a long utterance is never cut off by the line estimate', () async {
    final sp = FakeSpeaker(speech: const Duration(milliseconds: 60));
    final p = voiced(['x', 'y'], sp);
    await p.play();
    await Future<void>.delayed(const Duration(milliseconds: 30));
    expect(p.queueIndex, 0, reason: 'still on the first name while it is spoken');
    await until(() => p.finished);
    expect(sp.spoken, ['x', 'y']);
  });

  test('pause and resume re-read the current line; position survives', () async {
    final sp = FakeSpeaker(speech: const Duration(milliseconds: 20));
    final p = voiced(['a', 'b', 'c', 'd'], sp);
    await p.play();
    await until(() => p.queueIndex == 1);
    await p.pause();
    expect(p.playing, isFalse);
    expect(sp.stops, greaterThan(0));
    await Future<void>.delayed(const Duration(milliseconds: 40));
    expect(p.queueIndex, 1);
    await p.play();
    await until(() => p.finished);
    expect(sp.spoken, ['a', 'b', 'b', 'c', 'd']);
  });

  test('next / previous / skipTo jump the voice (lock-screen buttons)', () async {
    final sp = FakeSpeaker(speech: const Duration(milliseconds: 30));
    final p = voiced(['a', 'b', 'c', 'd'], sp);
    await p.play();
    await p.next();
    expect(p.queueIndex, 1);
    await p.skipTo(3);
    expect(p.queueIndex, 3);
    await p.previous();
    expect(p.queueIndex, 2);
    await until(() => p.finished);
    expect(sp.spoken.last, 'd');
  });

  test('japa counter keeps counting every repetition', () async {
    final sp = FakeSpeaker();
    final p = voiced(['om'], sp, repeat: 5);
    p.engine.countRepeatsOnMala = true;
    await p.play();
    await until(() => p.finished);
    expect(p.engine.japa.count, 5);
    expect(sp.spoken.length, 5);
  });

  test('repeat all loops the whole chant; repeat one stays on the line', () async {
    final sp = FakeSpeaker();
    final p = voiced(['a', 'b'], sp)..repeat = Repeat.all;
    await p.play();
    await until(() => sp.spoken.length >= 5);
    expect(sp.spoken.take(4), ['a', 'b', 'a', 'b']);
    await p.pause();

    final sp2 = FakeSpeaker();
    final q = voiced(['a', 'b'], sp2)..repeat = Repeat.one;
    await q.play();
    await until(() => sp2.spoken.length >= 3);
    expect(sp2.spoken.take(3), ['a', 'a', 'a']);
    await q.pause();
  });

  test('position and duration feed the seek bar; seek moves to the right line', () async {
    final sp = FakeSpeaker(speech: const Duration(milliseconds: 200));
    final p = voiced(['a', 'b', 'c', 'd'], sp);
    expect(p.duration, greaterThan(Duration.zero));
    await p.seek(Duration(milliseconds: p.duration.inMilliseconds * 3 ~/ 4 + 10));
    expect(p.queueIndex, 3);
    await p.play();
    expect(sp.spoken, ['d']);
    await p.stop();
  });

  test('a bundled recording plays instead of the voice; lines follow the audio', () async {
    final sp = FakeSpeaker();
    late FakeTrack track;
    final p = ChantProgram(
      id: 'r',
      engine: ChantEngine(lines: ['aaaa', 'bbbb', 'cccc', 'dddd'].map(line).toList()),
      title: 'Lingashtakam',
      artist: 'Shiva',
      lang: 'te',
      speaker: sp,
      recordingAsset: 'assets/audio/lingashtakam.mp3',
      player: () => track = FakeTrack(const Duration(seconds: 8)),
      tick: const Duration(milliseconds: 5),
    );
    var done = 0;
    p.onFinished = () => done++;
    await p.play();
    expect(p.usesRecording, isTrue);
    expect(p.wantsBed, isFalse);
    expect(p.duration, const Duration(seconds: 8));
    track.skipAhead(const Duration(milliseconds: 4100)); // locked for 4 s
    await until(() => p.queueIndex == 2);
    await p.next();
    expect(p.queueIndex, 3);
    expect(track.position.inMilliseconds, greaterThanOrEqualTo(6000));
    track.skipAhead(const Duration(seconds: 3));
    await until(() => p.finished);
    expect(done, 1);
    expect(sp.spoken, isEmpty, reason: 'no TTS when the recording exists');
  });
}
