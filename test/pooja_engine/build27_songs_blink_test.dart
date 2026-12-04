// Build 27 (founder, 3 Dec 2026): the god's after-Archana song joins the
// Sannidhanam everyday flow in Hands-on and Darshan alike, and the icon a
// Hands-on step waits for PULSES instead of only glowing.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/core/audio/audio_manifest.dart';
import 'package:kalpam/core/content/localized.dart';
import 'package:kalpam/core/content/models.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/core/rituals/daily_rituals.dart';
import 'package:kalpam/features/sannidhanam/pooja_screen.dart';
import 'package:kalpam/features/sannidhanam/pooja_setup_screen.dart';
import 'package:kalpam/l10n/gen/app_localizations.dart';
import 'package:kalpam/pooja_engine/pooja_session.dart';
import 'package:kalpam/pooja_engine/sanctum_bridge.dart';
import 'package:material_ui/material_ui.dart';

/// The real manifest, with exactly the files that are in assets/ bundled
/// (same asShipped() pattern as test/pooja_engine/everyday_flow_test.dart).
AudioManifest asShipped() {
  final j = jsonDecode(File('assets/audio/manifest.json').readAsStringSync()) as Map<String, dynamic>;
  final tracks = {for (final t in (j['tracks'] as List).cast<Map<String, dynamic>>()) t['id'] as String: AudioTrack.fromJson(t)};
  final files = {
    for (final f in Directory('assets').listSync(recursive: true).whereType<File>()) f.path.replaceAll(r'\\', '/'),
  };
  return AudioManifest(tracks, files);
}

/// Every bundled recording "plays" until [finish] is called (the pattern
/// of test/pooja_engine/modes_test.dart).
class _Voice implements VoicePort {
  Completer<void>? current;
  @override
  Future<void> sayName(String te) async {}
  @override
  void speak(String text) {}
  @override
  Future<void>? play(MediaRef ref) {
    if (!ref.uri.startsWith('manifest://')) return null;
    return (current = Completer<void>()).future;
  }

  void finish() {
    if (current != null && !current!.isCompleted) current!.complete();
  }

  @override
  void stop() => finish();
}

PoojaStep _step(String upachara, PoojaAction action, String voice) => PoojaStep(
      upachara: upachara,
      title: LocalizedText({'en': upachara}),
      instruction: LocalizedText({'en': upachara}),
      mantra: const LocalizedText({'en': ''}),
      voice: MediaRef(voice),
      action: action,
      target: 1,
      autoDurationSec: 30,
    );

