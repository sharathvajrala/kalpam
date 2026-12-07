// Build 28 Phase 2b: the Sri Satyanarayana Vratam, wired on the Ayyappa
// template. The flow order below is the render list's order
// (SATYANARAYANA-RENDER-LIST.md) — the independent source this test pins
// the pack to. Founder wiring rules (5 Dec 2026): tight transitions, NO
// repeats — the chapter naivedyam after each of the five katha chapters
// is the vidhi itself and the sole repeated recording.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/core/audio/audio_program.dart' show QueueGuard;
import 'package:kalpam/core/content/localized.dart';
import 'package:kalpam/core/content/models.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/pooja_engine/pooja_session.dart';
import 'package:kalpam/pooja_engine/sanctum_bridge.dart';

/// The 61 clips in render-list order, as the flow must play them
/// (the Sankalpam split counts as its three parts; the name insert is
/// the app mechanism, not a clip).
const clipOrder = [
  'instr_opening', 'prarthana', 'achamanam', 'pranayamam',
  'instr_sankalpam', 'sankalpam_before_name', 'sankalpam_after_name',
  'instr_kalasha', 'kalasha_avahanam', 'instr_ganapati', 'ganapati_avahanam', 'ganapati_upacharas',
  'instr_avahanam',
  'instr_snanam', 'panchamrita_snanam', 'prana_pratishtha',
  'dhyanam', 'avahanam', 'asanam', 'padyam', 'arghyam', 'achamaniyam', 'snanam',
  'instr_vastram', 'vastram', 'yajnopaveetam', 'gandham', 'abharanam',
  'instr_pushpam', 'pushpam', 'anga_pooja', 'instr_ashtottaram', 'ashtottaram',
  'instr_dhupam', 'dhupam', 'instr_deepam', 'deepam', 'instr_naivedyam', 'naivedyam',
  'instr_katha', 'katha_ch1', 'instr_chapter_naivedya', 'chapter_naivedya',
  'katha_ch2', 'chapter_naivedya', 'katha_ch3', 'chapter_naivedya',
  'katha_ch4', 'chapter_naivedya', 'katha_ch5', 'chapter_naivedya',
  'katha_akshata_samarpanam', 'instr_maha_naivedyam', 'maha_naivedyam', 'tamboolam',
  'instr_neerajanam', 'neerajanam', 'instr_mantrapushpam', 'mantrapushpam',
  'instr_pradakshina', 'pradakshina', 'sarvopachara', 'closing_prarthana',
  'phala_samarpana_kshama', 'instr_prasadam',
];

String ref(String clip) => 'manifest://audio.gs.satyanarayana.$clip';

