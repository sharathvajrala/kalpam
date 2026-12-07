// Grantham, after the build-21 audit (R4, R5, N3; founder decision D-A:
// no device-TTS voice, honest surfaces only).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/app/app.dart';
import 'package:kalpam/app/app_state.dart';
import 'package:kalpam/features/grantham/grantham_screen.dart';
import 'package:kalpam/core/audio/audio_manifest.dart';
import 'package:kalpam/core/audio/kalpam_audio.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/core/voice/recitation.dart';
import 'package:kalpam/core/voice/voice_guide.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/audio/fakes.dart';

/// The manifest as this build really ships it: a track counts as bundled
/// only when its MP3 is on disk.
AudioManifest onDiskManifest() {
  final j = jsonDecode(File('assets/audio/manifest.json').readAsStringSync()) as Map<String, dynamic>;
  final tracks = {for (final t in (j['tracks'] as List).cast<Map<String, dynamic>>()) t['id'] as String: AudioTrack.fromJson(t)};
  return AudioManifest(tracks, {for (final t in tracks.values) if (File(t.file).existsSync()) t.file});
}

Future<AppState> _app(WidgetTester t, {String deity = 'ayyappa', String at = '2026-11-28T06:30:00+05:30'}) async {
  t.view.physicalSize = const Size(1170, 2532);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues({'onboarded': true, 'lang': 'en', 'deity': deity, 'godPinned': true, 'city': 'hyderabad'});
  final repo = await t.runAsync(() => PackRepository.load((p) => File(p).readAsString()));
  return AppState(repo: repo!, prefs: await SharedPreferences.getInstance(), clock: () => DateTime.parse(at));
}


/// Grantham is reached through the Bhajans tab's entry card (1.1.1).
Future<void> _openGrantham(WidgetTester t) async {
  expect(find.byKey(const ValueKey('bhajans-grantham-entry')), findsOneWidget, reason: 'the Grantham door sits at the top of Bhajans');
  await t.tap(find.byKey(const ValueKey('bhajans-grantham-entry')));
  await t.pumpAndSettle();
  expect(find.byType(GranthamScreen), findsOneWidget, reason: 'the library opened');
}

Future<void> _open(WidgetTester t, String key) async {
  final f = find.byKey(ValueKey(key));
  for (var i = 0; i < 60 && f.evaluate().isEmpty; i++) {
    await t.drag(find.byType(Scrollable).first, const Offset(0, -300));
    await t.pump(const Duration(milliseconds: 50));
  }
  // The library tile's own tap (the row may sit under the bottom bar).
  t.widget<InkWell>(f.first).onTap!();
  await t.pump();
}

