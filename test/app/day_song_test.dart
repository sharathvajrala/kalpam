import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/app/app.dart';
import 'package:kalpam/app/app_state.dart';
import 'package:kalpam/core/audio/audio_manifest.dart';
import 'package:kalpam/core/audio/audio_program.dart';
import 'package:kalpam/core/audio/kalpam_audio.dart';
import 'package:kalpam/core/audio/sequence_program.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/features/bhajans/bhajan_player_screen.dart';
import 'package:kalpam/features/grantham/chant_player_screen.dart';
import 'package:kalpam/features/settings/audio_credits_screen.dart';
import 'package:kalpam/core/voice/recitation.dart';
import 'package:kalpam/core/voice/voice_guide.dart';
import 'package:kalpam/core/rituals/daily_rituals.dart';
import 'package:kalpam/features/rituals/ritual_screen.dart';
import 'package:kalpam/features/sannidhanam/pooja_setup_screen.dart';
import 'package:kalpam/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/audio/fakes.dart';

/// The real manifest, with every listed MP3 treated as bundled.
AudioManifest allBundled() {
  final j = jsonDecode(File('assets/audio/manifest.json').readAsStringSync()) as Map<String, dynamic>;
  final tracks = {for (final t in (j['tracks'] as List).cast<Map<String, dynamic>>()) t['id'] as String: AudioTrack.fromJson(t)};
  return AudioManifest(tracks, {for (final t in tracks.values) t.file});
}

class _FileBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async => ByteData.sublistView(File(key).readAsBytesSync());
}

