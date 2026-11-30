// Build 20 founder defects (29 Nov 2026): the everyday Sankalpam hung after
// the name prompt, and the Ayyappa Guruswamy Nitya Pooja repeated steps after
// stalls. These tests hold the fixes: a stall resumes inside the step (never
// from its start), the name pause always ends by itself, the Nitya Pooja is
// one queue of 36 steps played once each, and no recording is bundled twice
// under two names.
import 'dart:io';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/core/audio/sequence_program.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/features/sannidhanam/pooja_setup_screen.dart';
import 'package:kalpam/pooja_engine/pooja_session.dart';
import 'package:kalpam/pooja_engine/sanctum_bridge.dart';

import '../core/audio/fakes.dart';

/// A gapless player that can stall: while [frozen], time does not pass in it.
class StallingSequence extends FakeSequence {
  StallingSequence({super.lengthOf});
  bool frozen = false;
  final List<(int, Duration)> seeks = [];

  @override
  void advance(Duration d) {
    if (!frozen) super.advance(d);
  }

  @override
  Future<void> seek(Duration position, {int? index}) {
    seeks.add((index ?? this.index, position));
    return super.seek(position, index: index);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PackRepository repo;
  setUpAll(() async => repo = await PackRepository.load((p) => File(p).readAsString()));
  tearDown(() {
    SequenceProgram.stallAfter = const Duration(seconds: 4);
    SequenceProgram.stallNudges = 2;
    SequenceProgram.pauseCap = const Duration(milliseconds: 6000);
  });

  test('a stall resumes from the same position, never from the start of the step', () async {
    SequenceProgram.stallAfter = const Duration(milliseconds: 200);
    final fake = StallingSequence(lengthOf: (_) => const Duration(seconds: 30));
    final p = SequenceProgram(
      id: 'pooja:stall',
      segments: const [
        Segment(id: '1.a', title: 'a', asset: 'a.mp3'),
        Segment(id: '2.b', title: 'b', asset: 'b.mp3'),
      ],
      title: 't',
      artist: 'x',
      player: () => fake,
    );
    await p.play();
    fake.advance(const Duration(seconds: 12));
    await Future<void>.delayed(const Duration(milliseconds: 100));
    fake.frozen = true;
    await Future<void>.delayed(const Duration(milliseconds: 350));
    expect(p.log.any((l) => l.contains('stall #1') && l.contains('resuming from the same position')), isTrue);
    expect(fake.seeks, isNotEmpty);
    for (final (i, pos) in fake.seeks) {
      expect(i, 0);
      expect(pos, const Duration(seconds: 12), reason: 'resume inside the step, not from 0');
    }
    fake.frozen = false;
    fake.advance(const Duration(seconds: 5));
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(p.queueIndex, 0);
    expect(fake.position, const Duration(seconds: 17));
    p.dispose();
  });

  test('a stall that does not clear moves on to the next step, never back', () async {
    SequenceProgram.stallAfter = const Duration(milliseconds: 150);
    final fake = StallingSequence(lengthOf: (_) => const Duration(seconds: 30));
    final p = SequenceProgram(
      id: 'pooja:stall2',
      segments: const [
        Segment(id: '1.a', title: 'a', asset: 'a.mp3'),
        Segment(id: '2.b', title: 'b', asset: 'b.mp3'),
      ],
      title: 't',
      artist: 'x',
      player: () => fake,
    );
    await p.play();
    fake.advance(const Duration(seconds: 3));
    fake.frozen = true;
    await Future<void>.delayed(const Duration(milliseconds: 700));
    expect(p.queueIndex, 1);
    expect(p.log.any((l) => l.contains('moving on to the next segment')), isTrue);
    expect(fake.seeks.where((s) => s.$1 == 0 && s.$2 == Duration.zero), isEmpty, reason: 'step 1 never restarted');
    p.dispose();
  });

  test('the name pause ends by itself even when the player never leaves it', () async {
    SequenceProgram.pauseCap = const Duration(milliseconds: 300);
    final fake = StallingSequence(lengthOf: (a) => a == pauseAsset ? const Duration(seconds: 5) : const Duration(seconds: 2));
    final p = SequenceProgram(
      id: 'ritual:pause',
      segments: const [
        Segment(id: 'sankalpam-prompt', title: 's', asset: 'prompt.mp3'),
        Segment(id: 'name-pause', title: 's', asset: pauseAsset),
        Segment(id: 'sankalpam-05b', title: 's', asset: '05b.mp3'),
      ],
      title: 't',
      artist: 'x',
      player: () => fake,
    );
    await p.play();
    fake.advance(const Duration(seconds: 3)); // into the pause
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(p.segment.id, 'name-pause');
    fake.frozen = true; // the player hangs in the pause (build 20)
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(p.segment.id, 'sankalpam-05b', reason: 'no tap: 05b starts by itself');
    expect(fake.playingNow, isTrue);
    p.dispose();
  });

  test('Guruswamy Nitya Pooja: one queue, 36 steps, 36 starts in order, each file once', () async {
    final d = repo.deities['ayyappa']!;
    final nitya = PoojaChoices.of(repo, d)[2].vidhanam;
    expect(nitya.id, PoojaSession.guidedPoojaId);
    final fake = FakeSequence();
    final s = PoojaSession(
      deity: d,
      vidhanam: nitya,
      mode: PoojaMode.watch,
      bridge: SanctumBridge(),
      lang: 'te',
      devoteeName: 'రాము',
      gotra: 'భారద్వాజ',
      sequencePlayer: () => fake,
      resolve: (m) => m.uri,
    );
    expect(s.sequenced, isTrue);
    await s.start();
    final q = fake.assets;
    // The two founder openings share the saranam file; nothing else twice.
    final rest = q.where((a) => !a.endsWith('.opening')).toList();
    expect(rest.toSet().length, rest.length, reason: 'one file once');
    expect(q.where((a) => a.endsWith('.step_24')).length, 1);
    expect(q.where((a) => a.contains('archana_108') || a.contains('archana_16')), isEmpty);
    for (var i = 0; i < q.length * 2 && s.status != PoojaStatus.completed; i++) {
      fake.advance(const Duration(seconds: 3));
      await Future<void>.delayed(const Duration(milliseconds: 60));
    }
    await Future<void>.delayed(const Duration(milliseconds: 120));
    expect(s.status, PoojaStatus.completed);
    final starts = [
      for (final l in s.playLog)
        if (RegExp(r'start step (\d+)/36').hasMatch(l)) int.parse(RegExp(r'start step (\d+)/36').firstMatch(l)!.group(1)!),
    ];
    expect(starts, [for (var i = 1; i <= 36; i++) i], reason: '36 starts, in order, none repeated');
    s.dispose();
  });

  test('no recording is bundled twice under two names (byte-identical files)', () {
    final bySize = <int, List<File>>{};
    for (final f in Directory('assets/audio').listSync(recursive: true).whereType<File>()) {
      if (f.path.endsWith('.mp3')) bySize.putIfAbsent(f.lengthSync(), () => []).add(f);
    }
    for (final same in bySize.values.where((l) => l.length > 1)) {
      for (var i = 0; i < same.length; i++) {
        for (var j = i + 1; j < same.length; j++) {
          expect(listEquals(same[i].readAsBytesSync(), same[j].readAsBytesSync()), isFalse,
              reason: '${same[i].path} is the same recording as ${same[j].path}');
        }
      }
    }
    final manifest = File('assets/audio/manifest.json').readAsStringSync();
    expect(manifest.contains('archana_108'), isFalse, reason: 'the archana 108 entry is retired, not renamed');
  });
}
