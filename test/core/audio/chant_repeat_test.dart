// Build-21 audit R5 / brief item 2: the ×N selector in the Grantham chant
// player plays a RECORDED chant exactly N times and counts "k / N", the way
// Bhajans already does (founder rule: the selector works exactly as labelled).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/core/audio/audio_program.dart';
import 'package:kalpam/core/chant/chant_engine.dart';
import 'package:kalpam/core/content/pack_repository.dart';

import 'fakes.dart';

class _CountingTrack extends FakeTrack {
  _CountingTrack(super.length);
  int starts = 0, rewinds = 0;
  @override
  Future<void> play() {
    starts++;
    return super.play();
  }

  @override
  Future<void> seek(Duration d) {
    if (d == Duration.zero) rewinds++;
    return super.seek(d);
  }
}

void main() {
  late PackRepository repo;
  setUpAll(() async => repo = await PackRepository.load((p) => File(p).readAsString()));

  ChantProgram moola(_CountingTrack track) {
    final st = repo.stotras['moola_mantram_ayyappa']!;
    return ChantProgram(
      id: 'stotra:${st.id}#0',
      engine: ChantEngine(lines: st.lines),
      title: 'Moola mantram',
      artist: 'Ayyappa',
      lang: 'te',
      recordingAsset: 'assets/audio/guruswamy/moola.mp3',
      player: () => track,
      tick: const Duration(milliseconds: 2),
    );
  }

  test('moola mantram ×11 plays the recording 11 times and the counter reaches 11 / 11', () async {
    final track = _CountingTrack(const Duration(milliseconds: 25));
    final p = moola(track)
      ..maxPasses = 11
      ..pass = 1;
    final seen = <int>{};
    p.addListener(() => seen.add(p.pass));
    var finished = 0;
    p.onFinished = () => finished++;
    await p.play();
    await until(() => p.finished, timeout: const Duration(seconds: 5));
    expect(p.pass, 11, reason: 'counter reaches 11 / 11');
    expect(seen, containsAll(List.generate(11, (i) => i + 1)), reason: 'k / N shown for every pass');
    expect(track.rewinds, 10, reason: 'the recording went back to its start 10 times: 11 plays');
    expect(finished, 1, reason: 'then it stops by itself, once');
    expect(p.playing, isFalse);
    // Playing again starts a fresh count from 1.
    await p.play();
    expect(p.pass, 1);
    await p.stop();
    p.dispose();
  });

  test('×1 plays the recording once, then stops', () async {
    final track = _CountingTrack(const Duration(milliseconds: 25));
    final p = moola(track);
    await p.play();
    await until(() => p.finished, timeout: const Duration(seconds: 3));
    expect(track.rewinds, 0);
    expect(p.pass, 1);
    p.dispose();
  });
}