void main() {
  final tracks = <FakeTrack>[];
  setUp(() async {
    tracks.clear();
    debugRecordingPlayer = () {
      final f = FakeTrack(const Duration(seconds: 3));
      tracks.add(f);
      return f;
    };
    AudioManifest.instance = allBundled();
  });
  tearDown(() {
    debugRecordingPlayer = null;
    AudioManifest.instance = AudioManifest(const {}, const {});
  });

  /// [god] pins a god (Ayyappa now leads only when chosen or pinned: since
  /// 29 Nov 2026 Wednesday's Day God is Ganesha).
  Future<AppState> boot(WidgetTester t, String date, {String lang = 'en', String? god}) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    VoiceGuide.spokenLog = [];
    SharedPreferences.setMockInitialValues({
      'onboarded': true,
      'lang': lang,
      'city': 'hyderabad',
      'archanaFormLast': 'short',
      'deity': ?god,
      if (god != null) 'godPinned': true,
    });
    final repo = await t.runAsync(() => PackRepository.load((p) => File(p).readAsString()));
    final fixed = DateTime.parse(date);
    final state = AppState(repo: repo!, prefs: await SharedPreferences.getInstance(), clock: () => fixed);
    KalpamShell.tabIndex.value = 0;
    await t.pumpWidget(KalpamApp(state: state));
    await t.pumpAndSettle();
    return state;
  }

  testWidgets('Monday: the Archana flows straight into the Lingashtakam recording', (t) async {
    final state = await boot(t, '2026-11-30T06:30:00+05:30'); // Monday, Shiva
    expect(state.deity.id, 'shiva');
    await t.scrollUntilVisible(find.byKey(const ValueKey('rituals-card')), 300);
    await t.ensureVisible(find.byKey(const ValueKey('ritual-morning')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('ritual-morning')));
    await t.pumpAndSettle();

    // Through the Sankalpam and Deepam, then offer every flower.
    for (var guard = 0; guard < 40 && find.byKey(const ValueKey('song-lingashtakam')).evaluate().isEmpty; guard++) {
      final offer = find.byKey(const Key('offer-flower'));
      final target = offer.evaluate().isNotEmpty ? offer : find.byKey(const Key('ritual-next'));
      await t.ensureVisible(target);
      await t.tap(target);
      for (var i = 0; i < 4; i++) {
        await t.pump(const Duration(milliseconds: 150));
      }
    }
    await t.pump(const Duration(milliseconds: 300));
    final p = KalpamAudio.instance.program;
    expect(p, isA<PlaylistProgram>(), reason: 'the day song is playing');
    expect(p!.title, 'Lingashtakam');
    expect(p.playing, isTrue);
    expect((p as PlaylistProgram).current.usesRecording, isTrue, reason: 'a real recording, not TTS');
    expect(find.text("Guruswamy's voice for this is coming. Follow the text on screen."), findsNothing);

    // The recording ends: the ritual moves on to the aarti by itself.
    tracks.last.skipAhead(const Duration(seconds: 5));
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(const ValueKey('song-lingashtakam')), findsNothing);
    expect(find.text('Aarti'), findsWidgets);
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    VoiceGuide.spokenLog = null;
  });

  testWidgets('Morning queue: Guruswamy\'s closing file, once bundled, plays after the Archana and before the song', (t) async {
    final state = await boot(t, '2026-12-02T06:30:00+05:30', god: 'ayyappa');
    final q = RitualScreen.morningQueue(state.ritualPlan(RitualSlot.morning), lookupAppLocalizations(const Locale('en')))!;
    expect(
      [for (final s in q) s.id],
      // Saranam x3 opens the Sankalpam and the Archana (founder, 29 Nov 2026).
      ['opening', 'sankalpam-05a', 'sankalpam-prompt', 'name-pause', 'sankalpam-05b', 'mantram', 'archana-16', 'archana-closing', 'song:harivarasanam'],
    );
    expect(q[0].asset, 'assets/audio/guruswamy/ayyappa-saranam-x3-guruswamy.mp3');
    expect(q[5].asset, q[0].asset, reason: 'one file, two openings (founder repeat)');
    expect(q[7].asset, 'assets/audio/guruswamy/archana-closing-guruswamy.mp3');
    expect(RitualScreen.morningQueue(state.ritualPlan(RitualSlot.evening), lookupAppLocalizations(const Locale('en'))), isNull);
  });

  testWidgets('Thursday: after the Archana, Guru Stotram then Sai Saranam (audio only, no lyrics view)', (t) async {
    final state = await boot(t, '2026-12-03T06:30:00+05:30'); // Thursday, Sai Baba
    expect(state.deity.id, 'sai_baba');
    // Sai's Archana is the devotee's own (names on screen, no recording), so
    // the songs play as the step right after it, in this order.
    final steps = state.ritualPlan(RitualSlot.morning).steps;
    final kinds = steps.map((s) => s.kind).toList();
    expect(kinds.indexOf(RitualStepKind.song), kinds.indexOf(RitualStepKind.archana) + 1);
    final songs = steps.firstWhere((s) => s.kind == RitualStepKind.song).songs;
    expect([for (final s in songs) s.id], ['guru_stotram', 'sai_saranam']);
    expect([for (final s in songs) Recitation.recordingFor(s.audio)], ['assets/audio/guru-stotram.mp3', 'assets/audio/sai-saranam.mp3']);
    debugPrint('KALPAM_PROOF thursday after-archana: ${[for (final s in songs) '${s.id} ${Recitation.recordingFor(s.audio)}'].join(' | ')}');
    expect(state.repo.bhajans['sai_saranam']!.songLyrics, isNull, reason: 'no Appendix A draft shipped');
    KalpamApp.navigatorKey.currentState!.push(MaterialPageRoute(builder: (_) => const BhajanPlayerScreen(bhajanId: 'sai_saranam')));
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const ValueKey('bhajan-title')), findsOneWidget);
    expect(find.byKey(const Key('bhajan-lyrics')), findsNothing, reason: 'audio only');
    KalpamApp.navigatorKey.currentState!.pop();
    await t.pumpAndSettle();
  });

  testWidgets('Sai Ashtottaram: one 108-name cycle on every surface (Grantham, ritual, sanctum, My God, Bhajans)', (t) async {
    const cycle = 'assets/audio/sai-ashtottaram.mp3';
    final state = await boot(t, '2026-12-03T06:30:00+05:30'); // Thursday, Sai Baba
    expect(state.deity.id, 'sai_baba');
    final st = state.repo.stotras['sai_baba_ashtottaram']!;
    expect(st.sung.uri, 'manifest://audio.cc.sai_ashtottaram');
    expect(Recitation.recordingFor(st.sung), cycle);
    // My God -> Chanting: the first chant that can be heard is this one, and it plays the cycle.
    expect(Recitation.firstHeard([...state.deity.chantings, ...state.deity.stotras], state.repo.stotras)!.id, 'sai_baba_ashtottaram');
    final chant = find.byKey(const ValueKey('my-god-chant'));
    await t.scrollUntilVisible(chant, 300);
    await t.ensureVisible(chant);
    await t.pumpAndSettle();
    await t.tap(chant);
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(milliseconds: 500));
    final p = KalpamAudio.instance.program! as ChantProgram;
    expect(p.id, 'stotra:sai_baba_ashtottaram#0');
    expect(p.recordingAsset, cycle);
    expect(p.playing, isTrue, reason: 'one tap: it opens playing');
    debugPrint('KALPAM_PROOF my-god chanting plays ${p.recordingAsset} (${p.title})');
    // The 16 names on screen keep their measured timings; nothing lit beyond name 16.
    expect(st.lines.first.tSung, (0, 8160));
    expect(st.lines.last.tSung, (104980, 111980), reason: 'name 16 ends where name 17 begins');
    expect(find.byKey(const ValueKey('chant-beyond-text')), findsNothing);
    KalpamApp.navigatorKey.currentState!.pop();
    await t.pumpAndSettle();
    // Thursday ritual: the Archana plays the cycle, then Guru Stotram and Sai Saranam.
    final q = RitualScreen.morningQueue(state.ritualPlan(RitualSlot.morning), lookupAppLocalizations(const Locale('en')))!;
    final archana = q.firstWhere((s) => s.id == 'archana-16');
    expect(archana.asset, cycle);
    expect([for (final s in q) if (s.id.startsWith('song:')) s.id], ['song:guru_stotram', 'song:sai_saranam']);
    // Sanctum 5-minute Archana: the same file as its voice.
    final step = PoojaChoices.archanaStep(state.repo, state.repo.deities['sai_baba']!)!;
    expect(Recitation.recordingFor(step.voice), cycle);
    // Founder, 1 Dec 2026: no "5-minute" promise on Sai's Archana; other gods keep it.
    final sai = PoojaChoices.of(state.repo, state.repo.deities['sai_baba']!).first.vidhanam;
    expect(sai.name.of('en'), 'Sai Baba Archana — with full Ashtottaram');
    expect(sai.name.of('te'), 'సాయిబాబా అర్చన — సంపూర్ణ అష్టోత్తరంతో');
    expect(sai.name.of('en'), isNot(contains('5')));
    for (final id in ['shiva', 'hanuman', 'ganapathy', 'lakshmi', 'venkateswara', 'surya', 'ayyappa']) {
      expect(PoojaChoices.of(state.repo, state.repo.deities[id]!).first.vidhanam.name.of('en'), '5-minute Archana', reason: id);
    }
    // Bhajans tab: the stotra's recording is the cycle (listed as a recorded song).
    expect(Recitation.hasRecording(st), isTrue);
  });

  testWidgets('the full 64-min Sai track is gone from the manifest and the bundle', (t) async {
    final j = jsonDecode(File('assets/audio/manifest.json').readAsStringSync()) as Map<String, dynamic>;
    final files = [for (final x in j['tracks'] as List) (x as Map)['file'] as String];
    expect(files, isNot(contains('assets/audio/sai-telugu-songs.mp3')));
    expect(File('assets/audio/sai-telugu-songs.mp3').existsSync(), isFalse);
    expect(files, contains('assets/audio/sai-ashtottaram.mp3'));
    expect(File('assets/audio/sai-ashtottaram.mp3').lengthSync(), lessThan(7 * 1024 * 1024));
  });

  testWidgets('Morning ritual plays as one queue: 05a, prompt, 5.0 s pause, 05b, Archana 16, closing slot, day song; no taps after Play', (
    t,
  ) async {
    final seqs = <FakeSequence>[];
    debugSequencePlayer = () {
      final f = FakeSequence(lengthOf: (a) => a == pauseAsset ? namePauseDuration : const Duration(seconds: 3));
      seqs.add(f);
      return f;
    };
    addTearDown(() => debugSequencePlayer = null);
    // Guruswamy's closing file is still being rendered: not in this build.
    final m = allBundled();
    AudioManifest.instance = AudioManifest(m.tracks, {...m.bundled}..remove('assets/audio/guruswamy/archana-closing-guruswamy.mp3'));
    final state = await boot(t, '2026-12-02T06:30:00+05:30', god: 'ayyappa'); // Ayyappa pinned
    expect(state.deity.id, 'ayyappa');
    await t.runAsync(() => state.saveFamilyProfile(name: 'Sharath', gotra: 'Bharadwaja'));
    await t.scrollUntilVisible(find.byKey(const ValueKey('rituals-card')), 300);
    await t.ensureVisible(find.byKey(const ValueKey('ritual-morning')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('ritual-morning')));
    await t.pumpAndSettle();
    expect(KalpamAudio.instance.program, isNull, reason: 'no audio until the devotee taps play');

    Future<void> pumps() async {
      for (var i = 0; i < 4; i++) {
        await t.pump(const Duration(milliseconds: 60));
      }
    }

    Future<void> play(Duration d) async {
      seqs.last.advance(d);
      await pumps();
    }

    await t.ensureVisible(find.byKey(const Key('speak-sankalpam')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('speak-sankalpam')));
    await pumps();
    final p = KalpamAudio.instance.program! as SequenceProgram;
    // Exactly the contract's queue, each segment once, nothing else.
    expect(
      [for (final s in p.segments) s.id],
      ['opening', 'sankalpam-05a', 'sankalpam-prompt', 'name-pause', 'sankalpam-05b', 'mantram', 'archana-16', 'song:harivarasanam'],
    );
    expect(seqs.single.assets[0], contains('ayyappa-saranam-x3'));
    expect(seqs.single.assets[2], contains('step-05-prompt-guruswamy'));
    expect(seqs.single.assets[3], pauseAsset);
    expect(seqs.single.assets[5], contains('ayyappa-saranam-x3'), reason: 'the Archana opening');
    expect(seqs.single.assets[6], contains('archana-16-names'));
    expect(seqs.single.assets.where((a) => a.contains('archana-108')), isEmpty);
    expect(p.repeat, Repeat.none);
    p.repeat = Repeat.all;
    expect(p.repeat, Repeat.none, reason: 'repeat cannot be turned on');
    expect(p.playing, isTrue);
    expect(p.segment.id, 'opening');
    await play(const Duration(seconds: 3)); // saranam x3
    expect(p.segment.id, 'sankalpam-05a');
    await play(const Duration(seconds: 3)); // 05a
    expect(p.segment.id, 'sankalpam-prompt');
    await play(const Duration(seconds: 3)); // prompt
    expect(p.segment.id, 'name-pause');
    expect(find.byKey(const Key('ritual-sankalpam-name-line')), findsOneWidget);
    expect(find.text('Bharadwaja gotrodbhavasya Sharath namadheyasya'), findsOneWidget);
    expect(find.byKey(const Key('ritual-sankalpam-resume')), findsNothing, reason: 'no Continue button');
    await play(const Duration(milliseconds: 4900));
    expect(p.segment.id, 'name-pause', reason: 'the pause lasts the full 5.0 s');
    await play(const Duration(milliseconds: 100));
    expect(p.segment.id, 'sankalpam-05b');
    expect(find.byKey(const Key('ritual-sankalpam-name-line')), findsNothing);
    await play(const Duration(seconds: 3)); // 05b
    expect(p.segment.id, 'mantram');
    await play(const Duration(seconds: 3)); // saranam x3, the Archana opening
    expect(p.segment.id, 'archana-16');
    expect(find.text('Sankalpam completed', skipOffstage: false), findsOneWidget);
    await play(const Duration(seconds: 3)); // the Archana
    expect(p.segment.id, 'song:harivarasanam');
    expect(
      find.text('Sarve Jana Sukhino Bhavantu — Archana completed'),
      findsOneWidget,
      reason: 'the closing slot shows its line until Guruswamy\'s file lands',
    );
    await play(const Duration(seconds: 3)); // the day's song
    expect(p.finished, isTrue);
    expect(find.byKey(const Key('ritual-complete')), findsOneWidget);
    expect(seqs.single.loads, 1, reason: 'one queue, loaded once, all joins preloaded');
    expect(p.log.where((l) => l.contains(' start #')).length, 8, reason: 'each segment exactly once');
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    VoiceGuide.spokenLog = null;
  });

  testWidgets('chant player: Vishnu Sahasranamam plays its recording; no switcher for an alternate the build does not ship (N6)', (t) async {
    await boot(t, '2026-11-28T06:30:00+05:30');
    KalpamApp.navigatorKey.currentState!.push(MaterialPageRoute(builder: (_) => const ChantPlayerScreen(stotraId: 'vishnu_sahasranamam')));
    await t.pumpAndSettle();
    expect(find.text("Guruswamy's voice for this is coming. Follow the text on screen."), findsNothing);
    expect(KalpamAudio.instance.program!.id, 'stotra:vishnu_sahasranamam#0');
    expect(find.byKey(const ValueKey('rendition-0')), findsNothing, reason: 'the _alt track is gone from the manifest');
    expect(find.byKey(const ValueKey('chant-mode')), findsNothing, reason: 'N7: no Learn toggle without a Learn recording');
    KalpamApp.navigatorKey.currentState!.pop();
    await t.pumpAndSettle();
  });

  testWidgets('bhajan player: title and god only, no lyrics, loops by itself, Stop', (t) async {
    await boot(t, '2026-11-26T06:30:00+05:30');
    // Sai Saranam has no verified script yet (bhajan verification, Appendix A).
    KalpamApp.navigatorKey.currentState!.push(MaterialPageRoute(builder: (_) => const BhajanPlayerScreen(bhajanId: 'sai_saranam')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('bhajan-title')), findsOneWidget);
    expect(find.byKey(const ValueKey('bhajan-god')), findsOneWidget);
    expect(find.byKey(const ValueKey('lyrics-to-follow')), findsNothing);
    expect(find.byKey(const ValueKey('current-lyric')), findsNothing);
    expect(KalpamAudio.instance.program!.repeat, Repeat.one, reason: 'a single bhajan loops until the devotee stops it');
    expect(find.text("Guruswamy's voice for this is coming. Follow the text on screen."), findsNothing);
    await t.pump(const Duration(milliseconds: 200));
    expect(KalpamAudio.instance.program!.playing, isTrue, reason: 'one tap: the player opens already playing');
    await t.tap(find.byKey(const ValueKey('bhajan-stop')));
    await t.pump(const Duration(milliseconds: 100));
    expect(KalpamAudio.instance.program!.playing, isFalse, reason: 'Stop ends the sound');
    KalpamApp.navigatorKey.currentState!.pop();
    await t.pumpAndSettle();
  });

  testWidgets('bhajan verification: Guru Stotram shows its verified text line by line; Subrahmanya Ahvanam is a chant', (t) async {
    await boot(t, '2026-11-26T06:30:00+05:30');
    KalpamApp.navigatorKey.currentState!.push(MaterialPageRoute(builder: (_) => const BhajanPlayerScreen(bhajanId: 'guru_stotram')));
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('bhajan-lyrics')), findsOneWidget);
    expect(find.text('akhaṇḍamaṇḍalākāraṃ vyāptaṃ yena carācaram'), findsOneWidget);
    expect(find.byKey(const ValueKey('bhajan-current-verse')), findsOneWidget);
    expect(find.byKey(const ValueKey('bhajan-chant')), findsNothing);
    KalpamApp.navigatorKey.currentState!.pop();
    await t.pumpAndSettle();
    KalpamApp.navigatorKey.currentState!.push(MaterialPageRoute(builder: (_) => const BhajanPlayerScreen(bhajanId: 'subrahmanya_ahvanam')));
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const ValueKey('bhajan-chant')), findsOneWidget);
    expect(find.text('Chant: one name, sung in 3 blocks'), findsOneWidget);
    expect(find.text('Subrahmanyam'), findsNWidgets(3));
    KalpamApp.navigatorKey.currentState!.pop();
    await t.pumpAndSettle();
  });

  testWidgets('Wednesday: the Ayyappa Archana plays the Guruswamy recording, not TTS', (t) async {
    final state = await boot(t, '2026-12-02T06:30:00+05:30', god: 'ayyappa'); // Ayyappa pinned
    expect(state.deity.id, 'ayyappa');
    await t.scrollUntilVisible(find.byKey(const ValueKey('rituals-card')), 300);
    await t.ensureVisible(find.byKey(const ValueKey('ritual-morning')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('ritual-morning')));
    await t.pumpAndSettle();
    bool archanaOn() => KalpamAudio.instance.program?.id == 'archana:ayyappa:recording';
    for (var guard = 0; guard < 10 && !archanaOn() && find.byKey(const Key('recite-archana')).evaluate().isEmpty; guard++) {
      await t.ensureVisible(find.byKey(const Key('ritual-next')));
      await t.tap(find.byKey(const Key('ritual-next')));
      for (var i = 0; i < 4; i++) {
        await t.pump(const Duration(milliseconds: 150));
      }
    }
    // The Archana recording starts by itself when its step opens (no tap).
    expect(archanaOn(), isTrue, reason: 'the Archana starts by itself');
    final p = KalpamAudio.instance.program as ChantProgram;
    expect(p.id, 'archana:ayyappa:recording');
    expect(p.recordingAsset, 'assets/audio/guruswamy/archana-16-names-guruswamy.mp3', reason: 'Short 16 plays the 16-name file');
    expect(p.usesRecording, isTrue);
    expect(tracks, isNotEmpty);
    await KalpamAudio.instance.pause();
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    VoiceGuide.spokenLog = null;
  });

  testWidgets('Settings → About → Audio credits shows the full SOURCES.md', (t) async {
    await boot(t, '2026-11-28T06:30:00+05:30');
    // Reached from Settings → About.
    KalpamShell.tabIndex.value = 3;
    await t.pumpAndSettle();
    KalpamApp.navigatorKey.currentState!.push(MaterialPageRoute(builder: (_) => AudioCreditsScreen(bundle: _FileBundle())));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await t.pumpAndSettle();
    final text = File('assets/audio/SOURCES.md').readAsStringSync();
    // Every CC-BY YouTube attribution is on screen.
    for (final id in [
      '5W7WOMBWP0s',
      'AbUKtKzCpk8',
      'BWYvMr7OnZo',
      'MC4cVGCizAk',
      'vhm256mN1rU',
      'ZF-VZTR3Ds8',
      'bEnI2qJB3sA',
      'k_j2US37fdM',
      'MfxsA460LiE',
      'uMMYWHcMalQ',
      'ge3-d9DHfug',
    ]) {
      expect(text, contains(id));
      await t.scrollUntilVisible(find.textContaining(id), 200, scrollable: find.byType(Scrollable).first);
      expect(find.textContaining(id), findsOneWidget, reason: id);
    }
  });
}
