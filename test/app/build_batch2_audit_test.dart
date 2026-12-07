// Build 1.0.3 audit (founder rulings, 6 Dec 2026), cold-start reachability
// standard: (1) the Sharanalu tab on the Ayyappa page opens the 108
// Sharanalu with the SONG as the only recording; (2) an everyday pooja
// for a non-Ayyappa god starts in Darshan with Hands-on choosable;
// (3) a vratam session still locks to Darshan; (4) Padi Pooja still
// offers Hands-on step-tapping. Small-screen captures (375×667 @2x) are
// written to captures/1.0.3/ and read by the builder before reporting.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/app/app.dart';
import 'package:kalpam/app/app_state.dart';
import 'package:kalpam/core/audio/audio_manifest.dart';
import 'package:kalpam/core/audio/kalpam_audio.dart';
import 'package:kalpam/core/content/localized.dart';
import 'package:kalpam/core/content/models.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/features/grantham/chant_player_screen.dart';
import 'package:kalpam/features/padi/padi_pooja_screen.dart';
import 'package:kalpam/features/sannidhanam/pooja_screen.dart';
import 'package:kalpam/pooja_engine/pooja_session.dart';
import 'package:kalpam/pooja_engine/sanctum_bridge.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/audio/fakes.dart';

/// The real manifest, with exactly the files that are in assets/ bundled
/// (the everyday_audio_test pattern — AudioManifest.instance starts empty
/// in tests, and the chant player offers only bundled recordings).
AudioManifest asShipped() {
  final j = jsonDecode(File('assets/audio/manifest.json').readAsStringSync()) as Map<String, dynamic>;
  final tracks = {for (final t in (j['tracks'] as List).cast<Map<String, dynamic>>()) t['id'] as String: AudioTrack.fromJson(t)};
  final files = {
    for (final f in Directory('assets').listSync(recursive: true).whereType<File>()) f.path.replaceAll(r'\\', '/'),
  };
  return AudioManifest(tracks, files);
}

Future<AppState> _boot(WidgetTester t, {String deity = 'ayyappa', Size size = const Size(750, 1334), double dpr = 2}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = dpr;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues({
    'onboarded': true, 'lang': 'en', 'deity': deity, 'godPinned': true, 'city': 'hyderabad',
    'profiles': '[{"id":"p1","name":"Sharath","gotra":"Bharadwaja"}]', 'activeProfile': 'p1',
    'notifPrefs': '{"permissionAsked":true}',
  });
  final repo = await t.runAsync(() => PackRepository.load((p) => File(p).readAsString()));
  return AppState(repo: repo!, prefs: await SharedPreferences.getInstance(), clock: () => DateTime.parse('2026-12-07T04:00:00+05:30'));
}

Future<void> _pumpN(WidgetTester t, [int n = 8]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 120));
  }
}

Future<void> _shot(WidgetTester t, GlobalKey key, String name) async {
  await t.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2.0);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('captures/1.0.3')..createSync(recursive: true);
    File('${dir.path}/$name').writeAsBytesSync(bytes!.buffer.asUint8List());
    expect(File('${dir.path}/$name').lengthSync(), greaterThan(10000), reason: '$name is a real frame, not a blank');
  });
}

