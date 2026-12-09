// Padi Pooja fix batch (8 Dec 2026) — verification captures, READ by
// the builder before the batch is reported: the founder's phone is the
// judge of feel, never the first finder of facts. The frames must show
// the 18-step staircase (the defect was the plain Ayyappa sanctum in
// its place), the tap-wait state, and the transport controls, at
// 375×667 and at a tall aspect. Written to captures/padi-fix/.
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
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/audio/fakes.dart';

Future<void> _shot(WidgetTester t, GlobalKey key, String name) async {
  // toImage must run in the real-async zone (the build30 captures'
  // proven pattern).
  await t.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2.0);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('captures/padi-fix')..createSync(recursive: true);
    File('${dir.path}/$name').writeAsBytesSync(bytes!.buffer.asUint8List());
    expect(File('${dir.path}/$name').lengthSync(), greaterThan(10000), reason: '$name is a real frame, not a blank');
  });
}

Future<void> _pumpN(WidgetTester t, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 120));
  }
}

/// Pumps until the flow condition holds (its delays and the fake
/// tracks mix fake timers with real stopwatches; the name pause alone
/// is 5 real seconds). The sanctum phases precede the steps
/// (founder's order, 9 Dec 2026): their Hands-on offering waits are
/// released on the way, as the devotee's offering tap would.
Future<void> _untilFlow(WidgetTester t, bool Function(PadiFlowController f) ok, String what) async {
  final f = PadiPoojaScreen.debugFlow.value!;
  final w = Stopwatch()..start();
  while (!ok(f)) {
    if (w.elapsed > const Duration(seconds: 25)) fail('timed out waiting for $what');
    if (f.awaitingAction) f.performAction();
    await t.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _captureSize(WidgetTester t, GlobalKey capKey, String tag, Size physical, double dpr) async {
  t.view.physicalSize = physical;
  t.view.devicePixelRatio = dpr;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues({
    'onboarded': true, 'lang': 'en', 'deity': 'ayyappa', 'godPinned': true, 'city': 'hyderabad',
    'profiles': '[{"id":"p1","name":"Sharath","gotra":"Bharadwaja"}]', 'activeProfile': 'p1',
    'notifPrefs': '{"permissionAsked":true}',
  });
  final repo = await t.runAsync(() => PackRepository.load((p) => File(p).readAsString()));
  final state = AppState(repo: repo!, prefs: await SharedPreferences.getInstance(), clock: () => DateTime.parse('2026-12-07T04:00:00+05:30'));
  KalpamShell.tabIndex.value = 1; // Sannidhanam
  await t.pumpWidget(RepaintBoundary(key: capKey, child: KalpamApp(state: state)));
  await _pumpN(t);
  await t.scrollUntilVisible(find.byKey(const Key('pooja-choice-padi')), 160);
  await _pumpN(t);
  await t.tap(find.byKey(const Key('pooja-choice-padi')));
  await _pumpN(t);
  expect(find.byKey(const Key('padi-standin')), findsOneWidget, reason: 'the staircase scene, not the plain sanctum');
  await _shot(t, capKey, 'opening-staircase-$tag.png');

  await _untilFlow(t, (f) => f.awaitingTap && f.currentStep == 1, 'step 1 tap wait');
  await t.pump();
  expect(find.byKey(const Key('padi-tap-hint')), findsOneWidget);
  expect(find.byKey(const Key('padi-pause')), findsOneWidget, reason: 'transport controls visible');
  await _shot(t, capKey, 'mid-steps-awaiting-tap-$tag.png');

  await t.tap(find.descendant(of: find.byKey(const Key('padi-step-dots')), matching: find.text('1')));
  await _untilFlow(t, (f) => f.litCount == 1 && f.awaitingTap && f.currentStep == 2, 'step 2 tap wait with step 1 lit');
  await t.pump();
  await _shot(t, capKey, 'step-2-first-lamp-lit-$tag.png');
}

void main() {
  setUp(() {
    debugRecordingPlayer = () => FakeTrack(const Duration(milliseconds: 30));
  });
  tearDown(() => debugRecordingPlayer = null);

  testWidgets('Padi captures: small phone 375x667', (t) async {
    await _captureSize(t, GlobalKey(), '375x667', const Size(750, 1334), 2);
  });

  testWidgets('Padi captures: tall phone 1080x2400', (t) async {
    await _captureSize(t, GlobalKey(), 'tall', const Size(1080, 2400), 3);
  });
}
