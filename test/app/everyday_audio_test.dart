// Everyday flow audio (audit 29 Nov 2026, §8): the chant steps play the
// recordings that exist, every Archana opens with the god's moola mantram,
// and nothing is read by a device voice. The proof test logs what each
// weekday god's morning and evening ritual plays (KALPAM_QUEUE) from the
// real packs and the MP3s actually in assets/.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/app/app.dart';
import 'package:kalpam/app/app_state.dart';
import 'package:kalpam/core/audio/audio_manifest.dart';
import 'package:kalpam/core/audio/audio_program.dart';
import 'package:kalpam/core/audio/kalpam_audio.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/core/rituals/daily_rituals.dart';
import 'package:kalpam/core/voice/voice_guide.dart';
import 'package:kalpam/features/rituals/ritual_screen.dart';
import 'package:kalpam/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/audio/fakes.dart';

/// The real manifest, with exactly the files that are in assets/ bundled.
AudioManifest asShipped() {
  final j = jsonDecode(File('assets/audio/manifest.json').readAsStringSync()) as Map<String, dynamic>;
  final tracks = {for (final t in (j['tracks'] as List).cast<Map<String, dynamic>>()) t['id'] as String: AudioTrack.fromJson(t)};
  final files = {
    for (final f in Directory('assets').listSync(recursive: true).whereType<File>()) f.path.replaceAll(r'\', '/'),
  };
  return AudioManifest(tracks, files);
}

void main() {
  final tracks = <FakeTrack>[];
  setUp(() {
    tracks.clear();
    debugRecordingPlayer = () {
      final f = FakeTrack(const Duration(seconds: 3));
      tracks.add(f);
      return f;
    };
    AudioManifest.instance = asShipped();
  });
  tearDown(() {
    debugRecordingPlayer = null;
    AudioManifest.instance = AudioManifest(const {}, const {});
  });

  Future<AppState> boot(WidgetTester t, String date, {String? god}) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    VoiceGuide.spokenLog = [];
    SharedPreferences.setMockInitialValues({
      'onboarded': true,
      'lang': 'en',
      'city': 'hyderabad',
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

  Future<void> open(WidgetTester t, String slot) async {
    await t.scrollUntilVisible(find.byKey(const ValueKey('rituals-card')), 300);
    await t.ensureVisible(find.byKey(ValueKey('ritual-$slot')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(ValueKey('ritual-$slot')));
    await t.pumpAndSettle();
  }

  Future<void> pumps(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> markDone(WidgetTester t) async {
    await t.ensureVisible(find.byKey(const Key('ritual-next')));
    await t.pump();
    await t.tap(find.byKey(const Key('ritual-next')));
    await pumps(t);
  }

  testWidgets('Monday morning: Om Namah Shivaya plays at the Archana opening, then the names', (t) async {
    final state = await boot(t, '2026-11-30T06:30:00+05:30'); // Monday, Shiva
    expect(state.deity.id, 'shiva');
    await open(t, 'morning');
    await markDone(t); // Sankalpam (read on screen)
    await markDone(t); // Deepam
    final p = KalpamAudio.instance.program;
    expect(p, isA<PlaylistProgram>(), reason: 'the mantram recording plays by itself when its step opens');
    expect((p as PlaylistProgram).current.usesRecording, isTrue);
    expect(p.title, contains('Om Namah Shivaya'));
    expect(find.byKey(const Key('ritual-mantram')), findsOneWidget);
    expect(find.byKey(const Key('ritual-name')), findsNothing, reason: 'the Archana has not started yet');
    // The recording ends: the Archana opens by itself.
    tracks.last.skipAhead(const Duration(seconds: 5));
    await pumps(t);
    expect(find.byKey(const Key('ritual-name')), findsOneWidget);
    expect(VoiceGuide.spokenLog, isEmpty, reason: 'no device voice');
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    VoiceGuide.spokenLog = null;
  });

  testWidgets('Monday morning: the Archana with no recording yet goes by on screen and the ritual moves on with no tap', (t) async {
    RitualScreen.silentNameDwell = const Duration(milliseconds: 100);
    final state = await boot(t, '2026-11-30T06:30:00+05:30');
    expect(state.deity.id, 'shiva');
    await open(t, 'morning');
    await markDone(t); // Sankalpam
    await markDone(t); // Deepam
    tracks.last.skipAhead(const Duration(seconds: 5)); // the mantram ends
    await pumps(t);
    expect(find.byKey(const Key('ritual-name')), findsOneWidget);
    // No tap: the 16 names go by, then the day song starts by itself.
    for (var i = 0; i < 40 && find.byKey(const Key('ritual-name')).evaluate().isNotEmpty; i++) {
      await t.pump(const Duration(milliseconds: 110));
    }
    expect(find.byKey(const Key('ritual-name')), findsNothing, reason: 'the ritual moved on from the Archana by itself');
    expect(KalpamAudio.instance.program?.title, contains('Lingashtakam'));
    expect(VoiceGuide.spokenLog, isEmpty, reason: 'no device voice');
    await KalpamAudio.instance.pause();
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    VoiceGuide.spokenLog = null;
    RitualScreen.silentNameDwell = const Duration(seconds: 3);
  });

  testWidgets('Monday evening: the chant step plays the Lingashtakam recording (no Listen button, no device voice)', (t) async {
    await boot(t, '2026-11-30T18:30:00+05:30');
    await open(t, 'evening');
    await markDone(t); // Deepam
    await markDone(t); // Aarti (silent: no Shiva aarti recording yet)
    final p = KalpamAudio.instance.program;
    expect(p, isA<PlaylistProgram>());
    expect(p!.title, 'Lingashtakam');
    expect((p as PlaylistProgram).current.usesRecording, isTrue);
    expect(find.text('Listen'), findsNothing);
    expect(VoiceGuide.spokenLog, isEmpty);
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    VoiceGuide.spokenLog = null;
  });

  testWidgets('Wednesday: Ganesha; his mantram plays Guruswamy\'s render, no other god\'s recording plays', (t) async {
    final state = await boot(t, '2026-12-02T06:30:00+05:30');
    expect(state.deity.id, 'ganapathy');
    await open(t, 'morning');
    await markDone(t); // Sankalpam
    await markDone(t); // Deepam
    expect(find.byKey(const Key('ritual-mantram')), findsOneWidget);
    expect(find.text('Om Gam Ganapataye Namah'), findsOneWidget);
    // Puppy's render (29 Nov 2026): the mantram step plays it when it opens.
    final p = KalpamAudio.instance.program;
    expect(p?.playing ?? false, isTrue, reason: 'Guruswamy render plays');
    expect(p!.id, 'mantram:ganapathy');
    expect(VoiceGuide.spokenLog, isEmpty, reason: 'never the device voice');
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    VoiceGuide.spokenLog = null;
  });

  testWidgets('Proof: KALPAM_QUEUE for every weekday god, morning and evening, from the shipped files', (t) async {
    final l = lookupAppLocalizations(const Locale('en'));
    final out = <String>[];
    const week = {
      '2026-11-30': 'shiva', '2026-12-01': 'hanuman', '2026-12-02': 'ganapathy', '2026-12-03': 'sai_baba',
      '2026-12-04': 'lakshmi', '2026-12-05': 'venkateswara', '2026-12-06': 'surya',
    };
    final days = [for (final e in week.entries) (e.key, null, e.value), ('2026-12-02', 'ayyappa', 'ayyappa')];
    for (final (date, pin, want) in days) {
      final state = await boot(t, '${date}T06:30:00+05:30', god: pin);
      expect(state.deity.id, want, reason: date);
      for (final slot in RitualSlot.values) {
        final plan = state.ritualPlan(slot);
        final parts = RitualScreen.audioPlan(plan, l);
        final line = 'KALPAM_QUEUE ritual-steps:${plan.deity.id}:${slot.name} $date ${parts.length} parts: '
            '${[for (final (i, x) in parts.indexed) '${i + 1}.$x'].join(' ')}';
        out.add(line);
        debugPrint(line);
        // Every asset named is really in the build; nothing appears twice.
        final assets = [for (final x in parts) for (final w in x.split(' ')) w.split('=').last]
            .where((a) => a.startsWith('assets/'))
            .toList();
        for (final a in assets) {
          expect(File(a).existsSync(), isTrue, reason: '$want ${slot.name} $a');
        }
        // Each file once, except the founder's two openings (29 Nov 2026):
        // Ayyappa's saranam x3 and Ganesha's mantram (Wednesday's song), twice.
        for (final a in assets.toSet()) {
          final n = assets.where((x) => x == a).length;
          expect(n, QueueGuard.founderRepeats.contains(a.split('/').last) ? lessThanOrEqualTo(2) : 1, reason: '$want ${slot.name}: $a');
        }
        if (slot == RitualSlot.morning) {
          final i = parts.indexWhere((x) => x.startsWith('mantram'));
          expect(i, greaterThanOrEqualTo(0), reason: '$want: mantram');
          expect(parts[i + 1], startsWith('archana'), reason: '$want: mantram then Archana');
        }
      }
    }
    final path = Platform.environment['KALPAM_PROOF_OUT'];
    if (path != null) File(path).writeAsStringSync('${out.join('\n')}\n');
    VoiceGuide.spokenLog = null;
  });
}
