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

  test('hands-on through the upachara icons only: silent actions, Sankalpam spoken first', () async {
    final d = repo.deities['ayyappa']!;
    final voice = SilentVoice();
    final bridge = SanctumBridge();
    final s = PoojaSession(
      deity: d, vidhanam: d.pooja('nitya5')!.withArchana(archana(repo, 3)), mode: PoojaMode.handsOn,
      bridge: bridge, lang: 'te', sankalpamText: 'మమ ఉపాత్త ... సంకల్పం', voice: voice, timeScale: 0.001,
    );
    Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 30));
    await s.start();
    expect(voice.log.first, contains('సంకల్పం'), reason: 'the Sankalpam keeps its voice');
    expect(s.sceneRecognizer, isNull, reason: 'touching the scene does nothing');
    expect(s.expectedIcon, PoojaSession.offerIcon);
    expect(s.offer('deepam'), isFalse, reason: 'only the step\'s own icon performs it');
    expect(s.offer(PoojaSession.offerIcon), isTrue); // sankalpam offered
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
    s.offer('aarti'); // arms the plate; then circles by dragging
    expect(s.sceneRecognizer, isA<CircleRecognizer>());
    expect(voice.log.length, spoken, reason: 'no spoken voice during Hands-on actions');
    expect(voice.played.length, played, reason: 'no step recording during Hands-on actions');
    // Do this for me performs just this step, then waits again
    s.performForMe();
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(s.step.upachara, 'namaskaram');
    expect(s.sceneRecognizer, isNull);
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

  test('watch mode highlights each archana name and closes the curtains with Harivarasanam', () async {
    final d = repo.deities['ayyappa']!;
    final bridge = SanctumBridge();
    final s = PoojaSession(
      deity: d, vidhanam: d.pooja('nitya5')!.withArchana(archana(repo, 12)), mode: PoojaMode.watch,
      bridge: bridge, lang: 'en', timeScale: 0.0005,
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
    final s = PoojaSession(deity: d, vidhanam: d.pooja('nitya5')!, mode: PoojaMode.handsOn, bridge: SanctumBridge(), lang: 'en', timeScale: 0.001);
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
}
