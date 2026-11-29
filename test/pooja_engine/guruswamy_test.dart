import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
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
    final files = {
      for (final t in (manifest['tracks'] as List).cast<Map<String, dynamic>>()) t['id'] as String: t['file'] as String,
    };
    for (final p in d.poojas) {
      for (final s in p.steps) {
        final silent = {'bell', 'coconut', 'shankh'}.contains(s.upachara);
        expect(s.voice.uri.startsWith('manifest://audio.gs.ayyappa.step_'), !silent, reason: '${p.id}/${s.upachara}');
        if (!silent) expect(File(files[s.voice.uri.substring(11)]!).existsSync(), isTrue);
      }
    }
    final full = d.pooja('guruswamy_nitya')!;
    expect(full.steps.length, 36);
    expect(full.steps.first.voice.uri, 'manifest://audio.gs.ayyappa.step_01');
    expect(full.steps.last.upachara, 'closing');
    expect(repo.stotras['ayyappa_saranam_108']!.sung.uri, 'manifest://audio.gs.ayyappa.archana_108');
  });

  test('hands-on: a finished step waits for Guruswamy to finish speaking it', () async {
    final d = repo.deities['ayyappa']!;
    final voice = _RecordedVoice(missing: {'manifest://audio.gs.ayyappa.step_05a'});
    final s = PoojaSession(
      deity: d, vidhanam: d.pooja('nitya5')!, mode: PoojaMode.handsOn,
      bridge: SanctumBridge(), lang: 'te', sankalpamText: 'సంకల్పం', voice: voice, timeScale: 0.001,
    );
    await s.start();
    expect(voice.played, ['manifest://audio.gs.ayyappa.step_05'], reason: 'split halves not bundled: the whole step plays');
    expect(voice.spoken, isEmpty, reason: 'the recording replaces the spoken text');
    s.recognizer.tap(const Vec(0.5, 0.5));
    expect(s.step.upachara, 'sankalpam', reason: 'still speaking');
    expect(s.waitingForVoice, isTrue);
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
      deity: d, vidhanam: d.pooja('nitya5')!, mode: PoojaMode.handsOn,
      bridge: SanctumBridge(), lang: 'te', devoteeName: 'రాము', gotra: 'భారద్వాజ', voice: voice,
      timeScale: 1, namePauseSeconds: 0.2,
    );
    await s.start();
    expect(s.step.upachara, 'sankalpam');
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

  test('bundled Guruswamy files are exactly the manifest set, no stale copies, all the 0.17 re-mix', () {
    final manifest = jsonDecode(File('assets/audio/manifest.json').readAsStringSync()) as Map<String, dynamic>;
    final gs = [
      for (final t in (manifest['tracks'] as List).cast<Map<String, dynamic>>())
        if ((t['id'] as String).startsWith('audio.gs.')) t,
    ];
    final onDisk = Directory('assets/audio/guruswamy').listSync().whereType<File>().map((f) => f.path).toSet();
    expect(onDisk, {for (final t in gs) t['file'] as String});
    expect(gs.length, 41);
    for (final t in gs) {
      expect((t['encoding'] as String), contains('0.17'), reason: t['id'] as String);
    }
  });
}
