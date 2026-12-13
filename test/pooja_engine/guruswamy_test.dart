import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/core/audio/audio_program.dart' show QueueGuard;
import 'package:kalpam/core/content/models.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/core/voice/voice_guide.dart';
import 'package:kalpam/pooja_engine/gestures.dart';
import 'package:kalpam/pooja_engine/pooja_session.dart';
import 'package:kalpam/pooja_engine/sanctum_bridge.dart';

/// Plays every manifest:// step "recording" until the test finishes it.
class _RecordedVoice implements VoicePort {
  _RecordedVoice({this.missing = const {}});
  final Set<String> missing;
  final played = <String>[];
  final spoken = <String>[];
  final names = <String>[];
  Completer<void>? current;
  @override
  Future<void> sayName(String te) async => names.add(te);
  @override
  void speak(String text) => spoken.add(text);
  @override
  Future<void>? play(MediaRef ref) {
    if (!ref.uri.startsWith('manifest://') || missing.contains(ref.uri)) return null;
    played.add(ref.uri);
    return (current = Completer<void>()).future;
  }

  void finish() {
    if (current != null && !current!.isCompleted) current!.complete();
  }

  @override
  void stop() {
    if (current != null && !current!.isCompleted) current!.complete();
  }
}

void main() {
  late PackRepository repo;
  setUpAll(() async => repo = await PackRepository.load((p) => File(p).readAsString()));

  test('device TTS is off: speaking never reaches the TTS engine', () async {
    VoiceGuide.spokenLog = null;
    VoiceGuide.debugEngineCalls = 0;
    expect(VoiceGuide.deviceTts, isFalse);
    await VoiceGuide.instance.speak('ఓం స్వామియే శరణం అయ్యప్ప', lang: 'te');
    expect(VoiceGuide.debugEngineCalls, 0);
  });

  test('Ayyappa: every pooja step with a Guruswamy step plays it; the 36-step pooja is fully voiced', () {
    final d = repo.deities['ayyappa']!;
    final manifest = jsonDecode(File('assets/audio/manifest.json').readAsStringSync()) as Map<String, dynamic>;
    final files = {for (final t in (manifest['tracks'] as List).cast<Map<String, dynamic>>()) t['id'] as String: t['file'] as String};
    for (final p in d.poojas) {
      for (final s in p.steps) {
        // Pushpam outside the Nitya Pooja has no recording: step 24 (the
        // 108-name Archana) plays only inside the Guruswamy Nitya Pooja.
        final silent = {'bell', 'coconut', 'shankh'}.contains(s.upachara) || (p.id != 'guruswamy_nitya' && p.id != 'nitya5' && s.upachara == 'pushpam');
        if (p.id == 'nitya5' && s.upachara == 'pushpam') expect(s.voice.uri, endsWith('.step_31'), reason: 'founder 29 Nov: step 31 is its voice');
        if (p.id != 'guruswamy_nitya') expect(s.voice.uri, isNot(contains('step_24')), reason: '${p.id}/${s.upachara}');
        expect(s.voice.uri.startsWith('manifest://audio.gs.ayyappa.step_'), !silent, reason: '${p.id}/${s.upachara}');
        if (!silent) expect(File(files[s.voice.uri.substring(11)]!).existsSync(), isTrue);
      }
    }
    final full = d.pooja('guruswamy_nitya')!;
    expect(full.steps.length, 36);
    expect(full.steps.first.voice.uri, 'manifest://audio.gs.ayyappa.step_01');
    expect(full.steps.last.upachara, 'closing');
    // The 108-name file is step 24's audio; it is never its own track.
    expect(repo.stotras['ayyappa_saranam_108']!.sung.uri, isNot(contains('archana_108')));
    expect(repo.stotras['ayyappa_saranam_108']!.shortSung.uri, 'manifest://audio.gs.ayyappa.archana_16');
  });

  test('hands-on: the recited Sankalpam ends on its recording, then the bell waits for its icon', () async {
    final d = repo.deities['ayyappa']!;
    final voice = _RecordedVoice(missing: {'manifest://audio.gs.ayyappa.step_05a'});
    final s = PoojaSession(
      deity: d,
      vidhanam: d.pooja('nitya5')!,
      mode: PoojaMode.handsOn,
      bridge: SanctumBridge(),
      lang: 'te',
      sankalpamText: 'సంకల్పం',
      voice: voice,
      timeScale: 0.001,
    );
    await s.start();
    // The saranam x3 opening plays first (founder, 29 Nov 2026), then, with
    // the split halves not bundled, the whole step.
    expect(voice.played, ['manifest://audio.gs.ayyappa.opening'], reason: 'the opening comes first');
    voice.finish();
    await Future<void>.delayed(Duration.zero);
    expect(voice.played.last, 'manifest://audio.gs.ayyappa.step_05', reason: 'split halves not bundled: the whole step plays');
    expect(voice.spoken, isEmpty, reason: 'the recording replaces the spoken text');
    // Build-21 R3: the Sankalpam is a recited step in Hands-on: no tap, it
    // ends on its recording (founder, 29 Nov 2026: no tap anywhere in it).
    expect(s.expectedIcon, isNull, reason: 'a recited step waits for no icon');
    expect(s.step.upachara, 'sankalpam', reason: 'still speaking');
    voice.finish();
    await Future<void>.delayed(Duration.zero);
    expect(s.step.upachara, 'bell');
    expect(s.voicePlaying, isFalse, reason: 'the bell has no Guruswamy step');
    s.end();
    s.dispose();
  });

  test('Sankalpam: 05a, a pause with the gotram and name, then 05b on tap', () async {
    final d = repo.deities['ayyappa']!;
    final voice = _RecordedVoice();
    final s = PoojaSession(
      deity: d,
      vidhanam: d.pooja('nitya5')!,
      mode: PoojaMode.handsOn,
      bridge: SanctumBridge(),
      lang: 'te',
      devoteeName: 'రాము',
      gotra: 'భారద్వాజ',
      voice: voice,
      timeScale: 1,
      namePauseSeconds: 0.2,
    );
    await s.start();
    expect(s.step.upachara, 'sankalpam');
    expect(voice.played.last, 'manifest://audio.gs.ayyappa.opening', reason: 'saranam x3 opens the Sankalpam');
    voice.finish();
    await Future<void>.delayed(Duration.zero);
    expect(voice.played.last, 'manifest://audio.gs.ayyappa.step_05a');
    voice.finish();
    await Future<void>.delayed(Duration.zero);
    expect(voice.played.last, 'manifest://audio.gs.ayyappa.step_05_prompt', reason: "Guruswamy's own prompt");
    voice.finish();
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(s.namePause, isTrue);
    expect(s.sankalpamNameTranslit, 'భారద్వాజ gotrodbhavasya రాము namadheyasya');
    expect(voice.names, ['భారద్వాజ గోత్రోద్భవస్య రాము నామధేయస్య']);
    // No tap ends the pause (founder decision 29 Nov 2026): it runs its
    // full length, then 05b plays by itself.
    s.recognizer.tap(const Vec(0.5, 0.5));
    expect(s.offer(PoojaSession.offerIcon), isFalse);
    // D16: during the pause only the bell and shankham sound.
    expect(s.lastTap, 'pause');
    expect(s.offer('deepam'), isFalse);
    expect(s.lastTap, 'pause');
    expect(s.offer('bell'), isFalse);
    expect(s.lastTap, 'sound');
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(s.namePause, isTrue, reason: 'a tap does not cut the pause short');
    expect(voice.played.last, 'manifest://audio.gs.ayyappa.step_05_prompt');
    await Future<void>.delayed(const Duration(milliseconds: 250));
    expect(s.namePause, isFalse);
    expect(voice.played.last, 'manifest://audio.gs.ayyappa.step_05b');
    expect(s.step.upachara, 'sankalpam');
    s.recognizer.tap(const Vec(0.5, 0.5));
    voice.finish();
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(s.step.upachara, isNot('sankalpam'));
    s.end();
    s.dispose();
  });

  test('Sankalpam prompt when no name and gotram are saved: nothing is spoken by the device', () async {
    final d = repo.deities['ayyappa']!;
    final s = PoojaSession(deity: d, vidhanam: d.pooja('nitya5')!, mode: PoojaMode.handsOn, bridge: SanctumBridge(), lang: 'te');
    expect(s.sankalpamNameLine, 'మీ గోత్రం, మీ పేరు చెప్పండి');
    expect(s.hasNameAndGotra, isFalse);
    s.dispose();
  });

  test('Watch Mode: Guruswamy Nitya Pooja plays steps 01-36 once each, in order, by itself; icons answer but never hold it', () async {
    final d = repo.deities['ayyappa']!;
    final voice = _RecordedVoice();
    final bridge = SanctumBridge();
    final cues = <String>[];
    bridge.commands.listen((c) {
      if (c.type == 'cue') cues.add(c.payload['cue'] as String);
    });
    final s = PoojaSession(
      deity: d,
      vidhanam: d.pooja('guruswamy_nitya')!,
      mode: PoojaMode.watch,
      bridge: bridge,
      lang: 'te',
      devoteeName: 'రాము',
      gotra: 'భారద్వాజ',
      voice: voice,
      timeScale: 0.001,
      namePauseSeconds: 5,
    );
    expect(s.guided, isTrue, reason: 'Watch Mode is the guided run');
    expect(s.showsIconBar, isTrue);
    await s.start();
    var guard = 0;
    while (s.status != PoojaStatus.completed && guard++ < 400) {
      if (s.step.upachara == 'archana' || s.stepIndex == 23) {
        // Every icon answers during the Archana step (step 24) and does not move it.
        final at = s.stepIndex;
        // The first icon performs its effect; while it runs the others
        // are inert (and say so), except the bell and shankham, which sound.
        for (final i in PoojaSession.icons) {
          final serial = s.tapSerial;
          expect(s.offer(i), isFalse);
          expect(s.tapSerial, serial + 1, reason: 'every tap answers');
          expect(
            s.lastTap,
            i == 'deepam'
                ? 'effect'
                : (i == 'bell' || i == 'shankh')
                ? 'sound'
                : 'busy',
          );
        }
        expect(s.runningAction, 'deepam');
        s.stopAction();
        expect(s.runningAction, isNull);
        expect(s.stepIndex, at);
      }
      voice.finish();
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
    expect(s.status, PoojaStatus.completed, reason: 'no tap, no Resume: it runs to the end');
    final steps = [for (final u in voice.played) u.split('.').last];
    expect(steps.where((x) => x.startsWith('step_')).toList(), [
      'step_01',
      'step_02',
      'step_03',
      'step_04',
      'step_05a',
      'step_05_prompt',
      'step_05b',
      for (var n = 6; n <= 36; n++) 'step_${n.toString().padLeft(2, '0')}',
    ], reason: 'each step once, in order (step 5 as 05a, prompt, 05b)');
    expect(voice.played.where((u) => u.contains('archana_16') || u.contains('archana_108')), isEmpty);
    expect(cues, isNot(contains('playClosingAudio')), reason: 'nothing plays underneath the steps');
    final log = s.playLog.join('\n');
    expect(log, contains('name pause start (5.0 s)'));
    expect(s.playLog.where((l) => l.contains(' start step ')).length, 36);
    s.dispose();
  });

  test('bundled Guruswamy files are exactly the manifest set, no stale copies, all the founder-approved bed re-mix', () {
    final manifest = jsonDecode(File('assets/audio/manifest.json').readAsStringSync()) as Map<String, dynamic>;
    final gs = [
      for (final t in (manifest['tracks'] as List).cast<Map<String, dynamic>>())
        if ((t['id'] as String).startsWith('audio.gs.') && t['pending'] != true) t,
    ];
    // Slots waiting for Guruswamy's file (shown as text until it lands):
    // Ayyappa's closing and moola mantram, and every other god's own slots
    // on the Ayyappa template (tool/gs_slots.py, project-docs/GURUSWAMY-RENDER-LIST.md).
    final pending = [
      for (final t in (manifest['tracks'] as List).cast<Map<String, dynamic>>())
        if (t['pending'] == true) t,
    ];
    for (final t in pending) {
      expect(t['id'] as String, startsWith('audio.gs.'));
      expect(File(t['file'] as String).existsSync(), isFalse, reason: '${t['id']}: file present, clear pending');
    }
    // Puppy's package (29 Nov 2026): Ayyappa's closing and saranam x3 landed.
    expect(pending.where((t) => (t['id'] as String).startsWith('audio.gs.ayyappa.')), isEmpty);
    final onDisk = Directory('assets/audio/guruswamy').listSync().whereType<File>().map((f) => f.path).toSet();
    expect(onDisk, {for (final t in gs) t['file'] as String});
    // Other gods' live slots: the god-neutral ones share the one shared
    // render; everything else is the god's OWN render, filed under the
    // god's own name — never another god's file. (WS3, 2 Dec 2026: the 54
    // template files landed, plus step_25 and the spoken pushpam / bell /
    // coconut instruction lines; before that only 05b + moola mantram
    // were per-god and the rest were pending slots.)
    for (final t in gs.where((t) => !(t['id'] as String).startsWith('audio.gs.ayyappa.'))) {
      final id = t['id'] as String, g = id.split('.')[2];
      if (id.endsWith('.step_05a') || id.endsWith('.step_05_prompt') || id.endsWith('.step_03') || id.endsWith('.archana_closing')) {
        expect(t['file'], anyOf(startsWith('assets/audio/guruswamy/step-0'), 'assets/audio/guruswamy/archana-closing-guruswamy.mp3'),
            reason: 'only god-neutral files are shared: $id');
        continue;
      }
      expect(t['file'], startsWith('assets/audio/guruswamy/$g-'), reason: id);
    }
    expect(gs.where((t) => (t['id'] as String).startsWith('audio.gs.ayyappa.')).length, 95,
        reason: 'archana_108 removed (it was step 24 under a second name); +3 on 2 Dec 2026: the spoken pushpam / bell / coconut instructions of the everyday flow; +1: the full 108 Saranam chant track (WS4); +1: the 108 Saranam song version (founder-approved 2 Dec 2026); +27 on 6 Dec 2026 (build 1.2.0): the Padi Pooja spoken clips, audio.gs.ayyappa.padi.*; −1 on 6 Dec 2026 (build 1.0.3): the spoken Sharanu Ghosha track removed on the founder\'s ruling — the song version only; +20 on 8 Dec 2026 (Padi scene-completion batch, manifest v11): the 18 fuller step-meaning clips and the instr_abhishekam / instr_naivedyam narration (vidhanam study G-2/G-3); +1 on 13 Dec 2026 (build 1.2.5): the Mandala Deeksha udyapanam mala-removal instruction (audio.gs.ayyappa.mandala.instr_mala_removal)');
    expect(gs.any((t) => t['id'] == 'audio.gs.ayyappa.archana_108'), isFalse);
    // Bed gain, named per track in the manifest. The 2 Dec 2026 standard
    // was a uniform 0.04. Founder order 5 Dec 2026 (build 28) supersedes
    // it for Ayyappa's set: the files of the bed-0.012 re-mix (47 before
    // build 1.0.3 removed the Sharanu Ghosha render, 46 after) — his
    // step files (also the god-neutral shared renders), his archana
    // files and the shared closing render — sit at 0.012 because the bed
    // still covered his voice; he approved the result the same day.
    // Every other god's own files stay at 0.04.
    bool bed012(String file) {
      final base = file.split('/').last;
      return base.startsWith('step-') ||
          base.startsWith('ayyappa-') ||
          base == 'archana-16-names-guruswamy.mp3' ||
          base == 'archana-closing-guruswamy.mp3' ||
          // Scene-completion batch (8 Dec 2026): the new Padi narration
          // was rendered at the Ayyappa gain 0.012 per the batch brief —
          // the 18 step meanings and the two booklet-phase instructions.
          // The Dec-5 Padi set (salutations, instr_*) stays at its 0.04.
          (base.startsWith('padi-step-') && base.endsWith('-meaning.mp3')) ||
          base == 'padi-instr-abhishekam.mp3' ||
          // Build 1.2.5 (13 Dec 2026): the Mandala udyapanam's
          // mala-removal instruction was rendered at the Ayyappa gain
          // 0.012 per the batch brief (the step's own pack text).
          base == 'mandala-instr-mala-removal.mp3' ||
          base == 'padi-instr-naivedyam.mp3';
    }

    for (final t in gs) {
      expect((t['encoding'] as String), contains(bed012(t['file'] as String) ? '0.012' : '0.04'), reason: t['id'] as String);
    }
  });

  test('repetition guard: a recording plays at most once in a pooja; the 5-minute Archana queue has no step 24', () async {
    final d = repo.deities['ayyappa']!;
    final gs = d.pooja('guruswamy_nitya')!;
    final v = PoojaVidhanam(id: 'dupe', name: gs.name, lengthMin: 1, steps: [gs.steps[0], gs.steps[1], gs.steps[0]]);
    final voice = _RecordedVoice();
    QueueGuard.log.clear();
    final s = PoojaSession(
      deity: d,
      vidhanam: v,
      mode: PoojaMode.watch,
      bridge: SanctumBridge(),
      lang: 'te',
      voice: voice,
      timeScale: 0.001,
    );
    await s.start();
    expect(s.playLog.first, contains('repeated=step_01'), reason: 'the queue log shows the repeat before a build ships');
    for (var i = 0; i < 200 && s.status != PoojaStatus.completed; i++) {
      voice.finish();
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(voice.played, ['manifest://audio.gs.ayyappa.step_01', 'manifest://audio.gs.ayyappa.step_02']);
    expect(QueueGuard.log.single, contains('KALPAM_REPEAT_BLOCKED pooja:dupe manifest://audio.gs.ayyappa.step_01'));
    s.dispose();
  });
}
