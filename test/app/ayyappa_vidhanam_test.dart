// Build 1.2.5 (founder decision, 13 Dec 2026): the Ayyappa Mandala
// Deeksha's daily Vidhanam is NOT a separate flow and NOT the Shodasha
// pooja — it is the everyday 5-minute Ayyappa Archana, the deity's own
// Archana choice, kept as the deeksha's daily routine. The pack's 3
// closing steps (Udyapana Sankalpam / Final Nirajanam / Remove the
// mala) are its Udyapanam: they live in the Udyapanam tab, carry
// Guruswamy voice, and completing THEM completes the deeksha.
// Finishing the daily Archana only marks the day's pooja in the
// tracker. Satyanarayana is untouched: no daily vidhanam resolves for
// it, and its 77-step vidhanam still lives under its udyapanam key.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/app/app.dart';
import 'package:kalpam/app/app_state.dart';
import 'package:kalpam/core/audio/audio_manifest.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/features/sannidhanam/pooja_screen.dart';
import 'package:kalpam/features/sannidhanam/pooja_setup_screen.dart';
import 'package:kalpam/features/vratam/vratam_screen.dart';
import 'package:kalpam/pooja_engine/pooja_session.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The real manifest, with exactly the files that are in assets/ bundled
/// (same asShipped() pattern as test/pooja_engine/everyday_flow_test.dart).
AudioManifest asShipped() {
  final j = jsonDecode(File('assets/audio/manifest.json').readAsStringSync()) as Map<String, dynamic>;
  final tracks = {for (final t in (j['tracks'] as List).cast<Map<String, dynamic>>()) t['id'] as String: AudioTrack.fromJson(t)};
  final files = {for (final f in Directory('assets').listSync(recursive: true).whereType<File>()) f.path.replaceAll(r'\\', '/')};
  return AudioManifest(tracks, files);
}

