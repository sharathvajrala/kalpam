import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/app/app.dart';
import 'package:kalpam/app/app_state.dart';
import 'package:kalpam/core/audio/audio_manifest.dart';
import 'package:kalpam/core/audio/kalpam_audio.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/core/voice/recitation.dart';
import 'package:kalpam/core/voice/voice_guide.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/audio/fakes.dart';
import 'day_song_test.dart' show allBundled;

void main() {
  setUp(() {
    debugRecordingPlayer = () => FakeTrack(const Duration(seconds: 30));
    AudioManifest.instance = allBundled();
  });
  tearDown(() {
    debugRecordingPlayer = null;
    AudioManifest.instance = AudioManifest(const {}, const {});
  });

  testWidgets('Bhajans reset: only real recordings are shipped and listed; one tap plays', (t) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    VoiceGuide.spokenLog = [];
    SharedPreferences.setMockInitialValues({'onboarded': true, 'lang': 'en', 'deity': 'ayyappa', 'godPinned': true, 'city': 'hyderabad'});
    final repo = await t.runAsync(() => PackRepository.load((p) => File(p).readAsString()));
    // Every bhajan in the app has a bundled recording.
    for (final b in repo!.bhajans.values) {
      expect(Recitation.recordingFor(b.audio), isNotNull, reason: '${b.id} has a recording');
    }
    for (final gone in ['ayyappa_padi_ghosham', 'govinda_namalu', 'sai_namo_namah', 'sri_rama_jaya_rama']) {
      expect(repo.bhajans.containsKey(gone), isFalse, reason: '$gone was removed');
    }
    final fixed = DateTime.parse('2026-11-28T06:30:00+05:30');
    final state = AppState(repo: repo, prefs: await SharedPreferences.getInstance(), clock: () => fixed);
    KalpamShell.tabIndex.value = 2; // Bhajans is the third tab since 1.1.1
    await t.pumpWidget(KalpamApp(state: state));
    await t.pumpAndSettle();

    // My god first: Harivarasanam (recording).
    expect(find.byKey(const ValueKey('bhajans-ayyappa')), findsOneWidget);
    expect(find.byKey(const ValueKey('song-harivarasanam')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('song-harivarasanam')));
    await t.pump(const Duration(milliseconds: 300));
    expect(KalpamAudio.instance.program!.playing, isTrue, reason: 'one tap: already playing');
    expect(VoiceGuide.spokenLog, isEmpty);
    await t.pump(const Duration(milliseconds: 400));
    // Puppy's text (content/lyrics/harivarasanam.md), letters exactly as supplied.
    expect(find.byKey(const Key('bhajan-lyrics')), findsOneWidget);
    expect(find.text('harivarāsanaṃ viśvamohanaṃ'), findsOneWidget);
    expect(find.byKey(const ValueKey('bhajan-current-verse')), findsOneWidget);
    expect(find.text('Harivarasanam vishwamohanam'), findsNothing, reason: 'old sample lyrics never come back');
    // Loop is the default (no count); ×11 shows the current play.
    expect(find.byKey(const ValueKey('bhajan-pass')), findsNothing);
    await t.tap(find.byKey(const ValueKey('bhajan-count-11')));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('1 / 11'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('bhajan-count-loop')));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('bhajan-pass')), findsNothing);
    KalpamApp.navigatorKey.currentState!.pop();
    await t.pumpAndSettle();

    final sai = find.byKey(const ValueKey('bhajan-sai_saranam'));
    await t.scrollUntilVisible(sai, 300);
    // Clear of the bottom navigation bar, whatever the sections above hold.
    await t.ensureVisible(sai);
    await t.pumpAndSettle();
    await t.tap(sai);
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(KalpamAudio.instance.program!.playing, isTrue, reason: 'one tap: already playing');
    // No supplied text: title and god only, no lyrics placeholder.
    expect(find.byKey(const Key('bhajan-lyrics')), findsNothing);
    expect(find.byKey(const ValueKey('bhajan-title')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('bhajan-play')));
    await t.pump(const Duration(milliseconds: 100));
    expect(KalpamAudio.instance.program!.playing, isFalse, reason: 'the button pauses');
    KalpamApp.navigatorKey.currentState!.pop();
    await t.pumpAndSettle();
    VoiceGuide.spokenLog = null;
  });
}
