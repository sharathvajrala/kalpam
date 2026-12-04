// Founder spec, 2 Dec 2026 (evening revision, after his build-24 phone
// check — supersedes the same morning's order): the everyday Archana is
// ONE fixed order for every god (Ayyappa's template), and Guruswamy
// speaks the instruction at every step — no silent pointing in Hands-on
// or Watch Mode. The offerings come first, then Sankalpam and the names;
// there is no standalone Ganta step.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/core/audio/audio_manifest.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/core/voice/recitation.dart';
import 'package:kalpam/features/sannidhanam/pooja_setup_screen.dart';

/// The real manifest, with exactly the files that are in assets/ bundled
/// (same asShipped() pattern as test/app/everyday_audio_test.dart).
AudioManifest asShipped() {
  final j = jsonDecode(File('assets/audio/manifest.json').readAsStringSync()) as Map<String, dynamic>;
  final tracks = {for (final t in (j['tracks'] as List).cast<Map<String, dynamic>>()) t['id'] as String: AudioTrack.fromJson(t)};
  final files = {
    for (final f in Directory('assets').listSync(recursive: true).whereType<File>()) f.path.replaceAll(r'\\', '/'),
  };
  return AudioManifest(tracks, files);
}

void main() {
  late PackRepository repo;
  setUpAll(() async {
    repo = await PackRepository.load((p) => File(p).readAsString());
    AudioManifest.instance = asShipped();
  });
  tearDownAll(() => AudioManifest.instance = AudioManifest(const {}, const {}));

  const expectedOrder = [
    'moolamantram',
    'deepam',
    'dhoopam',
    'pushpam',
    'sankalpam',
    'archana',
    'naivedyam',
    'coconut',
    'aarti',
    'mantrapushpam',
    'namaskaram',
    'closing',
  ];

  test('every god\'s everyday Archana follows the fixed 12-step order', () {
    for (final d in repo.deities.values) {
      final choice = PoojaChoices.of(repo, d).first;
      expect(choice.id, PoojaChoices.archanaId, reason: d.id);
      final raw = choice.vidhanam.steps.map((s) => s.upachara).toList();
      // Founder, 4 Dec 2026 (build 27 part 2b): Venkateswara alone carries
      // two extra steps inside the order — his Edu Kondala call immediately
      // before and immediately after the Archana (their exact positions
      // are pinned in build27_edu_kondala_test.dart). Strip them before
      // the fixed-order comparison; no other god may carry them.
      expect(raw.where((u) => u == 'edu_kondala'), d.id == 'venkateswara' ? hasLength(2) : isEmpty, reason: d.id);
      final upacharas = raw.where((u) => u != 'edu_kondala').toList();
      // The fixed order, then (build 27) the god's after-Archana song
      // step(s) after the closing — songs are the only steps that may
      // follow it.
      expect(upacharas.take(expectedOrder.length).toList(), expectedOrder, reason: d.id);
      expect(upacharas.skip(expectedOrder.length).every((u) => u == 'song'), isTrue, reason: d.id);
    }
  });

  test('every everyday step carries the god\'s own Guruswamy recording', () {
    for (final d in repo.deities.values) {
      final steps = PoojaChoices.of(repo, d).first.vidhanam.steps;
      for (final s in steps) {
        // The Sankalpam speaks through its split (05a / prompt / 05b).
        final heard = Recitation.recordingFor(s.voice) ?? Recitation.recordingFor(s.voiceBeforeName);
        expect(heard, isNotNull, reason: '${d.id} ${s.upachara} (${s.voice.uri}) has no bundled recording');
        // And it is the god's OWN track, never another god's.
        if (s.voice.uri.startsWith('manifest://audio.gs.')) {
          expect(s.voice.uri, startsWith('manifest://audio.gs.${d.id}.'), reason: '${d.id} ${s.upachara} borrows ${s.voice.uri}');
        }
      }
    }
  });

  test('Sai Baba\'s everyday Archana keeps the full Ashtottaram recording (founder, 1 Dec 2026)', () {
    final d = repo.deities['sai_baba']!;
    final archana = PoojaChoices.of(repo, d).first.vidhanam.steps.firstWhere((s) => s.upachara == 'archana');
    expect(archana.voice.uri, 'manifest://audio.cc.sai_ashtottaram');
  });

  test('Ayyappa\'s everyday Archana keeps his 16-name recording and his Sankalpam opening', () {
    final d = repo.deities['ayyappa']!;
    final steps = PoojaChoices.of(repo, d).first.vidhanam.steps;
    final archana = steps.firstWhere((s) => s.upachara == 'archana');
    expect(archana.voice.uri, 'manifest://audio.gs.ayyappa.archana_16');
    // Founder rule (2 Dec 2026): the words on screen are the words being
    // sung. The Archana-16 recording chants the 16-name Shodasha
    // Namavali, so the step displays THAT pack's names — not the first
    // 16 of the 108 Saranams (the mismatch this assertion replaces).
    final namavali = repo.stotras['ayyappa_namavali_16']!;
    expect(archana.names.map((l) => l.script).toList(), namavali.lines.map((l) => l.script).toList(),
        reason: 'displayed names must be the namavali names the recording chants');
    expect(archana.names, hasLength(16));
    // Anchored to the recording's own render text
    // (archana-16-names-text.txt in the project audio masters).
    expect(archana.names.first.script, 'ఓం మహాశాస్త్రే నమః');
    expect(archana.names.last.script, 'ఓం జగదీశ్వరాయ నమః');
    expect(archana.target, 16, reason: 'one flower per name actually chanted');
    // Swamiye Saranam Ayyappa x3 still opens his Sankalpam, his alone.
    // (The Sankalpam step itself carries the opening; since the founder's
    // 2 Dec 2026 evening order it is no longer the first step — the moola
    // mantram is.)
    final sankalpam = steps.firstWhere((s) => s.upachara == 'sankalpam');
    expect(sankalpam.voiceOpening.uri, 'manifest://audio.gs.ayyappa.opening');
  });
}
