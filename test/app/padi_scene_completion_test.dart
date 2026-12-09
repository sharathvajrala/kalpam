// Padi scene-completion batch (8 Dec 2026) — widget/file-level proofs:
//  * no placeholder wording anywhere in the Padi scene or UI, and the
//    two guardian plates in the Unity project are the painted plates
//    (Item A);
//  * a step completion in the scene carries its flower offering —
//    the stand-in's petal state advances with the lamp (Item B);
//  * the closing aarathi cue presents the aarathi plate in the scene
//    (Item C);
//  * the panel lamp drives the SAME scene state: tapping it on the
//    screen completes the step in the renderer (lit event back, petal
//    state set) — the guaranteed Hands-on path of Item 0.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/app/app.dart';
import 'package:kalpam/app/app_state.dart';
import 'package:kalpam/core/audio/kalpam_audio.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/features/padi/padi_flow.dart';
import 'package:kalpam/features/padi/padi_pooja_screen.dart';
import 'package:kalpam/features/sannidhanam/placeholder_sanctum.dart';
import 'package:kalpam/features/sannidhanam/sanctum_view.dart';
import 'package:kalpam/pooja_engine/sanctum_bridge.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/audio/fakes.dart';

Future<void> pumpN(WidgetTester t, [int n = 8]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 120));
  }
}

Future<void> waitFlow(WidgetTester t, bool Function(PadiFlowController f) ok, String what) async {
  final f = PadiPoojaScreen.debugFlow.value;
  expect(f, isNotNull, reason: 'the Padi flow is running');
  final w = Stopwatch()..start();
  while (!ok(f!)) {
    if (w.elapsed > const Duration(seconds: 25)) break;
    // The sanctum phases precede the steps (founder's order,
    // 9 Dec 2026): release their Hands-on offering waits on the way.
    if (f.awaitingAction) f.performAction();
    await t.pump(const Duration(milliseconds: 50));
  }
  expect(ok(f), isTrue, reason: what);
}