void main() {
  final tracks = <FakeTrack>[];
  setUp(() {
    tracks.clear();
    debugRecordingPlayer = () {
      final f = FakeTrack(const Duration(seconds: 8));
      tracks.add(f);
      return f;
    };
    AudioManifest.instance = onDiskManifest();
    VoiceGuide.spokenLog = [];
  });
  tearDown(() {
    debugRecordingPlayer = null;
    AudioManifest.instance = AudioManifest(const {}, const {});
    VoiceGuide.spokenLog = null;
  });

  testWidgets('108 Saranams: full verified text — Guruswamy chant plays, no Sample flag, no stand-in card', (t) async {
    // WS4 (founder amendment, 2 Dec 2026): the pack is complete — all 108
    // calls verified, sung by Guruswamy's own render with measured cues.
    // This test previously asserted the 12-line sample state (Sample
    // flag, voice-coming chip, no chant play); that state is gone.
    final state = await _app(t);
    KalpamShell.tabIndex.value = 2; // Bhajans — Grantham lives inside it since 1.1.1
    await t.pumpWidget(KalpamApp(state: state));
    await t.pumpAndSettle();
    await _openGrantham(t);
    // The tile offers play because the full chant recording is real.
    expect(find.byKey(const ValueKey('stotra-play-ayyappa_saranam_108')), findsWidgets);
    await t.tap(find.byKey(const ValueKey('stotra-ayyappa_saranam_108')).last);
    await t.pumpAndSettle();
    expect(find.text('Swamiye saranam Ayyappa'), findsOneWidget, reason: 'the text is shown');
    expect(find.text('Sample'), findsNothing, reason: 'the full verified 108 — no Sample flag');
    expect(find.byKey(const ValueKey('voice-coming-chip')), findsNothing, reason: 'the recording is here — no placeholder chip');
    expect(find.byKey(const ValueKey('chant-play')), findsOneWidget, reason: 'the chant has its play control');
    // The Archana-16 stand-in card is gone: it existed only while the
    // pack had no recording of its own text (the player builds it only
    // when the stotra itself has no recording).
    expect(find.byKey(const ValueKey('short-recording')), findsNothing);
    // Opening a recorded chant starts it (founder decision, 29 Nov 2026).
    await t.pump(const Duration(milliseconds: 300));
    expect(tracks, isNotEmpty, reason: 'a real recording was loaded');
    expect(tracks.last.playingNow, isTrue, reason: 'the 108 Saranam chant plays');
    expect(KalpamAudio.instance.debugNowPlaying(), contains('108 Saranams'));
    expect(VoiceGuide.spokenLog, isEmpty, reason: 'nothing is sent to a device voice');
    await t.tap(find.byKey(const ValueKey('chant-play'))); // pause
    await t.pump();
    expect(tracks.last.playingNow, isFalse);
    await t.pageBack();
    await t.pumpAndSettle();
  });

  testWidgets('every placeholder-only stotra: no play icon on its tile, no play control in its player', (t) async {
    final state = await _app(t);
    final silent = [for (final s in state.repo.stotras.values) if (!Recitation.hasAnyRecording(s)) s.id];
    expect(silent, isNotEmpty);
    // ignore: avoid_print
    print('KALPAM_PROOF stotras with no recording (text + chip, no play): ${silent.length}: ${silent.join(', ')}');
    KalpamShell.tabIndex.value = 2; // Bhajans — Grantham lives inside it since 1.1.1
    await t.pumpWidget(KalpamApp(state: state));
    await t.pumpAndSettle();
    await _openGrantham(t);
    for (final id in silent) {
      expect(find.byKey(ValueKey('stotra-play-$id'), skipOffstage: false), findsNothing, reason: '$id: no play icon');
    }
    await _open(t, 'stotra-aditya_hridayam');
    await t.pumpAndSettle();
    expect(find.byType(AppBar), findsOneWidget, reason: 'the player opened');
    expect(find.byKey(const ValueKey('chant-play')), findsNothing);
    expect(find.byKey(const ValueKey('voice-coming-chip')), findsOneWidget);
    expect(KalpamAudio.instance.debugNowPlaying(), 'idle', reason: 'nothing attached, nothing "plays"');
    await t.pageBack();
    await t.pumpAndSettle();
  });

  testWidgets('moola mantram ×11 on screen: the chip sets 11 plays and the counter shows k / 11', (t) async {
    final state = await _app(t);
    KalpamShell.tabIndex.value = 2; // Bhajans — Grantham lives inside it since 1.1.1
    await t.pumpWidget(KalpamApp(state: state));
    await t.pumpAndSettle();
    await _openGrantham(t);
    await _open(t, 'stotra-moola_mantram_ayyappa');
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('chant-play')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('repeat-11')));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('repeat-count')), findsOneWidget);
    expect(find.text('1 / 11'), findsOneWidget);
    // Two passes of the (8 s fake) recording: the counter follows.
    tracks.last.skipAhead(const Duration(seconds: 8));
    await t.pump(const Duration(milliseconds: 200));
    await t.pump(const Duration(milliseconds: 200));
    expect(find.text('2 / 11'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
  });

  testWidgets('japa counter still counts by tap and persists', (t) async {
    final state = await _app(t);
    KalpamShell.tabIndex.value = 2; // Bhajans — Grantham lives inside it since 1.1.1
    await t.pumpWidget(KalpamApp(state: state));
    await t.pumpAndSettle();
    await _openGrantham(t);
    await t.tap(find.byKey(const ValueKey('stotra-ayyappa_saranam_108')).last);
    await t.pumpAndSettle();
    // The full 108 lines (was a 12-line sample): the japa card sits at
    // the end of the list — scroll until it is built, as a devotee would.
    for (var i = 0; i < 60 && find.byKey(const ValueKey('japa-tap')).evaluate().isEmpty; i++) {
      await t.drag(find.byType(ListView).last, const Offset(0, -800));
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(find.byKey(const ValueKey('japa-tap')), findsOneWidget, reason: 'the japa counter is at the end of the lines');
    await t.ensureVisible(find.byKey(const ValueKey('japa-tap')));
    await t.pumpAndSettle();
    for (var i = 0; i < 5; i++) {
      await t.tap(find.byKey(const ValueKey('japa-tap')));
    }
    await t.pump();
    expect(find.text('5'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(state.japaCount('ayyappa_saranam_108'), 5, reason: 'japa count persists');
  });

  testWidgets('D-B: the stotra god at the top of the chant player (plate, else avatar art)', (t) async {
    final state = await _app(t);
    KalpamShell.tabIndex.value = 2; // Bhajans — Grantham lives inside it since 1.1.1
    await t.pumpWidget(KalpamApp(state: state));
    await t.pumpAndSettle();
    await _openGrantham(t);
    await _open(t, 'stotra-hanuman_chalisa');
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('chant-plate-hanuman')), findsOneWidget);
    expect(find.byKey(const Key('deity-plate-hanuman')), findsOneWidget, reason: 'the painted plate already in the app');
    final top = t.getTopLeft(find.byKey(const ValueKey('chant-plate-hanuman')));
    final firstLine = t.getTopLeft(find.text('శ్రీగురు చరన సరోజ రజ నిజ మను ముకుర సుధారి'));
    expect(top.dy, lessThan(firstLine.dy), reason: 'plate above the text');
    // Settle first: the Grantham page under the player carries its own
    // back button until the push transition completes (1.1.1 — the
    // library is a pushed page now, not a tab).
    await t.pumpAndSettle();
    await t.pageBack();
    await t.pumpAndSettle();
  });
}
