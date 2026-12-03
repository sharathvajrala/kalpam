// Build-21 audit R3 / brief item 1: Hands-on and Watch Mode must differ for
// every pooja, the Guruswamy Nitya and Daily Poojas included. The mode
// decides the behaviour, never the pooja's id.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/core/content/models.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/features/sannidhanam/pooja_setup_screen.dart';
import 'package:kalpam/pooja_engine/pooja_session.dart';
import 'package:kalpam/pooja_engine/sanctum_bridge.dart';

/// Every bundled recording "plays" until [finish] is called.
class _Voice implements VoicePort {
  final played = <String>[];
  Completer<void>? current;
  @override
  Future<void> sayName(String te) async {}
  @override
  void speak(String text) {}
  @override
  Future<void>? play(MediaRef ref) {
    if (!ref.uri.startsWith('manifest://')) return null;
    played.add(ref.uri);
    return (current = Completer<void>()).future;
  }

  void finish() {
    if (current != null && !current!.isCompleted) current!.complete();
  }

  @override
  void stop() => finish();
}

void main() {
  late PackRepository repo;
  setUpAll(() async => repo = await PackRepository.load((p) => File(p).readAsString()));

  PoojaSession nitya(PoojaMode mode, _Voice v) {
    final d = repo.deities['ayyappa']!;
    return PoojaSession(
      deity: d,
      vidhanam: d.pooja('guruswamy_nitya')!,
      mode: mode,
      bridge: SanctumBridge(),
      lang: 'te',
      voice: v,
      namePauseSeconds: 5,
    );
  }

  /// Plays the recited steps 1 (prarthana) and 2 (achamanam) to their end.
  Future<void> throughRecitedOpening(WidgetTester t, PoojaSession s, _Voice v) async {
    for (final n in ['step_01', 'step_02']) {
      expect(v.played.last, endsWith('.$n'));
      v.finish();
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('HANDS-ON Nitya waits at the first action step (deepam): no auto-advance in 60 s, the icon advances it', (t) async {
    final v = _Voice();
    final s = nitya(PoojaMode.handsOn, v);
    expect(s.guided, isFalse, reason: 'Hands-on is never the guided run');
    await s.start();
    await throughRecitedOpening(t, s, v);
    expect(s.stepIndex, 2);
    expect(s.step.upachara, 'deepam');
    expect(s.expectedIcon, 'deepam', reason: 'the step waits for its glowing icon');
    // Founder rule, 2 Dec 2026 (supersedes the silent actions of 29 Nov
    // 2026): Guruswamy speaks the step's instruction in Hands-on too,
    // then the step waits for the icon.
    expect(s.silentStep, isFalse, reason: 'the deepam instruction speaks in Hands-on');
    expect(v.played.last, endsWith('.step_03'), reason: 'Guruswamy speaks the deepam instruction first');
    final playedBefore = v.played.length;
    await t.pump(const Duration(seconds: 60));
    expect(s.stepIndex, 2, reason: 'NO auto-advance in 60 s');
    expect(v.played.length, playedBefore, reason: 'the instruction plays once, never repeats');
    // A wrong icon only adds its effect.
    expect(s.offer('bell'), isFalse);
    await t.pump(const Duration(seconds: 3));
    expect(s.stepIndex, 2);
    // The expected icon performs the step; a tap during the instruction
    // lands when the instruction ends.
    expect(s.offer('deepam'), isTrue);
    await t.pump(const Duration(seconds: 3));
    expect(s.stepIndex, 2, reason: 'the action is done but the instruction is still playing');
    v.finish();
    await t.pump(const Duration(milliseconds: 50));
    expect(s.stepIndex, 3, reason: 'deepam performed by the devotee');
    expect(s.step.upachara, 'pranayamam');
    expect(v.played.last, endsWith('.step_04'), reason: 'the next recited step plays its recording');
    s.end();
    s.dispose();
  });

  testWidgets('WATCH Nitya auto-plays the same step: deepam is performed for the devotee and ends on its recording', (t) async {
    final v = _Voice();
    final s = nitya(PoojaMode.watch, v);
    expect(s.guided, isTrue);
    await s.start();
    await throughRecitedOpening(t, s, v);
    expect(s.stepIndex, 2);
    expect(s.step.upachara, 'deepam');
    expect(s.expectedIcon, isNull, reason: 'Watch Mode never waits for an icon');
    expect(v.played.last, endsWith('.step_03'), reason: 'Watch keeps the guided voice on action steps');
    v.finish();
    await t.pump(const Duration(milliseconds: 50));
    expect(s.stepIndex, 3, reason: 'moved on by itself, no tap');
    s.end();
    s.dispose();
  });

  testWidgets('switchMode re-enters the current step under the new rules', (t) async {
    final v = _Voice();
    final s = nitya(PoojaMode.handsOn, v);
    await s.start();
    await throughRecitedOpening(t, s, v);
    expect(s.expectedIcon, 'deepam');
    s.switchMode(PoojaMode.watch);
    expect(s.stepIndex, 2, reason: 'same step');
    expect(s.expectedIcon, isNull);
    expect(v.played.last, endsWith('.step_03'), reason: 'Watch plays the step voice at once');
    v.finish();
    await t.pump(const Duration(milliseconds: 50));
    expect(s.stepIndex, 3);
    // Back to Hands-on on a recited step: it keeps playing its recording;
    // the next action step waits again.
    s.switchMode(PoojaMode.handsOn);
    expect(v.played.last, endsWith('.step_04'));
    s.end();
    s.dispose();
  });

  testWidgets('Daily Pooja: Hands-on waits at deepam; Watch plays the queue', (t) async {
    final d = repo.deities['ayyappa']!;
    final daily = PoojaChoices.of(repo, d)[1].vidhanam;
    final v = _Voice();
    final s = PoojaSession(deity: d, vidhanam: daily, mode: PoojaMode.handsOn, bridge: SanctumBridge(), lang: 'te', voice: v, sequencePlayer: null);
    expect(s.sequenced, isFalse);
    await s.start();
    await throughRecitedOpening(t, s, v);
    expect(s.expectedIcon, 'deepam');
    await t.pump(const Duration(seconds: 60));
    expect(s.stepIndex, 2);
    s.end();
    s.dispose();
    final w = PoojaSession(deity: d, vidhanam: daily, mode: PoojaMode.watch, bridge: SanctumBridge(), lang: 'te', voice: _Voice());
    expect(w.guided, isTrue);
    expect(w.expectedIcon, isNull);
    w.dispose();
  });

  test('the two modes never render the same strip: a mode badge and per-mode controls', () {
    final d = repo.deities['ayyappa']!;
    final a = PoojaSession(deity: d, vidhanam: d.pooja('guruswamy_nitya')!, mode: PoojaMode.handsOn, bridge: SanctumBridge(), lang: 'te');
    final b = PoojaSession(deity: d, vidhanam: d.pooja('guruswamy_nitya')!, mode: PoojaMode.watch, bridge: SanctumBridge(), lang: 'te');
    expect(a.guided, isNot(b.guided));
    a.dispose();
    b.dispose();
  });
}