void main() {
  late PackRepository repo;
  setUpAll(() async {
    repo = await PackRepository.load((p) => File(p).readAsString());
    AudioManifest.instance = asShipped();
  });
  tearDownAll(() => AudioManifest.instance = AudioManifest(const {}, const {}));

  group('after-Archana song steps in the everyday flow', () {
    test('Hanuman: the Chalisa follows the closing as a recited song step', () {
      final d = repo.deities['hanuman']!;
      final steps = PoojaChoices.everydaySteps(repo, d);
      expect(steps.last.upachara, 'song');
      expect(steps.last.voice.uri, 'manifest://audio.cc.hanuman_chalisa');
      expect(steps.last.action, PoojaAction.none, reason: 'a song step is heard, not performed');
      expect(steps[steps.length - 2].upachara, 'closing', reason: 'the song comes after the closing step');
    });

    test('Ayyappa: Harivarasanam is NOT doubled — the closing cue already plays it', () {
      final d = repo.deities['ayyappa']!;
      final steps = PoojaChoices.everydaySteps(repo, d);
      expect(steps.where((s) => s.upachara == 'song'), isEmpty);
      expect(steps.last.upachara, 'closing');
      expect(steps.where((s) => s.voice.uri == 'manifest://audio.cc.harivarasanam_sailaja'), isEmpty,
          reason: 'no step voices the closing chant a second time');
    });

    test('Durga and Lakshmi: Lalitha Sahasranamam joins; the Lakshmi Aarti is not doubled', () {
      for (final id in ['durga', 'lakshmi']) {
        final steps = PoojaChoices.everydaySteps(repo, repo.deities[id]!);
        final songs = steps.where((s) => s.upachara == 'song').toList();
        expect(songs.map((s) => s.voice.uri), ['manifest://audio.cc.lalitha_sahasranamam'], reason: id);
      }
    });

    test('Murugan: his Ahvanam chant (bhajan pack subrahmanya_ahvanam) is his song step', () {
      final d = repo.deities['subrahmanya']!;
      expect(d.rituals.afterArchana, ['subrahmanya_ahvanam']);
      final steps = PoojaChoices.everydaySteps(repo, d);
      expect(steps.last.upachara, 'song');
      expect(steps.last.voice.uri, 'manifest://audio.free.subrahmanya_chant');
    });

    test('Surya: Aditya Hridayam resolves as his song, but no step until its recording is bundled', () {
      final d = repo.deities['surya']!;
      final planner = DailyRitualPlanner(repo);
      expect(d.rituals.afterArchana, ['aditya_hridayam']);
      expect(planner.daySongs(d).map((s) => s.id), ['aditya_hridayam']);
      expect(planner.songSteps(d), isEmpty, reason: 'placeholder recording: filtered out, like every unbundled song');
      expect(PoojaChoices.everydaySteps(repo, d).where((s) => s.upachara == 'song'), isEmpty);
    });

    test('Venkateswara: Vishnu Sahasranamam joins with its real 56-minute length', () {
      final steps = PoojaChoices.everydaySteps(repo, repo.deities['venkateswara']!);
      expect(steps.last.upachara, 'song');
      expect(steps.last.voice.uri, 'manifest://audio.cc.vishnu_sahasranamam');
      expect(steps.last.autoDurationSec, 3376, reason: 'the manifest duration, so Watch Mode never waits past the recording');
    });

    test('toVidhanam (Darshan / Elder path): songs are in, Ayyappa still not doubled', () {
      final planner = DailyRitualPlanner(repo);
      final hanuman = planner.toVidhanam(planner.plan(repo.deities['hanuman']!, RitualSlot.morning));
      final ups = hanuman.steps.map((s) => s.upachara).toList();
      expect(ups.where((u) => u == 'song'), hasLength(1));
      expect(ups.indexOf('song'), greaterThan(ups.indexOf('archana')), reason: 'the song follows the Archana');
      expect(hanuman.steps.singleWhere((s) => s.upachara == 'song').voice.uri, 'manifest://audio.cc.hanuman_chalisa');
      final ayyappa = planner.toVidhanam(planner.plan(repo.deities['ayyappa']!, RitualSlot.morning));
      expect(ayyappa.steps.where((s) => s.upachara == 'song'), isEmpty);
      expect(ayyappa.steps.last.upachara, 'closing');
    });
  });

  group('a song step can always be skipped', () {
    PoojaSession session(PoojaMode mode, _Voice v, List<PoojaStep> steps) => PoojaSession(
          deity: repo.deities['hanuman']!,
          vidhanam: PoojaVidhanam(id: 'test27', name: const LocalizedText({'en': 'Test'}), lengthMin: 1, steps: steps),
          mode: mode,
          bridge: SanctumBridge(),
          lang: 'en',
          voice: v,
          namePauseSeconds: 5,
        );

    testWidgets('Hands-on: skip ends the song and moves on; skipping the last step completes the pooja', (t) async {
      final v = _Voice();
      final s = session(PoojaMode.handsOn, v, [
        _step('song', PoojaAction.none, 'manifest://audio.cc.hanuman_chalisa'),
        _step('closing', PoojaAction.none, 'manifest://audio.gs.hanuman.step_36'),
      ]);
      await s.start();
      expect(s.step.upachara, 'song');
      expect(s.canSkipStep, isTrue);
      s.skipStep();
      await t.pump(const Duration(milliseconds: 50));
      expect(s.stepIndex, 1, reason: 'the song was skipped, the pooja went on');
      expect(s.step.upachara, 'closing');
      expect(s.canSkipStep, isFalse, reason: 'only a song step offers the skip');
      s.end();
      s.dispose();
    });

    testWidgets('Watch Mode: the song is skippable too, and a song as the last step completes the pooja', (t) async {
      final v = _Voice();
      final s = session(PoojaMode.watch, v, [
        _step('deepam', PoojaAction.tap, 'manifest://audio.gs.hanuman.step_03'),
        _step('song', PoojaAction.none, 'manifest://audio.cc.hanuman_chalisa'),
      ]);
      await s.start();
      // Watch performs the deepam step by itself: its time runs out, then
      // the step completes when its recording does.
      await t.pump(const Duration(seconds: 31));
      v.finish();
      await t.pump(const Duration(milliseconds: 50));
      expect(s.step.upachara, 'song');
      expect(s.canSkipStep, isTrue);
      s.skipStep();
      await t.pump(const Duration(milliseconds: 50));
      expect(s.status, PoojaStatus.completed, reason: 'skipping the final song ends the pooja, never traps it');
      s.dispose();
    });

    testWidgets('skipStep on a step that is not a song does nothing', (t) async {
      final v = _Voice();
      final s = session(PoojaMode.handsOn, v, [
        _step('deepam', PoojaAction.tap, 'manifest://audio.gs.hanuman.step_03'),
        _step('song', PoojaAction.none, 'manifest://audio.cc.hanuman_chalisa'),
      ]);
      await s.start();
      expect(s.canSkipStep, isFalse);
      s.skipStep();
      await t.pump(const Duration(milliseconds: 50));
      expect(s.stepIndex, 0);
      s.end();
      s.dispose();
    });
  });

  group('the waiting icon pulses — Hands-on only', () {
    testWidgets('the bar pulses the expected icon in Hands-on and never in Watch Mode', (t) async {
      Future<PoojaSession> started(PoojaMode mode) async {
        final s = PoojaSession(
          deity: repo.deities['hanuman']!,
          vidhanam: PoojaVidhanam(
            id: 'test27bar',
            name: const LocalizedText({'en': 'Test'}),
            lengthMin: 1,
            steps: [_step('deepam', PoojaAction.tap, 'manifest://audio.gs.hanuman.step_03')],
          ),
          mode: mode,
          bridge: SanctumBridge(),
          lang: 'en',
          voice: _Voice(),
          namePauseSeconds: 5,
        );
        await s.start();
        return s;
      }

      Widget bar(PoojaSession s) => MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(body: UpacharaBar(session: s)),
          );

      final hands = await started(PoojaMode.handsOn);
      expect(hands.expectedIcon, 'deepam');
      await t.pumpWidget(bar(hands));
      await t.pump();
      expect(find.byKey(const Key('icon-pulse-deepam')), findsOneWidget, reason: 'Hands-on: the waiting icon pulses');
      // The pulse actually moves: the icon's scale breathes with time.
      double scale() => t
          .widget<Transform>(find.descendant(of: find.byKey(const Key('icon-pulse-deepam')), matching: find.byType(Transform)))
          .transform
          .storage[0];
      final atRest = scale();
      await t.pump(const Duration(milliseconds: 475));
      expect(scale(), isNot(atRest), reason: 'a smooth pulse, not a static glow');
      hands.end();
      hands.dispose();

      final watch = await started(PoojaMode.watch);
      expect(watch.expectedIcon, isNull, reason: 'Watch Mode waits for no icon');
      await t.pumpWidget(bar(watch));
      await t.pump();
      expect(find.byKey(const Key('icon-pulse-deepam')), findsNothing, reason: 'Watch Mode never pulses');
      watch.end();
      watch.dispose();
    });
  });
}
