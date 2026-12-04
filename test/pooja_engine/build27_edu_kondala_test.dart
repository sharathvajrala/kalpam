// Build 27 part 2b (founder, 4 Dec 2026): Venkateswara's Edu Kondala call
// sounds once immediately BEFORE his Archana and once immediately AFTER it
// (before Naivedyam) in the everyday flow — not woven inside, because the
// Archana-16 is one continuous recording with no seams (part 2 finding).
// The founder's repetition guard admits this one recording exactly twice.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/core/audio/audio_manifest.dart';
import 'package:kalpam/core/audio/audio_program.dart' show QueueGuard;
import 'package:kalpam/core/content/localized.dart';
import 'package:kalpam/core/content/models.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/features/sannidhanam/pooja_setup_screen.dart';
import 'package:kalpam/pooja_engine/pooja_session.dart';
import 'package:kalpam/pooja_engine/sanctum_bridge.dart';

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
/// of test/pooja_engine/build27_songs_blink_test.dart).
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

const eduUri = 'manifest://audio.gs.venkateswara.edu_kondala';
const eduLineTe = 'ఏడుకొండలవాడా వెంకటరమణా గోవిందా గోవిందా';

/// A recited step voicing [uri], shaped like the steps the flow builds.
PoojaStep _recited(String upachara, String uri) => PoojaStep(
      upachara: upachara,
      title: LocalizedText({'en': upachara}),
      instruction: LocalizedText({'en': upachara}),
      mantra: const LocalizedText({'en': ''}),
      voice: MediaRef(uri),
      action: PoojaAction.none,
      target: 1,
      autoDurationSec: 11,
    );

void main() {
  late PackRepository repo;
  setUpAll(() async {
    repo = await PackRepository.load((p) => File(p).readAsString());
    AudioManifest.instance = asShipped();
  });
  tearDownAll(() => AudioManifest.instance = AudioManifest(const {}, const {}));

  group('the Edu Kondala call wraps Venkateswara\'s Archana in the everyday flow', () {
    test('one call immediately before the Archana, one immediately after (before Naivedyam)', () {
      final steps = PoojaChoices.everydaySteps(repo, repo.deities['venkateswara']!);
      final calls = steps.where((s) => s.upachara == 'edu_kondala').toList();
      expect(calls, hasLength(2), reason: 'exactly two call steps');
      final archanaAt = steps.indexWhere((s) => s.upachara == 'archana');
      expect(archanaAt, greaterThan(0));
      expect(steps[archanaAt - 1].upachara, 'edu_kondala', reason: 'the first call sounds immediately before the Archana');
      expect(steps[archanaAt + 1].upachara, 'edu_kondala', reason: 'the second call sounds immediately after the Archana');
      expect(steps[archanaAt + 2].upachara, 'naivedyam', reason: 'the second call still precedes Naivedyam');
      for (final call in calls) {
        expect(call.voice.uri, eduUri);
        expect(call.action, PoojaAction.none, reason: 'a call step is heard, not performed');
        // The screen shows the call's own line — the words being sung.
        expect(call.mantra.of('te'), eduLineTe);
        expect(call.mantra.of('en'), 'Edu Kondalavada Venkata Ramana Govinda Govinda');
        expect(call.autoDurationSec, 11,
            reason: 'the manifest duration of the recording, in the whole seconds AudioTrack carries '
                '(the manifest record says 11.21 s; every manifest-built step truncates the same way)');
      }
    });

    test('no other god carries the call', () {
      for (final d in repo.deities.values) {
        if (d.id == 'venkateswara') continue;
        final steps = PoojaChoices.everydaySteps(repo, d);
        expect(steps.where((s) => s.upachara == 'edu_kondala' || s.voice.uri == eduUri), isEmpty, reason: d.id);
      }
    });

    test('the Daily Pooja is untouched: its separate splice path carries no call steps', () {
      // PoojaChoices.of builds the Daily Pooja by splicing the bare Archana
      // step into the god's Guruswamy vidhanam — a separate construction
      // from everydaySteps, deliberately left as it was (part 2b scope).
      final daily = PoojaChoices.of(repo, repo.deities['venkateswara']!).where((c) => c.id == PoojaChoices.dailyId);
      for (final c in daily) {
        expect(c.vidhanam.steps.where((s) => s.upachara == 'edu_kondala' || s.voice.uri == eduUri), isEmpty);
      }
    });
  });

  group('the repetition guard admits the call exactly twice', () {
    test('manifest id: two positions admitted, a third refused', () {
      final g = QueueGuard('test:edu');
      expect(g.admit(eduUri, slot: 5), isTrue, reason: 'the call before the Archana');
      expect(g.admit(eduUri, slot: 7), isTrue, reason: 'the call after the Archana (founder, 4 Dec 2026)');
      expect(g.admit(eduUri, slot: 9), isFalse, reason: 'never a third play in one pooja');
    });

    test('asset path: the same recording under its file name is capped at two as well', () {
      final g = QueueGuard('test:edu-file');
      const file = 'assets/audio/guruswamy/venkateswara-edu-kondala-guruswamy.mp3';
      expect(g.admit(file, slot: 1), isTrue);
      expect(g.admit(file, slot: 2), isTrue);
      expect(g.admit(file, slot: 3), isFalse);
    });

    test('re-entering the SAME step restarts its play without spending the second allowance', () {
      final g = QueueGuard('test:edu-reentry');
      expect(g.admit(eduUri, slot: 5), isTrue);
      expect(g.admit(eduUri, slot: 5), isTrue, reason: 'a resumed step restarts its own recording');
      expect(g.admit(eduUri, slot: 7), isTrue, reason: 'the second position is still available');
      expect(g.admit(eduUri, slot: 9), isFalse);
    });

    test('the guard is not loosened for any other recording', () {
      final g = QueueGuard('test:other');
      const other = 'manifest://audio.gs.venkateswara.archana_16';
      expect(g.admit(other, slot: 1), isTrue);
      expect(g.admit(other, slot: 2), isFalse, reason: 'every other file still plays at most once');
    });
  });

  group('in a live session both calls actually play', () {
    testWidgets('Hands-on: call, middle step, call — no repeat is blocked and the pooja completes', (t) async {
      final v = _Voice();
      final s = PoojaSession(
        deity: repo.deities['venkateswara']!,
        vidhanam: PoojaVidhanam(
          id: 'test27edu',
          name: const LocalizedText({'en': 'Test'}),
          lengthMin: 1,
          steps: [
            _recited('edu_kondala', eduUri),
            _recited('deepam', 'manifest://audio.gs.venkateswara.step_03'),
            _recited('edu_kondala', eduUri),
          ],
        ),
        mode: PoojaMode.handsOn,
        bridge: SanctumBridge(),
        lang: 'en',
        voice: v,
        namePauseSeconds: 5,
      );
      await s.start();
      expect(s.stepIndex, 0);
      v.finish(); // the first call ends -> the pooja moves on by itself
      await t.pump(const Duration(milliseconds: 50));
      expect(s.stepIndex, 1);
      v.finish();
      await t.pump(const Duration(milliseconds: 50));
      expect(s.stepIndex, 2, reason: 'the second call step is entered');
      expect(s.playLog.where((l) => l.contains('blocked repeat')), isEmpty,
          reason: 'the guard admitted the call a second time instead of refusing it');
      v.finish();
      await t.pump(const Duration(milliseconds: 50));
      expect(s.status, PoojaStatus.completed);
      s.dispose();
    });
  });
}
