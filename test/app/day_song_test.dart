import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/app/app.dart';
import 'package:kalpam/app/app_state.dart';
import 'package:kalpam/core/audio/audio_manifest.dart';
import 'package:kalpam/core/audio/audio_program.dart';
import 'package:kalpam/core/audio/kalpam_audio.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/features/bhajans/bhajan_player_screen.dart';
import 'package:kalpam/features/grantham/chant_player_screen.dart';
import 'package:kalpam/features/settings/audio_credits_screen.dart';
import 'package:kalpam/core/voice/voice_guide.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/audio/fakes.dart';

/// The real manifest, with every listed MP3 treated as bundled.
AudioManifest allBundled() {
  final j = jsonDecode(File('assets/audio/manifest.json').readAsStringSync()) as Map<String, dynamic>;
  final tracks = {
    for (final t in (j['tracks'] as List).cast<Map<String, dynamic>>()) t['id'] as String: AudioTrack.fromJson(t),
  };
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

  Future<AppState> boot(WidgetTester t, String date, {String lang = 'en'}) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    VoiceGuide.spokenLog = [];
    SharedPreferences.setMockInitialValues({'onboarded': true, 'lang': lang, 'city': 'hyderabad', 'archanaFormLast': 'short'});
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

  testWidgets('Sankalpam play: Guruswamy 05a, his prompt, the name pause, then 05b; nothing before the tap', (t) async {
    final state = await boot(t, '2026-12-02T06:30:00+05:30'); // Wednesday, Ayyappa
    expect(state.deity.id, 'ayyappa');
    await t.runAsync(() => state.saveFamilyProfile(name: 'Sharath', gotra: 'Bharadwaja'));
    await t.scrollUntilVisible(find.byKey(const ValueKey('rituals-card')), 300);
    await t.ensureVisible(find.byKey(const ValueKey('ritual-morning')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('ritual-morning')));
    await t.pumpAndSettle();
    expect(KalpamAudio.instance.program, isNull, reason: 'no audio until the devotee taps play');

    Future<void> pumps() async {
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    await t.ensureVisible(find.byKey(const Key('speak-sankalpam')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('speak-sankalpam')));
    await pumps();
    expect(KalpamAudio.instance.program!.id, 'sankalpam:ayyappa:a');
    expect(KalpamAudio.instance.program!.playing, isTrue);
    expect(find.byKey(const Key('stop-sankalpam')), findsOneWidget);
    tracks.last.skipAhead(const Duration(seconds: 5));
    await pumps();
    expect(KalpamAudio.instance.program!.id, 'sankalpam:ayyappa:prompt');
    tracks.last.skipAhead(const Duration(seconds: 5));
    await pumps();
    expect(find.byKey(const Key('ritual-sankalpam-name-line')), findsOneWidget);
    expect(find.text('Bharadwaja గోత్రోద్భవస్య Sharath నామధేయస్య'), findsOneWidget);
    expect(find.text('Bharadwaja gotrodbhavasya Sharath namadheyasya'), findsOneWidget);
    // No Continue button: the pause lasts exactly 5 seconds, then 05b plays.
    expect(find.byKey(const Key('ritual-sankalpam-resume')), findsNothing);
    await t.pump(const Duration(milliseconds: 3800)); // pumps() already ran ~0.6 s of it
    expect(KalpamAudio.instance.program!.id, 'sankalpam:ayyappa:prompt');
    expect(find.byKey(const Key('ritual-sankalpam-name-line')), findsOneWidget);
    await t.pump(const Duration(milliseconds: 1000));
    await pumps();
    expect(KalpamAudio.instance.program!.id, 'sankalpam:ayyappa:b');
    expect(KalpamAudio.instance.program!.playing, isTrue);
    tracks.last.skipAhead(const Duration(seconds: 5));
    await pumps();
    expect(find.byKey(const Key('stop-sankalpam')), findsNothing);
    expect(find.byKey(const Key('speak-sankalpam')), findsOneWidget);
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    VoiceGuide.spokenLog = null;
  });

  testWidgets('chant player: Vishnu Sahasranamam plays its recording, alternate rendition selectable', (t) async {
    await boot(t, '2026-11-28T06:30:00+05:30');
    KalpamApp.navigatorKey.currentState!.push(MaterialPageRoute(builder: (_) => const ChantPlayerScreen(stotraId: 'vishnu_sahasranamam')));
    await t.pumpAndSettle();
    expect(find.text("Guruswamy's voice for this is coming. Follow the text on screen."), findsNothing);
    expect(find.byKey(const ValueKey('rendition-0')), findsOneWidget);
    expect(find.text('Tangirala Lakshmi Murty'), findsOneWidget);
    expect(find.text('Shubhakrith'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('rendition-1')));
    await t.pumpAndSettle();
    expect(KalpamAudio.instance.program!.id, 'stotra:vishnu_sahasranamam#1');
    KalpamApp.navigatorKey.currentState!.pop();
    await t.pumpAndSettle();
  });

  testWidgets('recording-only song (Sai Baba Chalisa) plays in full with a lyrics-to-follow note', (t) async {
    await boot(t, '2026-11-26T06:30:00+05:30');
    KalpamApp.navigatorKey.currentState!.push(MaterialPageRoute(builder: (_) => const BhajanPlayerScreen(bhajanId: 'sai_baba_chalisa')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('lyrics-to-follow')), findsOneWidget);
    expect(find.text("Guruswamy's voice for this is coming. Follow the text on screen."), findsNothing);
    await t.pump(const Duration(milliseconds: 200));
    expect(KalpamAudio.instance.program!.playing, isTrue, reason: 'one tap: the player opens already playing');
    await t.tap(find.byKey(const ValueKey('bhajan-play')));
    KalpamApp.navigatorKey.currentState!.pop();
    await t.pumpAndSettle();
  });

  testWidgets('Wednesday: the Ayyappa Archana plays the Guruswamy recording, not TTS', (t) async {
    final state = await boot(t, '2026-12-02T06:30:00+05:30'); // Wednesday, Ayyappa
    expect(state.deity.id, 'ayyappa');
    await t.scrollUntilVisible(find.byKey(const ValueKey('rituals-card')), 300);
    await t.ensureVisible(find.byKey(const ValueKey('ritual-morning')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('ritual-morning')));
    await t.pumpAndSettle();
    for (var guard = 0; guard < 10 && find.byKey(const Key('recite-archana')).evaluate().isEmpty; guard++) {
      await t.ensureVisible(find.byKey(const Key('ritual-next')));
      await t.tap(find.byKey(const Key('ritual-next')));
      for (var i = 0; i < 4; i++) {
        await t.pump(const Duration(milliseconds: 150));
      }
    }
    await t.ensureVisible(find.byKey(const Key('recite-archana')));
    await t.tap(find.byKey(const Key('recite-archana')));
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 150));
    }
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
    KalpamShell.tabIndex.value = 4;
    await t.pumpAndSettle();
    KalpamApp.navigatorKey.currentState!.push(MaterialPageRoute(builder: (_) => AudioCreditsScreen(bundle: _FileBundle())));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await t.pumpAndSettle();
    final text = File('assets/audio/SOURCES.md').readAsStringSync();
    // Every CC-BY YouTube attribution is on screen.
    for (final id in ['5W7WOMBWP0s', 'AbUKtKzCpk8', 'BWYvMr7OnZo', 'MC4cVGCizAk', 'vhm256mN1rU', 'ZF-VZTR3Ds8', 'bEnI2qJB3sA', 'k_j2US37fdM', 'MfxsA460LiE', 'uMMYWHcMalQ', 'ge3-d9DHfug']) {
      expect(text, contains(id));
      await t.scrollUntilVisible(find.textContaining(id), 200, scrollable: find.byType(Scrollable).first);
      expect(find.textContaining(id), findsOneWidget, reason: id);
    }
  });
}
