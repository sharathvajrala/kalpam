import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/core/content/localized.dart';
import 'package:kalpam/core/content/models.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/pooja_engine/gestures.dart';
import 'package:kalpam/pooja_engine/pooja_session.dart';
import 'package:kalpam/pooja_engine/sanctum_bridge.dart';

void main() {
  late PackRepository repo;
  setUpAll(() async => repo = await PackRepository.load((p) => File(p).readAsString()));

  PoojaStep archana(PackRepository r, int n) => PoojaStep.archana(
    title: const LocalizedText({'en': 'Archana'}),
    instruction: const LocalizedText({'en': 'Offer'}),
    names: r.stotras['ayyappa_saranam_108']!.lines.take(n).toList(),
  );

  test('archana is inserted before the aarti', () {
    final v = repo.deities['ayyappa']!.pooja('nitya5')!.withArchana(archana(repo, 12));
    final order = v.steps.map((s) => s.upachara).toList();
    expect(order.indexOf('archana'), order.indexOf('aarti') - 1);
    expect(order.last, 'closing');
  });

  test('hands-on through the upachara icons only: every step speaks first, Sankalpam spoken first', () async {
    final d = repo.deities['ayyappa']!;
    final voice = SilentVoice();
    final bridge = SanctumBridge();
    final s = PoojaSession(
      deity: d,
      vidhanam: d.pooja('nitya5')!.withArchana(archana(repo, 3)),
      mode: PoojaMode.handsOn,
      bridge: bridge,
      lang: 'te',
      sankalpamText: 'మమ ఉపాత్త ... సంకల్పం',
      voice: voice,
      timeScale: 0.001,
    );
    Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 30));
    await s.start();
    expect(voice.log.first, contains('సంకల్పం'), reason: 'the Sankalpam keeps its voice');
    expect(s.sceneRecognizer, isNull, reason: 'touching the scene does nothing');
    expect(s.expectedIcon, PoojaSession.offerIcon);
    expect(s.offer('deepam'), isFalse, reason: 'only the step\'s own icon performs it');
    expect(s.runningAction, 'deepam', reason: 'off its step it still shows its effect');
    expect(s.offer(PoojaSession.offerIcon), isFalse, reason: 'inert while an action runs');
    expect(s.lastTap, 'busy');
    s.stopAction();
    expect(bridge.sentLog.last, contains('stopAll'));
    expect(s.step.upachara, 'sankalpam', reason: 'Stop marks nothing done');
    expect(s.offer(PoojaSession.offerIcon), isTrue); // sankalpam offered
    await settle();
    expect(s.step.upachara, 'bell');
    final spoken = voice.log.length;
    final played = voice.played.length;
    expect(s.expectedIcon, 'bell');
    s.offer('bell'); // one tap rings the bell
    expect(bridge.sentLog.where((m) => m.contains('"bell"')), isNotEmpty);
    await settle();
    expect(s.step.upachara, 'deepam');
    s.offer('deepam');
    expect(bridge.sentLog.any((m) => m.contains('lightLamp')), isTrue);
    await settle();
    expect(s.step.upachara, 'pushpam');
    s.offer('pushpam'); // one tap: the flower shower
    await settle();
    expect(s.step.upachara, 'naivedyam');
    s.offer('naivedyam');
    await settle();
    // archana: one flower per name from the Pushpam icon
    expect(s.step.upachara, 'archana');
    expect(s.nameIndex, 0);
    s.offer('pushpam');
    expect(s.nameIndex, 1);
    s.offer('pushpam');
    s.offer('pushpam');
    await settle();
    expect(s.step.upachara, 'aarti');
    expect(s.sceneRecognizer, isNull);
    s.offer('aarti'); // three circles by itself, the bell first
    expect(s.sceneRecognizer, isNull, reason: 'no drag needed');
    await settle();
    expect(bridge.sentLog.where((m) => m.contains('aartiCircle')).length, 3);
    // Founder rule, 2 Dec 2026 (supersedes the silent actions of 29 Nov
    // 2026): Guruswamy's recording is attempted at EVERY step, in the
    // vidhanam's order — deepam, pushpam (step 31), naivedyam, the
    // archana's empty slot, aarti, namaskaram.
    expect(voice.played.skip(played).toList(), [
      'manifest://audio.gs.ayyappa.step_03',
      'manifest://audio.gs.ayyappa.step_31',
      'manifest://audio.gs.ayyappa.step_27',
      'placeholder://none',
      'manifest://audio.gs.ayyappa.step_29',
      'manifest://audio.gs.ayyappa.step_23',
    ]);
    expect(voice.log.length, spoken + 6, reason: 'no recording bundled in this test: every step falls to its spoken line');
    expect(s.step.upachara, 'namaskaram');
    s.dispose();
  });

  test('dhoopam: the icon makes three turns with the ganta ringing three times', () async {
    final d = repo.deities['ayyappa']!;
    final bridge = SanctumBridge();
    final gs = d.pooja('guruswamy_nitya')!;
    final at = gs.steps.indexWhere((x) => x.upachara == 'dhoopam');
    final v = PoojaVidhanam(id: 't', name: gs.name, lengthMin: 1, steps: gs.steps.sublist(at));
    final s = PoojaSession(deity: d, vidhanam: v, mode: PoojaMode.handsOn, bridge: bridge, lang: 'te', timeScale: 0.001);
    await s.start();
    expect(s.expectedIcon, 'dhoopam');
    s.offer('dhoopam');
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(bridge.sentLog.where((m) => m.contains('dhoopCircle')).length, 3);
    expect(bridge.sentLog.where((m) => m.contains('"cue":"bell"')).length, 3);
    expect(s.step.upachara, isNot('dhoopam'));
    s.dispose();
  });

  test('aarathi: one tap makes three rounds with exactly one bell ring per round', () async {
    final d = repo.deities['ayyappa']!;
    final bridge = SanctumBridge();
    final gs = d.pooja('guruswamy_nitya')!;
    final at = gs.steps.indexWhere((x) => x.upachara == 'aarti');
    final v = PoojaVidhanam(id: 't', name: gs.name, lengthMin: 1, steps: gs.steps.sublist(at));
    final s = PoojaSession(deity: d, vidhanam: v, mode: PoojaMode.handsOn, bridge: bridge, lang: 'te', timeScale: 0.001);
    await s.start();
    expect(s.expectedIcon, 'aarti');
    s.offer('aarti');
    await Future<void>.delayed(const Duration(milliseconds: 80));
    // Founder, 5 Dec 2026: one aarathi task = 3 rounds and 3 bell sounds,
    // one ring timed to each round (before build 28 the bell rang once).
    expect(bridge.sentLog.where((m) => m.contains('aartiCircle')).length, 3);
    expect(bridge.sentLog.where((m) => m.contains('"cue":"bell"')).length, 3);
    expect(s.step.upachara, isNot('aarti'));
    s.dispose();
  });

  test('watch mode highlights each archana name and closes the curtains with Harivarasanam', () async {
    final d = repo.deities['ayyappa']!;
    final bridge = SanctumBridge();
    final s = PoojaSession(
      deity: d,
      vidhanam: d.pooja('nitya5')!.withArchana(archana(repo, 12)),
      mode: PoojaMode.watch,
      bridge: bridge,
      lang: 'en',
      timeScale: 0.0005,
    );
    final seen = <int>{};
    s.addListener(() {
      if (s.step.upachara == 'archana') seen.add(s.nameIndex);
    });
    await s.start();
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while (s.status != PoojaStatus.completed && DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(s.status, PoojaStatus.completed);
    expect(seen.length, 12);
    final log = bridge.sentLog.join('\n');
    expect(log, contains('playClosingAudio'));
    expect(log.indexOf('playClosingAudio'), lessThan(log.indexOf('curtainsClose')));
    s.dispose();
  });

  test('switching to Watch mid-step, pause and resume', () async {
    final d = repo.deities['ayyappa']!;
    final s = PoojaSession(
      deity: d,
      vidhanam: d.pooja('nitya5')!,
      mode: PoojaMode.handsOn,
      bridge: SanctumBridge(),
      lang: 'en',
      timeScale: 0.001,
    );
    await s.start();
    s.pause();
    expect(s.status, PoojaStatus.paused);
    expect(NotificationGate.allowNotifications, isFalse, reason: 'a paused pooja is still a pooja');
    s.resume();
    s.switchMode(PoojaMode.watch);
    expect(s.recognizer, isA<NoopRecognizer>());
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while (s.status != PoojaStatus.completed && DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(s.status, PoojaStatus.completed);
    expect(NotificationGate.allowNotifications, isTrue);
    s.dispose();
  });

  test('Stop on the pooja ends the voice and the effects, marks nothing done; Resume re-enters the step', () async {
    final d = repo.deities['ayyappa']!;
    final bridge = SanctumBridge();
    final s = PoojaSession(deity: d, vidhanam: d.pooja('nitya5')!, mode: PoojaMode.handsOn, bridge: bridge, lang: 'en', timeScale: 0.001);
    await s.start();
    s.offer(PoojaSession.offerIcon);
    await Future<void>.delayed(const Duration(milliseconds: 30));
    final at = s.stepIndex;
    s.offer(s.expectedIcon!);
    s.stop();
    expect(s.status, PoojaStatus.stopped);
    expect(s.runningAction, isNull);
    expect(bridge.sentLog.last, contains('stopAll'));
    await Future<void>.delayed(const Duration(milliseconds: 30));
    expect(s.stepIndex, at, reason: 'not marked done');
    expect(s.offer('deepam'), isFalse);
    expect(s.lastTap, 'idle', reason: 'a tap while stopped still answers');
    s.resume();
    expect(s.status, PoojaStatus.running);
    expect(s.stepIndex, at);
    expect(s.expectedIcon, isNotNull, reason: 'D14: no busy flag survives the stop');
    s.dispose();
  });

  test('Hands-on abhishekam has no icon and performs itself; no tap pours', () async {
    final d = repo.deities['ayyappa']!;
    final bridge = SanctumBridge();
    final gs = d.pooja('guruswamy_nitya')!;
    final at = gs.steps.indexWhere((x) => x.upachara == 'abhishekam');
    expect(at, isNonNegative);
    final v = PoojaVidhanam(id: 't', name: gs.name, lengthMin: 1, steps: gs.steps.sublist(at));
    expect(PoojaSession.icons, isNot(contains('abhishekam')));
    expect(PoojaSession.iconFor(v.steps.first), isNull);
    final s = PoojaSession(deity: d, vidhanam: v, mode: PoojaMode.handsOn, bridge: bridge, lang: 'te', timeScale: 0.0005);
    await s.start();
    expect(s.expectedIcon, isNull);
    for (final i in PoojaSession.icons) {
      s.offer(i);
      s.stopAction();
    }
    final pours = bridge.sentLog.where((m) => m.contains('"cue":"pour"')).length;
    final deadline = DateTime.now().add(const Duration(seconds: 3));
    while (s.step.upachara == 'abhishekam' && DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(s.step.upachara, isNot('abhishekam'), reason: 'the timed visual runs and moves on');
    expect(pours, 0, reason: 'no icon tap ever pours');
    s.dispose();
  });

  test('a Unity error is logged as a KALPAM_SEQ unity-error line (D15)', () async {
    final d = repo.deities['ayyappa']!;
    final bridge = SanctumBridge();
    final s = PoojaSession(deity: d, vidhanam: d.pooja('nitya5')!, mode: PoojaMode.handsOn, bridge: bridge, lang: 'en', timeScale: 0.001);
    await s.start();
    bridge.emit(const SanctumEvent(SanctumEventType.error, message: 'NullReferenceException in Cue'));
    expect(s.playLog.last, allOf(contains('KALPAM_SEQ'), contains('unity-error NullReferenceException in Cue')));
    s.dispose();
  });
}