void main() {
  setUp(() {
    AudioManifest.instance = asShipped();
  });
  tearDown(() {
    debugRecordingPlayer = null;
    AudioManifest.instance = AudioManifest(const {}, const {});
  });

  testWidgets('Sharanalu tab: findable on the Ayyappa page, opens the song-only player', (t) async {
    // The song's true duration, so the player's timeline is the song's own.
    debugRecordingPlayer = () => FakeTrack(const Duration(milliseconds: 359760));
    final capKey = GlobalKey();
    final state = await _boot(t);
    KalpamShell.tabIndex.value = 1; // Sannidhanam — the devotee's god is Ayyappa
    await t.pumpWidget(RepaintBoundary(key: capKey, child: KalpamApp(state: state)));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('pooja-choice-sharanalu')), 160);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('pooja-choice-sharanalu')), findsOneWidget, reason: 'the Sharanalu card sits on the Ayyappa page');
    expect(find.text('Sharanalu'), findsOneWidget);
    await _shot(t, capKey, 'ayyappa-sharanalu-card.png');
    await t.tap(find.byKey(const Key('pooja-choice-sharanalu')));
    await t.pumpAndSettle();
    expect(find.byType(ChantPlayerScreen), findsOneWidget);
    // The song is the ONLY recording: play controls exist, no rendition switcher.
    expect(find.byKey(const ValueKey('chant-play')), findsOneWidget);
    expect(find.byKey(const ValueKey('rendition-0')), findsNothing, reason: 'one recording only — no rendition chips');
    expect(find.text('Swamiye saranam Ayyappa'), findsOneWidget, reason: 'line 1 of the 108 is on screen');
    // Highlighting is live on the song's timeline.
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const ValueKey('current-line')), findsOneWidget, reason: 'the current line is highlighted while the song plays');
    await _shot(t, capKey, 'sharanalu-player.png');
  });

  testWidgets('Darshan by default: a Hanuman everyday pooja starts in Darshan, Hands-on choosable', (t) async {
    debugRecordingPlayer = () => FakeTrack(const Duration(seconds: 3));
    final capKey = GlobalKey();
    final state = await _boot(t, deity: 'hanuman');
    KalpamShell.tabIndex.value = 1; // Sannidhanam — Hanuman's page
    await t.pumpWidget(RepaintBoundary(key: capKey, child: KalpamApp(state: state)));
    await t.pumpAndSettle();
    // Watch is the pre-selected mode; Hands-on is offered beside it.
    expect(find.descendant(of: find.byKey(const Key('mode-watch')), matching: find.byIcon(Icons.check_circle)), findsOneWidget,
        reason: 'Darshan (Watch) is selected by default');
    expect(find.descendant(of: find.byKey(const Key('mode-handsOn')), matching: find.byIcon(Icons.check_circle)), findsNothing,
        reason: 'Hands-on is NOT the default');
    await _shot(t, capKey, 'hanuman-darshan-default.png');
    await t.scrollUntilVisible(find.byKey(const Key('begin-pooja')), 160);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('begin-pooja')));
    // The running pooja never settles (guided queue + animations) —
    // bounded pumps, the pooja_modes_ui_test pattern.
    await _pumpN(t);
    expect(find.byType(PoojaScreen), findsOneWidget);
    expect(find.byKey(const Key('do-for-me')), findsNothing, reason: 'the pooja runs guided (Darshan), nothing waits for the devotee\'s hands');
    // Hands-on remains one tap away inside the pooja.
    await t.tap(find.byKey(const Key('switch-mode')));
    await _pumpN(t);
    expect(find.byKey(const Key('do-for-me')), findsOneWidget, reason: 'Hands-on is choosable during the pooja');
    // Leave the pooja properly so no session timer outlives the test.
    await t.tap(find.byKey(const Key('pooja-close')));
    await _pumpN(t);
    expect(find.byType(PoojaScreen), findsNothing);
  });

  test('vratam lock: a Satyanarayana vratam session is Darshan-only however it is requested', () async {
    final repo = await PackRepository.load((p) => File(p).readAsString());
    final vratam = repo.vratams['satyanarayana']!;
    final session = PoojaSession(
      deity: vratam.sanctumHost!,
      vidhanam: PoojaVidhanam(
        id: '${vratam.id}:udyapanam',
        name: const LocalizedText({'en': 'Udyapanam', 'te': 'ఉద్యాపన'}),
        lengthMin: 5,
        steps: vratam.udyapanam,
        kind: PoojaFlowKind.vratam,
      ),
      mode: PoojaMode.handsOn, // even when Hands-on is (wrongly) requested
      bridge: SanctumBridge(),
      lang: 'en',
    );
    expect(session.mode, PoojaMode.watch, reason: 'vratams coerce to Darshan');
    expect(session.modeLocked, isTrue, reason: 'and the mode can never change');
    session.switchMode(PoojaMode.handsOn);
    expect(session.mode, PoojaMode.watch, reason: 'switchMode is a no-op for a vratam');
    session.dispose();
  });

  testWidgets('Padi Pooja unchanged: both modes offered, Hands-on flow', (t) async {
    // At the padi_screen_test phone size (390×844): at 375 CSS px the
    // shipped Padi screen's mode-chip row overflows by 9 px — a
    // pre-existing 1.2.0 layout fact, reported with this build; the Padi
    // code is untouched by this batch. The manifest is emptied for this
    // test (the padi_screen_test setup): with real clips resolved, the
    // shipped _playClip dispose race fires in debug tests when the
    // screen closes mid-clip — also pre-existing, also reported; the
    // flow's clip binding is proven in padi_flow_test.
    AudioManifest.instance = AudioManifest(const {}, const {});
    debugRecordingPlayer = () => FakeTrack(const Duration(milliseconds: 30));
    final state = await _boot(t, size: const Size(1170, 2532), dpr: 3);
    KalpamShell.tabIndex.value = 1;
    await t.pumpWidget(KalpamApp(state: state));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('pooja-choice-padi')), 160);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('pooja-choice-padi')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byType(PadiPoojaScreen), findsOneWidget);
    expect(find.text('Hands-on Pooja'), findsOneWidget);
    expect(find.text('Watch Mode'), findsOneWidget);
    final flow = PadiPoojaScreen.debugFlow.value;
    expect(flow, isNotNull);
    expect(flow!.handsOn, isTrue, reason: 'Padi keeps Hands-on step-tapping (founder: "padi pooja is good")');
    await t.tap(find.byKey(const Key('padi-close')));
    await t.pumpAndSettle();
    expect(find.byType(PadiPoojaScreen), findsNothing);
  });
}