/// Plays every manifest:// recording until the test finishes it
/// (the _RecordedVoice pattern of guruswamy_test.dart).
class _RecordedVoice implements VoicePort {
  final played = <String>[];
  final spoken = <String>[];
  Completer<void>? current;
  @override
  Future<void> sayName(String te) async {}
  @override
  void speak(String text) => spoken.add(text);
  @override
  Future<void>? play(MediaRef r) {
    if (!r.uri.startsWith('manifest://')) return null;
    played.add(r.uri);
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
  late VratamPack vratam;
  setUpAll(() async {
    repo = await PackRepository.load((p) => File(p).readAsString());
    vratam = repo.vratams['satyanarayana']!;
  });

  PoojaVidhanam vidhanam() => PoojaVidhanam(
        id: '${vratam.id}:udyapanam',
        name: const LocalizedText({'en': 'Udyapanam'}),
        lengthMin: 5,
        steps: vratam.udyapanam,
        kind: PoojaFlowKind.vratam,
      );

  test('the pack loads as a one-day vratam with its own sanctum host, and no registry deity', () {
    expect(repo.loadErrors, isEmpty);
    expect(vratam.kind, VratamKind.singleDay);
    expect(vratam.defaultDays, 1);
    expect(vratam.minDays, 1);
    expect(vratam.maxDays, 1);
    expect(vratam.katha.length, 5);
    expect(vratam.samagri, isNotEmpty);
    // Satyanarayana joins no day-god rotation, picker or everyday flow:
    // there is deliberately no deity pack under his id.
    expect(repo.deities.containsKey('satyanarayana'), isFalse);
    final host = vratam.sanctumHost;
    expect(host, isNotNull, reason: 'the vratam carries its own sanctum host');
    expect(host!.id, 'satyanarayana');
    expect(host.sceneId, 'sanctum_satyanarayana');
    expect(host.isLight, isTrue, reason: 'a host, never a day god');
    expect(host.poojas, isEmpty);
    expect(host.weekdays, isEmpty);
  });

  test('flow order is the render list order; the chapter naivedyam follows EACH chapter; nothing else repeats', () {
    final steps = vratam.udyapanam;
    expect(steps.length, 63);
    // Every recording the flow would play, in order (the Sankalpam split
    // expands to opening / before-name / after-name).
    final played = <String>[];
    for (final s in steps) {
      if (s.upachara == 'sankalpam') {
        played.addAll([s.voiceOpening.uri, s.voiceBeforeName.uri, s.voiceAfterName.uri]);
      } else {
        played.add(s.voice.uri);
      }
    }
    expect(played, [for (final c in clipOrder) ref(c)]);
    // The sole repeat in the whole flow.
    final counts = <String, int>{};
    for (final u in played) {
      counts[u] = (counts[u] ?? 0) + 1;
    }
    expect(counts[ref('chapter_naivedya')], 5);
    expect(counts.values.where((n) => n > 1), hasLength(1), reason: 'chapter naivedya is the only repeated recording');
    expect(counts.length, 61, reason: '61 distinct Guruswamy clips');
    // Katha: five chapters in order, a naivedya step right after each —
    // after chapter 1 the chapter-end instruction speaks first (the
    // render list's own order), then the naivedya.
    final upacharas = steps.map((s) => s.upachara).toList();
    for (var n = 1; n <= 5; n++) {
      final at = steps.indexWhere((s) => s.voice.uri == ref('katha_ch$n'));
      expect(at, greaterThanOrEqualTo(0), reason: 'chapter $n present');
      final next = n == 1 ? at + 2 : at + 1;
      if (n == 1) expect(steps[at + 1].voice.uri, ref('instr_chapter_naivedya'), reason: 'the instruction follows chapter 1');
      expect(steps[next].voice.uri, ref('chapter_naivedya'), reason: 'naivedya after chapter $n');
      if (n > 1) expect(at, greaterThan(steps.indexWhere((s) => s.voice.uri == ref('katha_ch${n - 1}'))));
    }
    expect(upacharas.where((u) => u == 'katha').length, 5);
    // The chapter instruction is spoken once, after chapter 1 (list order).
    expect(steps.where((s) => s.voice.uri == ref('instr_chapter_naivedya')).length, 1);
    // The five sourcing-skipped items stay absent — never composed.
    for (final skipped in ['lokapalaka_avahanam', 'navagraha_avahanam', 'dikpalaka_avahanam', 'sankalpam_name_insert']) {
      expect(played.any((u) => u.contains(skipped)), isFalse, reason: skipped);
    }
    // The Sankalpam split: the instruction is the opening, then 05a / 05b
    // around the app's name pause; there is no prompt clip and no
    // whole-step recording.
    final sank = steps.firstWhere((s) => s.upachara == 'sankalpam');
    expect(sank.voiceOpening.uri, ref('instr_sankalpam'));
    expect(sank.voiceBeforeName.uri, ref('sankalpam_before_name'));
    expect(sank.voiceAfterName.uri, ref('sankalpam_after_name'));
    expect(sank.voiceNamePrompt.isPlaceholder, isTrue);
    expect(sank.voice.isPlaceholder, isTrue);
    // The Ashtottaram is the archana: the 108 'Satya' names ride the step.
    final arch = steps.firstWhere((s) => s.upachara == 'archana');
    expect(arch.voice.uri, ref('ashtottaram'));
    expect(arch.names.length, 108);
    expect(arch.names.first.script, 'ఓం సత్యదేవాయ నమః');
    expect(arch.names.last.script, 'ఓం సత్యప్రహరణాయుధాయ నమః');
    // Katha tab chapters carry the same recordings and the story text.
    for (var n = 1; n <= 5; n++) {
      final k = vratam.katha[n - 1];
      expect(k.chapter, n);
      expect(k.audio.uri, ref('katha_ch$n'));
      expect(k.text.of('te'), isNotEmpty);
    }
  });

  test('Darshan-only: the vratam vidhanam resolves to Watch and locks, even launched as Hands-on', () {
    final v = vidhanam();
    expect(v.isVratam, isTrue);
    expect(modeForFlow(vidhanam: v, requested: PoojaMode.handsOn), PoojaMode.watch);
    final s = PoojaSession(
      deity: vratam.sanctumHost!,
      vidhanam: v,
      mode: PoojaMode.handsOn,
      bridge: SanctumBridge(),
      lang: 'te',
    );
    expect(s.mode, PoojaMode.watch);
    expect(s.modeLocked, isTrue);
    s.switchMode(PoojaMode.handsOn);
    expect(s.mode, PoojaMode.watch);
    s.dispose();
  });

  test('the whole vratam plays through: every clip once, the chapter naivedyam five times, nothing blocked', () async {
    final voice = _RecordedVoice();
    QueueGuard.log.clear();
    final s = PoojaSession(
      deity: vratam.sanctumHost!,
      vidhanam: vidhanam(),
      mode: PoojaMode.watch,
      bridge: SanctumBridge(),
      lang: 'te',
      voice: voice,
      timeScale: 0.001,
    );
    await s.start();
    for (var i = 0; i < 4000 && s.status != PoojaStatus.completed; i++) {
      voice.finish();
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
    expect(s.status, PoojaStatus.completed, reason: 'the vratam ran to its last step');
    expect(voice.played, [for (final c in clipOrder) ref(c)]);
    final blocked = QueueGuard.log.where((l) => l.contains('KALPAM_REPEAT_BLOCKED')).toList();
    expect(blocked, isEmpty, reason: 'the guard refused nothing in this flow');
    final vidhi = QueueGuard.log.where((l) => l.contains('KALPAM_REPEAT_VIDHI')).toList();
    expect(vidhi, hasLength(4), reason: 'chapters 2-5 re-admit the one vidhi recording');
    s.dispose();
  });

  test('QueueGuard: the vidhi recording admits at every chapter; an ordinary repeat is still refused', () {
    final g = QueueGuard('test:satyanarayana');
    for (final slot in [40, 42, 44, 46, 48]) {
      expect(g.admit(ref('chapter_naivedya'), slot: slot), isTrue, reason: 'slot $slot');
    }
    expect(g.admit(ref('neerajanam'), slot: 55), isTrue);
    expect(g.admit(ref('neerajanam'), slot: 56), isFalse, reason: 'no second neerajanam');
    expect(g.admit('assets/audio/guruswamy/satyanarayana-chapter-naivedya-guruswamy.mp3', slot: 99), isTrue,
        reason: 'the file name matches too, like the founder repeats');
  });

  test('manifest: all 61 clips registered, uploaded and not pending, with measured durations and hashes', () {
    final j = jsonDecode(File('assets/audio/manifest.json').readAsStringSync()) as Map<String, dynamic>;
    final tracks = (j['tracks'] as List).cast<Map<String, dynamic>>();
    final ids = tracks.map((t) => t['id'] as String).toList();
    expect(ids.toSet().length, ids.length, reason: 'no duplicate track ids in the manifest');
    final mine = tracks.where((t) => (t['id'] as String).startsWith('audio.gs.satyanarayana.')).toList();
    expect(mine.length, 61);
    expect({for (final t in mine) (t['id'] as String).split('.').last}, clipOrder.toSet());
    for (final t in mine) {
      expect(t['pending'] ?? false, isFalse,
          reason: '${t['id']}: binaries uploaded (762f8c2) and pending cleared (b374153d) — a clip back at pending is a regression');
      final f = File(t['file'] as String);
      expect(f.existsSync(), isTrue, reason: '${t['id']}: the uploaded file must be present in the repo');
      expect(f.lengthSync(), greaterThan(0), reason: '${t['id']}: the uploaded file must not be empty');
      expect(t['file'], startsWith('assets/audio/guruswamy/satyanarayana-'), reason: t['id'] as String);
      expect((t['duration_sec'] as num) > 0, isTrue, reason: t['id'] as String);
      expect((t['sha256_mp3_prefix'] as String).length, 16, reason: t['id'] as String);
      expect(t['encoding'], contains('0.04'), reason: '${t['id']}: the Satyanarayana bed is the standard 0.04');
    }
    // The one vidhi repeat is named in the guard both ways it can be known.
    expect(QueueGuard.vidhiRepeats, contains('audio.gs.satyanarayana.chapter_naivedya'));
    expect(QueueGuard.vidhiRepeats, contains('satyanarayana-chapter-naivedya-guruswamy.mp3'));
  });

  test('the plate: a single-layer backdrop layout anchored to the founder print, idol-class texture settings', () {
    final layout = jsonDecode(
        File('unity/kalpam-unity/Assets/Kalpam/Resources/Plates/satyanarayana/layout.json').readAsStringSync()) as Map<String, dynamic>;
    expect(layout['god'], 'satyanarayana');
    expect(layout['plateAspect'], closeTo(1262 / 1846, 0.001), reason: 'the print\'s own aspect, not the painted plates\' 0.5');
    final layers = (layout['layers'] as List).cast<Map<String, dynamic>>();
    expect(layers, hasLength(1), reason: 'the picture is the sanctum: one backdrop layer');
    expect(layers.single['name'], 'idol');
    expect(layers.single['file'], 'idol');
    final anchors = (layout['anchors'] as Map).cast<String, dynamic>();
    // Measured on the founder print: flowers fall at the Swamy's feet,
    // the aarathi circles before his face, the naivedyam is offered at
    // the kalasha below him.
    expect(anchors['idolFace'], [0.483, 0.187]);
    expect(anchors['idolFeet'], [0.484, 0.70]);
    expect(anchors['peethamTop'], [0.484, 0.783], reason: 'the kalasha');
    expect(anchors['deepam'], [0.382, 0.897]);
    expect((layout['source'] as String), contains('founder'));
    final meta = File('unity/kalpam-unity/Assets/Kalpam/Resources/Plates/satyanarayana/idol.png.meta').readAsStringSync();
    expect('textureFormat: 51'.allMatches(meta).length, 2, reason: 'ASTC 8x8 on iPhone and Android — idol class, not a backdrop');
    expect(meta, contains('maxTextureSize: 2048'));
  });
}
