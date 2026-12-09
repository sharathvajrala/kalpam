// Padi scene-completion batch (8 Dec 2026) — verification captures,
// READ by the builder before the batch is reported: the opening
// staircase with BOTH painted guardian figures at the foot, the
// abhishekam pour, a mid-steps frame after flower offerings, and
// the closing aarathi plate presented before Swamy. (Capture order
// follows the founder's phase order of 9 Dec 2026: the abhishekam
// precedes the steps.) 375×667, written to
// captures/padi-scene-completion/.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/app/app.dart';
import 'package:kalpam/app/app_state.dart';
import 'package:kalpam/core/audio/kalpam_audio.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/features/padi/padi_flow.dart';
import 'package:kalpam/features/padi/padi_pooja_screen.dart';
import 'package:kalpam/features/sannidhanam/placeholder_sanctum.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/audio/fakes.dart';

Future<void> _shot(WidgetTester t, GlobalKey key, String name) async {
  await t.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2.0);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('captures/padi-scene-completion')..createSync(recursive: true);
    File('${dir.path}/$name').writeAsBytesSync(bytes!.buffer.asUint8List());
    expect(File('${dir.path}/$name').lengthSync(), greaterThan(10000), reason: '$name is a real frame, not a blank');
  });
}

Future<void> _pumpN(WidgetTester t, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 120));
  }
}

/// Drives the pooja forward — panel lamp taps at the step waits, the
/// offering button at the sanctum-phase waits, the song skip in the
/// song phase — until [ok] holds. Bounded in real time. The poll step
/// is deliberately fine (10 ms): with 30 ms fake clips a coarser poll
/// lets the flow run clean through a short phase window (the
/// abhishekam pour, the closing aarathi) between two polls and the
/// drive target is never observed — that is how this test first
/// failed, with the flow already at done.
Future<void> _drive(WidgetTester t, bool Function(PadiFlowController f) ok, String what) async {
  final f = PadiPoojaScreen.debugFlow.value!;
  final w = Stopwatch()..start();
  while (!ok(f)) {
    if (w.elapsed > const Duration(seconds: 90)) fail('timed out driving to $what (phase=${f.phase}, step=${f.currentStep}, lit=${f.litCount})');
    if (f.awaitingTap) {
      await t.tap(find.descendant(of: find.byKey(const Key('padi-step-dots')), matching: find.text('${f.currentStep}')));
    } else if (f.awaitingAction) {
      await t.tap(find.byKey(const Key('padi-make-offering')));
    } else if (f.phase == PadiPhase.song) {
      await t.tap(find.byKey(const Key('padi-skip-song')));
    }
    await t.pump(const Duration(milliseconds: 10));
  }
}

void main() {
  setUp(() {
    debugRecordingPlayer = () => FakeTrack(const Duration(milliseconds: 30));
  });
  tearDown(() => debugRecordingPlayer = null);

  testWidgets('Padi scene-completion captures: 375x667', (t) async {
    t.view.physicalSize = const Size(750, 1334);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({
      'onboarded': true, 'lang': 'en', 'deity': 'ayyappa', 'godPinned': true, 'city': 'hyderabad',
      'profiles': '[{"id":"p1","name":"Sharath","gotra":"Bharadwaja"}]', 'activeProfile': 'p1',
      'notifPrefs': '{"permissionAsked":true}',
    });
    final repo = await t.runAsync(() => PackRepository.load((p) => File(p).readAsString()));
    final state = AppState(repo: repo!, prefs: await SharedPreferences.getInstance(), clock: () => DateTime.parse('2026-12-07T04:00:00+05:30'));
    KalpamShell.tabIndex.value = 1; // Sannidhanam
    final capKey = GlobalKey();
    await t.pumpWidget(RepaintBoundary(key: capKey, child: KalpamApp(state: state)));
    await _pumpN(t);
    await t.scrollUntilVisible(find.byKey(const Key('pooja-choice-padi')), 160);
    await _pumpN(t);
    await t.tap(find.byKey(const Key('pooja-choice-padi')));
    await _pumpN(t);
    expect(find.byKey(const Key('padi-standin')), findsOneWidget, reason: 'the staircase scene');
    await _shot(t, capKey, 'opening-staircase-guardians-375x667.png');

    // The founder's order (9 Dec 2026): the abhishekam comes BEFORE
    // the steps. The phase's offering wait is a stable hold; once the
    // offering is made, the phase's clips (30 ms fakes, real-time) run
    // through in a blink, so the flow is PAUSED at its next checkpoint
    // — the pour cue has fired, the kindi stream is running, the phase
    // holds for the frame. No step is lit yet at this point.
    await _drive(t, (f) => f.phase == PadiPhase.abhishekam && f.awaitingAction, 'the abhishekam offering wait');
    final flow = PadiPoojaScreen.debugFlow.value!;
    await t.tap(find.byKey(const Key('padi-make-offering')));
    flow.pause();
    await _pumpN(t);
    expect(flow.phase, PadiPhase.abhishekam, reason: 'held inside the abhishekam phase');
    expect(flow.paused, isTrue, reason: 'the pour frame is held by the pause');
    expect(flow.litCount, 0, reason: 'the steps have not begun — nothing is lit during the abhishekam');
    await _shot(t, capKey, 'abhishekam-pour-375x667.png');
    flow.resume();

    // Through the archana, naivedyam and bhajans, into the steps:
    // three steps completed (lamps + flower offerings), step 4 waiting.
    await _drive(t, (f) => f.litCount == 3 && f.awaitingTap && f.currentStep == 4, 'step 4 wait with 3 steps offered');
    await t.pump();
    expect(PlaceholderSanctum.debugPadiFlowers.value, {1, 2, 3});
    await _shot(t, capKey, 'mid-steps-flowers-375x667.png');

    // All the way to the end: the aarathi plate was presented in the
    // closing (the stand-in's aarti state persists at completion, so
    // the frame is stable — no race against the closing's short clips).
    await _drive(t, (f) => f.phase == PadiPhase.done && PlaceholderSanctum.debugPadiAarti.value, 'the closing aarathi');
    await t.pump();
    await _shot(t, capKey, 'closing-aarathi-375x667.png');
  });
}
