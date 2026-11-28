/// Recorded-audio proof (28 Nov 2026): the morning ritual flows from the
/// Archana straight into the day's real recording, the chant player plays
/// the Hanuman Chalisa and the Vishnu Sahasranamam recordings, and Settings
/// → About → Audio credits shows SOURCES.md. The CI script records screen
/// and sound (tool/ci_audio_capture_ios.sh with KALPAM_TARGET set to this
/// file) and stops when the test logs `KALPAM_CAPTURE end`.
library;

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kalpam/app/app.dart';
import 'package:kalpam/app/app_state.dart';
import 'package:kalpam/core/audio/audio_manifest.dart';
import 'package:kalpam/core/audio/kalpam_audio.dart';
import 'package:kalpam/core/audio/music_bed.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/core/voice/recitation.dart';
import 'package:kalpam/features/grantham/chant_player_screen.dart';
import 'package:kalpam/features/sannidhanam/pooja_screen.dart';
import 'package:kalpam/features/settings/audio_credits_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _captureLog = File('${Directory.systemTemp.path}/kalpam-capture.log');

void _log(String line) {
  debugPrint(line);
  try {
    _captureLog.writeAsStringSync('$line\n', mode: FileMode.append, flush: true);
  } catch (_) {}
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  var n = 0;
  var converted = false;
  final lang = const String.fromEnvironment('KALPAM_LANG', defaultValue: 'te');

  Future<void> wait(WidgetTester t, int ms) async {
    final end = DateTime.now().add(Duration(milliseconds: ms));
    while (DateTime.now().isBefore(end)) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> shot(WidgetTester t, String name) async {
    if (Platform.isAndroid && !converted) {
      await binding.convertFlutterSurfaceToImage();
      converted = true;
    }
    await wait(t, 400);
    n++;
    await binding.takeScreenshot('d${n.toString().padLeft(2, '0')}-$name');
    _log('KALPAM_REPORT screenshot d${n.toString().padLeft(2, '0')}-$name');
  }

  Future<void> tapKey(WidgetTester t, Key k) async {
    await t.ensureVisible(find.byKey(k));
    await wait(t, 300);
    await t.tap(find.byKey(k));
    await wait(t, 600);
  }

  void mark(String what) => _log('KALPAM_CAPTURE $what t=${DateTime.now().toIso8601String()}');

  testWidgets('day song after the Archana; Hanuman Chalisa and Vishnu Sahasranamam recordings; audio credits', (t) async {
    // Monday 30 Nov 2026, 6:35 AM IST: Day God = Shiva, day song = Lingashtakam.
    final fixed = DateTime.parse('2026-11-30T06:35:00+05:30');
    SharedPreferences.setMockInitialValues({
      'onboarded': true, 'lang': lang, 'city': 'hyderabad', 'archanaFormLast': 'short',
      'remindMorning': '06:30', 'remindEvening': '18:30',
    });
    try {
      _captureLog.writeAsStringSync('');
    } catch (_) {}
    final repo = await PackRepository.load(rootBundle.loadString);
    await AudioManifest.load(rootBundle);
    if (AudioManifest.instance.bundled.contains(MusicBed.assets[BedTrack.om])) MusicBed.instance.available.add(BedTrack.om);
    final state = AppState(repo: repo, prefs: await SharedPreferences.getInstance(), clock: () => fixed);
    await KalpamAudio.init();
    PoojaScreen.debugUseSensors = false;
    await t.pumpWidget(KalpamApp(state: state));
    await wait(t, 1500);

    final ids = AudioManifest.instance.bundledTracks.map((x) => x.id).toList();
    _log('KALPAM_REPORT bundled recordings (${ids.length}): ${ids.join(', ')}');
    for (final s in ['hanuman_chalisa', 'vishnu_sahasranamam', 'harivarasanam', 'lalitha_sahasranamam', 'lingashtakam']) {
      _log('KALPAM_REPORT $s recording: ${Recitation.recordingFor(repo.stotras[s]!.sung) ?? 'NOT BUNDLED (placeholder voice)'}');
    }

    // 1. Morning ritual: Archana (Short 16, read aloud), then the day song.
    await t.scrollUntilVisible(find.byKey(const ValueKey('ritual-morning')), 250, scrollable: find.byType(Scrollable).first);
    await tapKey(t, const ValueKey('ritual-morning'));
    mark('ritual-open');
    for (var guard = 0; guard < 10 && find.byKey(const Key('recite-archana')).evaluate().isEmpty; guard++) {
      await tapKey(t, const Key('ritual-next'));
      await wait(t, 800);
    }
    await tapKey(t, const Key('recite-archana'));
    mark('archana-start');
    await wait(t, 3000);
    await shot(t, 'archana-reciting');
    final archana = KalpamAudio.instance.program;
    for (var i = 0; i < 240 && identical(KalpamAudio.instance.program, archana); i++) {
      await wait(t, 500);
    }
    mark('archana-done');
    await wait(t, 1500);
    final song = KalpamAudio.instance.program;
    _log('KALPAM_REPORT after archana: ${KalpamAudio.instance.debugNowPlaying()} bedActive=${MusicBed.instance.active}');
    expect(song?.id, startsWith('daysong:'), reason: 'the day song follows the Archana');
    expect(song!.playing, isTrue);
    await wait(t, 4000);
    await shot(t, 'day-song-lingashtakam-playing');
    await wait(t, 20000); // let it be heard
    _log('KALPAM_REPORT day song: ${KalpamAudio.instance.debugNowPlaying()}');
    mark('day-song-heard');
    KalpamApp.navigatorKey.currentState?.maybePop();
    await wait(t, 1500);

    // 2. Chant player: the two recordings Sharath asked to see.
    for (final s in ['hanuman_chalisa', 'vishnu_sahasranamam']) {
      final rec = Recitation.recordingFor(repo.stotras[s]!.sung);
      KalpamApp.navigatorKey.currentState!.push(MaterialPageRoute(builder: (_) => ChantPlayerScreen(stotraId: s)));
      await wait(t, 1500);
      if (rec == null) {
        _log('KALPAM_REPORT $s: recording NOT BUNDLED, no playing screenshot taken');
      } else {
        await KalpamAudio.instance.play();
        await wait(t, 8000);
        _log('KALPAM_REPORT $s playing: ${KalpamAudio.instance.debugNowPlaying()}');
        await shot(t, '$s-playing');
        mark('$s-heard');
        await KalpamAudio.instance.pause();
      }
      KalpamApp.navigatorKey.currentState!.pop();
      await wait(t, 1200);
    }

    // 3. Settings → About → Audio credits.
    KalpamApp.navigatorKey.currentState!.push(MaterialPageRoute(builder: (_) => const AudioCreditsScreen()));
    await wait(t, 1500);
    await shot(t, 'audio-credits-top');
    final cc = find.byWidgetPredicate((w) => w is SelectableText && (w.data ?? '').contains('5W7WOMBWP0s'));
    await t.scrollUntilVisible(cc, 300,
        scrollable: find.descendant(of: find.byKey(const ValueKey('audio-credits-list')), matching: find.byType(Scrollable)).first);
    await wait(t, 500);
    await shot(t, 'audio-credits-youtube-cc-by');
    KalpamApp.navigatorKey.currentState!.pop();
    await wait(t, 800);
    mark('end');
  }, timeout: const Timeout(Duration(minutes: 12)));
}