void main() {
  test('resolution: Mandala daily vidhanam IS the sanctum Archana; Satyanarayana resolves none', () async {
    final repo = await PackRepository.load((p) => File(p).readAsString());
    AudioManifest.instance = asShipped();
    addTearDown(() => AudioManifest.instance = AudioManifest(const {}, const {}));

    final mandala = repo.vratams['ayyappa_mandala']!;
    expect(mandala.vidhanamPoojaId, PoojaChoices.archanaId, reason: 'the pack declares the Archana choice, not the Shodasha');
    final daily = dailyVidhanamFor(repo, mandala);
    expect(daily, isNotNull);
    expect(daily!.isVratam, isTrue, reason: 'launched as a vratam flow: Darshan-only');
    expect(daily.id, 'ayyappa_mandala:vidhanam');

    // The very steps the Ayyappa sanctum offers as its Archana choice.
    final archana = PoojaChoices.of(repo, repo.deities['ayyappa']!).firstWhere((c) => c.id == PoojaChoices.archanaId).vidhanam;
    expect(daily.steps.map((s) => s.upachara).toList(), archana.steps.map((s) => s.upachara).toList());
    expect(daily.steps.length, 12, reason: 'the everyday Archana order (moola mantram … closing)');
    expect(daily.steps.every((s) => !s.voice.isPlaceholder || !s.voiceBeforeName.isPlaceholder), isTrue, reason: 'every Archana step is Guruswamy-voiced');

    // The 3 closing steps are voiced too — no silent step in Darshan.
    expect(mandala.udyapanam.length, 3);
    for (final s in mandala.udyapanam) {
      expect(!s.voice.isPlaceholder || !s.voiceBeforeName.isPlaceholder, isTrue, reason: '${s.upachara} carries a recording');
    }
    final mala = mandala.udyapanam.firstWhere((s) => s.upachara == 'namaskaram');
    expect(mala.voice.uri, 'manifest://audio.gs.ayyappa.mandala.instr_mala_removal');

    // Satyanarayana: nothing resolves; its vidhanam stays its 77 steps.
    final satya = repo.vratams['satyanarayana']!;
    expect(dailyVidhanamFor(repo, satya), isNull);
    expect(satya.udyapanam.length, 77);
  });

  Future<AppState> boot(WidgetTester t) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    PoojaScreen.debugUseSensors = false;
    PoojaScreen.debugTimeScale = 0.002;
    SharedPreferences.setMockInitialValues({
      'onboarded': true, 'lang': 'en', 'deity': 'ayyappa', 'godPinned': true, 'city': 'hyderabad',
      'profiles': '[{"id":"p1","name":"Sharath","gotra":"Bharadwaja"}]', 'activeProfile': 'p1',
      'notifPrefs': '{"permissionAsked":true}',
    });
    final repo = await t.runAsync(() => PackRepository.load((p) => File(p).readAsString()));
    final state = AppState(repo: repo!, prefs: await SharedPreferences.getInstance(), clock: () => DateTime.parse('2026-11-27T04:00:00+05:30'));
    KalpamShell.tabIndex.value = 0;
    await t.pumpWidget(KalpamApp(state: state));
    await t.pumpAndSettle();
    await t.drag(find.byType(Scrollable).first, const Offset(0, -150));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('hero-join')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('join-begin')));
    await t.tap(find.byKey(const Key('join-begin')));
    await t.pumpAndSettle();
    expect(find.byType(VratamScreen), findsOneWidget);
    return state;
  }

  Future<void> runFlowToDone(WidgetTester t) async {
    for (var i = 0; i < 600 && find.byKey(const Key('pooja-done')).evaluate().isEmpty; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(find.byKey(const Key('pooja-done')), findsOneWidget, reason: 'the flow runs to completion in Darshan');
    await t.tap(find.byKey(const Key('pooja-done')));
    await t.pump(const Duration(milliseconds: 500));
  }

  testWidgets('Vidhanam tab: lists and launches the Archana; finishing it marks the day, never the deeksha', (t) async {
    final state = await boot(t);
    await t.ensureVisible(find.byKey(const ValueKey('vratam-tab-vidhanam')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('vratam-tab-vidhanam')));
    await t.pumpAndSettle();

    // The Archana's own steps are listed — not the closing steps.
    expect(find.text('Moola Mantram'), findsOneWidget);
    expect(find.text('Nirajanam'), findsOneWidget);
    expect(find.text('Remove the mala'), findsNothing, reason: 'the mala step is the Udyapanam, not the daily Vidhanam');

    // The Begin button sits below the 12-step outline; drag the list
    // until the lazy ListView builds it (the Satyanarayana pattern).
    final list = find.descendant(of: find.byType(VratamScreen), matching: find.byType(Scrollable)).first;
    for (var i = 0; i < 15 && find.byKey(const ValueKey('vidhanam-begin')).evaluate().isEmpty; i++) {
      await t.drag(list, const Offset(0, -400));
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(find.byKey(const ValueKey('vidhanam-begin')), findsOneWidget);
    await t.ensureVisible(find.byKey(const ValueKey('vidhanam-begin')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('vidhanam-begin')));
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    final s = PoojaScreen.debugSession.value!;
    expect(s.vidhanam.id, 'ayyappa_mandala:vidhanam');
    expect(s.vidhanam.steps.length, 12, reason: 'the 12-step everyday Archana');
    expect(s.vidhanam.steps.first.upachara, 'moolamantram');
    expect(s.vidhanam.steps.last.upachara, 'closing');
    expect(s.mode, PoojaMode.watch);
    expect(s.modeLocked, isTrue);

    await runFlowToDone(t);
    await t.pumpAndSettle();
    final r = state.deekshas['ayyappa_mandala']!;
    expect(r.completedAt, isNull, reason: 'the daily Archana never completes the deeksha');
    expect(r.checksOn(state.today), contains('m:pooja'), reason: "the day's pooja is marked in the tracker");
  });

  testWidgets('Udyapanam tab: the 3 closing steps, its own Begin, and completion completes the deeksha', (t) async {
    final state = await boot(t);
    await t.ensureVisible(find.byKey(const ValueKey('vratam-tab-udyapanam')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('vratam-tab-udyapanam')));
    await t.pumpAndSettle();

    expect(find.text('Udyapana Sankalpam'), findsOneWidget);
    expect(find.text('Final Nirajanam'), findsOneWidget);
    expect(find.text('Remove the mala'), findsOneWidget);
    expect(find.byKey(const ValueKey('udyapanam-begin')), findsOneWidget, reason: 'the Udyapanam has its own Begin now');
    expect(find.byKey(const ValueKey('udyapanam-go-vidhanam')), findsNothing, reason: 'no more pointing at the Vidhanam tab');

    await t.ensureVisible(find.byKey(const ValueKey('udyapanam-begin')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('udyapanam-begin')));
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    final s = PoojaScreen.debugSession.value!;
    expect(s.vidhanam.id, 'ayyappa_mandala:udyapanam');
    expect(s.vidhanam.steps.length, 3);
    expect(s.vidhanam.steps.map((e) => e.upachara), ['sankalpam', 'aarti', 'namaskaram']);
    expect(s.mode, PoojaMode.watch);
    expect(s.modeLocked, isTrue);

    await runFlowToDone(t);
    await t.pumpAndSettle();
    expect(state.deekshas['ayyappa_mandala']!.completedAt, isNotNull, reason: 'the Udyapanam is what completes the deeksha');
  });
}