void main() {
  setUp(() {
    debugRecordingPlayer = () => FakeTrack(const Duration(milliseconds: 30));
  });
  tearDown(() => debugRecordingPlayer = null);

  test('Item A: no placeholder wording in the Padi scene/UI; the guardian plates are the painted plates', () {
    // Every source that can put words in front of the devotee in the
    // Padi scene or its panel: the flow, the screen, the stand-in, and
    // the Unity Padi sources. (The codebase's remaining "PLACEHOLDER"
    // comments concern the device-TTS voice in lib/core/voice/ — an
    // internal code comment, never scene or UI text.)
    final sources = [
      'lib/features/padi/padi_flow.dart',
      'lib/features/padi/padi_pooja_screen.dart',
      'lib/features/sannidhanam/placeholder_sanctum.dart',
      'unity/kalpam-unity/Assets/Kalpam/Runtime/PadiScene.cs',
      'unity/kalpam-unity/Assets/Kalpam/Runtime/PadiDemo.cs',
    ];
    for (final path in sources) {
      final text = File(path).readAsStringSync();
      expect(text.contains('PLACEHOLDER'), isFalse, reason: path);
      expect(text.toLowerCase().contains('plate to come'), isFalse, reason: path);
    }
    // The plates themselves: painted 1024x2048 cards now, not the
    // ~31 KB text boards (the Karuppu board's sha256 began
    // f7f849f3f0dd4662; a painted plate is two orders larger).
    for (final name in ['guardian_karuppu', 'guardian_valiya_kadutha']) {
      final f = File('unity/kalpam-unity/Assets/Kalpam/Resources/Plates/padi/$name.png');
      expect(f.existsSync(), isTrue, reason: name);
      final bytes = f.readAsBytesSync();
      expect(bytes.length, greaterThan(1000000), reason: '$name is a painted plate, not a text board');
      // PNG IHDR: width and height, big-endian at bytes 16..24.
      final w = (bytes[16] << 24) | (bytes[17] << 16) | (bytes[18] << 8) | bytes[19];
      final h = (bytes[20] << 24) | (bytes[21] << 16) | (bytes[22] << 8) | bytes[23];
      expect((w, h), (1024, 2048), reason: '$name is the 1:2 plate at the 2048 cap');
      expect(File('unity/kalpam-unity/Assets/Kalpam/Resources/Plates/padi/$name.png.meta').existsSync(), isTrue,
          reason: '$name keeps its .meta (the contract\'s in-place replacement rule)');
    }
    // Both positions are wired in the scene source, right and left.
    final scene = File('unity/kalpam-unity/Assets/Kalpam/Runtime/PadiScene.cs').readAsStringSync();
    expect(scene, contains('GuardianRight = "guardian_karuppu"'));
    expect(scene, contains('GuardianLeft = "guardian_valiya_kadutha"'));
    expect(scene, contains('Guardian(GuardianRight, _guardianR)'));
    expect(scene, contains('Guardian(GuardianLeft, _guardianL)'));
  });

  testWidgets('Items B+C: the stand-in scene — completion offers flowers; the aarathi cue presents the plate', (t) async {
    final repo = await t.runAsync(() => PackRepository.load((p) => File(p).readAsString()));
    final bridge = SanctumBridge();
    await t.pumpWidget(MaterialApp(
      home: SizedBox(width: 400, height: 800, child: SanctumView(bridge: bridge, deity: repo!.deities['ayyappa']!)),
    ));
    await t.pump();
    bridge.send(SanctumCommand.loadSanctum('padi_pooja', alankaram: 'daily'));
    await t.pump();
    expect(find.byKey(const Key('padi-standin')), findsOneWidget);
    expect(PlaceholderSanctum.debugPadiFlowers.value, isEmpty);
    expect(PlaceholderSanctum.debugPadiAarti.value, isFalse);

    // A step completes: its lamp lights AND its flowers are offered.
    bridge.send(const SanctumCommand('padiCompleteStep', {'step': 1}));
    await t.pump();
    expect(PlaceholderSanctum.debugPadiFlowers.value, {1}, reason: 'step 1 received its flower offering');

    // A resume restores the offerings with the lamps.
    bridge.send(const SanctumCommand('padiRestore', {'lit': 3}));
    await t.pump();
    expect(PlaceholderSanctum.debugPadiFlowers.value, {1, 2, 3});

    // The closing aarathi: the flow's cue presents the plate.
    bridge.send(const SanctumCommand('cue', {'upachara': 'aarathi', 'cue': 'aartiCircle', 'arg': null}));
    await t.pump();
    expect(PlaceholderSanctum.debugPadiAarti.value, isTrue, reason: 'the aarathi plate is presented during the closing');
  });

  testWidgets('Item 0: the panel lamp drives the scene state — the guaranteed Hands-on path', (t) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({
      'onboarded': true, 'lang': 'en', 'deity': 'ayyappa', 'godPinned': true, 'city': 'hyderabad',
      'profiles': '[{"id":"p1","name":"Sharath","gotra":"Bharadwaja"}]', 'activeProfile': 'p1',
      'notifPrefs': '{"permissionAsked":true}',
    });
    final repo = await t.runAsync(() => PackRepository.load((p) => File(p).readAsString()));
    final state = AppState(repo: repo!, prefs: await SharedPreferences.getInstance(), clock: () => DateTime.parse('2026-12-07T04:00:00+05:30'));
    KalpamShell.tabIndex.value = 1; // Sannidhanam
    await t.pumpWidget(KalpamApp(state: state));
    await pumpN(t);
    await t.scrollUntilVisible(find.byKey(const Key('pooja-choice-padi')), 160);
    await pumpN(t);
    await t.tap(find.byKey(const Key('pooja-choice-padi')));
    await pumpN(t);
    expect(find.byKey(const Key('padi-standin')), findsOneWidget);

    // Tap the panel lamp for step 1 the moment the steps phase begins
    // — during the step's clips, before the tap wait (the founder's
    // phone case). Whether it lands early (buffered) or in the wait,
    // the step must complete and the SCENE must show it: the stand-in
    // reports the lamp lit and holds the step's flower offering.
    await waitFlow(t, (f) => f.phase == PadiPhase.steps && f.currentStep == 1, 'the steps phase begins');
    await t.tap(find.descendant(of: find.byKey(const Key('padi-step-dots')), matching: find.text('1')));
    await waitFlow(t, (f) => f.litCount == 1, 'step 1 lit via the panel lamp');
    await t.pump();
    expect(PlaceholderSanctum.debugPadiFlowers.value, contains(1),
        reason: 'the panel tap drove the scene: padiCompleteStep reached the renderer and its flowers were offered');
    // Clean exit so no flow outlives the test.
    await t.tap(find.byKey(const Key('padi-stop')));
    await t.pump();
    await t.tap(find.byKey(const Key('padi-close')));
    await pumpN(t);
    expect(find.byType(PadiPoojaScreen), findsNothing);
    // The static seams reset with the stand-in.
    expect(PlaceholderSanctum.debugPadiFlowers.value, isEmpty);
    expect(PlaceholderSanctum.debugPadiAarti.value, isFalse);
  });
}
