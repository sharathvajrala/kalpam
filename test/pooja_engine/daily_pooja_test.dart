import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/core/audio/kalpam_audio.dart';
import 'package:kalpam/core/audio/sequence_program.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/features/sannidhanam/pooja_setup_screen.dart';
import 'package:kalpam/pooja_engine/pooja_session.dart';
import 'package:kalpam/pooja_engine/sanctum_bridge.dart';

import '../core/audio/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PackRepository repo;
  setUpAll(() async => repo = await PackRepository.load((p) => File(p).readAsString()));

  test('the Sannidhanam offers three poojas, in order: Archana, Daily Pooja, Guruswamy Nitya Pooja', () {
    final c = PoojaChoices.of(repo, repo.deities['ayyappa']!);
    expect([for (final x in c) x.id], [PoojaChoices.archanaId, PoojaChoices.dailyId, PoojaChoices.guruswamyId]);
    final daily = c[1].vidhanam;
    expect(daily.steps.length, 36);
    expect(daily.steps[23].upachara, 'archana');
    expect(daily.steps[23].voice.uri, endsWith('.archana_16'));
    expect(daily.steps.map((s) => s.voice.uri), isNot(contains(endsWith('.step_24'))));
    final gs = c[2].vidhanam;
    expect(gs.steps[23].voice.uri, endsWith('.step_24'), reason: 'the Guruswamy Nitya Pooja is unchanged');
  });

  test('Daily Pooja: one gapless queue, each file once, the sanctum follows it, the pause is the 5 s WAV', () async {
    final d = repo.deities['ayyappa']!;
    final daily = PoojaChoices.of(repo, d)[1].vidhanam;
    final fake = FakeSequence();
    final bridge = SanctumBridge();
    final s = PoojaSession(
      deity: d,
      vidhanam: daily,
      mode: PoojaMode.handsOn,
      bridge: bridge,
      lang: 'te',
      devoteeName: 'రాము',
      gotra: 'భారద్వాజ',
      sequencePlayer: () => fake,
      resolve: (m) => m.uri,
    );
    expect(s.sequenced, isTrue);
    await s.start();
    final q = fake.assets;
    expect(q.toSet().length, q.length, reason: 'no file twice');
    // Saranam x3 opens the Sankalpam (founder, 29 Nov 2026).
    expect(q.take(7).map((a) => a.split('.').last).toList(), ['step_01', 'step_02', 'step_03', 'step_04', 'opening', 'step_05a', 'step_05_prompt']);
    expect(q[7], pauseAsset);
    expect(q[8], endsWith('.step_05b'));
    expect(q.where((a) => a.endsWith('.archana_16')).length, 1);
    expect(q.where((a) => a.endsWith('.step_24')), isEmpty);
    expect(q.length, 40, reason: '35 steps + opening, 05a, prompt, pause, 05b');
    final seen = <int>[s.stepIndex];
    var paused = false;
    s.addListener(() {
      if (seen.isEmpty || seen.last != s.stepIndex) seen.add(s.stepIndex);
      if (s.namePause) paused = true;
    });
    for (var i = 0; i < q.length && s.status != PoojaStatus.completed; i++) {
      fake.advance(const Duration(seconds: 3));
      await Future<void>.delayed(const Duration(milliseconds: 70));
      if (q[i] == pauseAsset) {
        // D16: during the pause only the bell and shankham sound.
        expect(s.offer('deepam'), isFalse);
      }
    }
    await Future<void>.delayed(const Duration(milliseconds: 120));
    expect(paused, isTrue);
    expect(s.status, PoojaStatus.completed);
    expect(seen.first, 0);
    expect(seen.toSet().length, 36, reason: 'the sanctum showed every step');
    expect(bridge.sentLog.where((m) => m.contains('"autoPerform"')).length, 36);
    s.dispose();
  });

  test('Daily Pooja Stop: the queue pauses, nothing is done; Resume carries on mid-segment', () async {
    final d = repo.deities['ayyappa']!;
    final daily = PoojaChoices.of(repo, d)[1].vidhanam;
    final fake = FakeSequence(lengthOf: (_) => const Duration(seconds: 30));
    final s = PoojaSession(
      deity: d,
      vidhanam: daily,
      mode: PoojaMode.handsOn,
      bridge: SanctumBridge(),
      lang: 'te',
      sequencePlayer: () => fake,
      resolve: (m) => m.uri,
    );
    await s.start();
    fake.advance(const Duration(seconds: 12));
    expect(s.canSeek, isTrue);
    await s.seekVoice(10);
    expect(fake.position, const Duration(seconds: 22));
    await s.seekVoice(10);
    expect(fake.position, const Duration(seconds: 29, milliseconds: 700), reason: 'clamped inside the recording');
    expect(fake.index, 0, reason: 'never jumps a step');
    await s.seekVoice(-10);
    expect(fake.position, const Duration(seconds: 19, milliseconds: 700));
    s.stop();
    await Future<void>.delayed(Duration.zero);
    expect(s.status, PoojaStatus.stopped);
    expect(fake.playingNow, isFalse);
    expect(s.stepIndex, 0);
    s.resume();
    await Future<void>.delayed(Duration.zero);
    expect(fake.playingNow, isTrue);
    expect(fake.position, const Duration(seconds: 19, milliseconds: 700), reason: 'resumes mid-segment');
    s.mode = PoojaMode.watch;
    expect(s.canSeek, isFalse, reason: 'no ±10 s in Watch Mode');
    s.dispose();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(KalpamAudio.instance.debugNowPlaying(), 'idle');
  });

  test('watchdog: a recording that never ends moves on by itself after its length + grace', () async {
    final fake = FakeSequence(lengthOf: (_) => const Duration(milliseconds: 100));
    SequenceProgram.watchdogGrace = const Duration(milliseconds: 100);
    final p = SequenceProgram(
      id: 'ritual:watchdog',
      segments: const [
        Segment(id: 'a', title: 'a', asset: 'a.mp3'),
        Segment(id: 'b', title: 'b', asset: 'b.mp3'),
      ],
      title: 't',
      artist: 'x',
      player: () => fake,
    );
    await p.play();
    // The player is stuck: no time passes in it.
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(p.log.any((l) => l.contains('watchdog #1')), isTrue);
    expect(p.queueIndex, 1);
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(p.finished, isTrue, reason: 'no tap is ever needed to move on');
    SequenceProgram.watchdogGrace = const Duration(seconds: 15);
    p.dispose();
  });
}
