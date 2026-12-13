// Padi Pooja fix batch (8 Dec 2026) — widget-level proofs:
//  * the stand-in renderer honours the full scene contract (staircase
//    hit-test, lit events, completion) — the regression guard for the
//    defect where the scene never reached the phone;
//  * the Padi screen delivers the scene to the renderer, shows the
//    transport controls, and its panel lamps complete a step (the lamp
//    handler no longer branches on which renderer is present, so this
//    exercises the same path a Unity build takes);
//  * the screen-awake wakelock is held by every pooja session screen
//    (Padi, everyday Pooja, Vratam) and released on exit, refcounted
//    when session screens nest.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/app/app.dart';
import 'package:kalpam/app/app_state.dart';
import 'package:kalpam/core/audio/kalpam_audio.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/features/padi/padi_flow.dart';
import 'package:kalpam/features/padi/padi_pooja_screen.dart';
import 'package:kalpam/features/sannidhanam/pooja_screen.dart';
import 'package:kalpam/features/sannidhanam/pooja_setup_screen.dart';
import 'package:kalpam/features/sannidhanam/sanctum_view.dart';
import 'package:kalpam/features/vratam/vratam_screen.dart';
import 'package:kalpam/pooja_engine/sanctum_bridge.dart';
import 'package:kalpam/pooja_engine/screen_awake.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/audio/fakes.dart';

class FakeAwakeGate implements AwakeGate {
  int enables = 0;
  int disables = 0;
  @override
  Future<void> enable() async => enables++;
  @override
  Future<void> disable() async => disables++;
}

late FakeAwakeGate gate;

Future<AppState> boot(WidgetTester t, {String at = '2026-11-27T04:00:00+05:30'}) async {
  SharedPreferences.setMockInitialValues({
    'onboarded': true, 'lang': 'en', 'deity': 'ayyappa', 'godPinned': true, 'city': 'hyderabad',
    'profiles': '[{"id":"p1","name":"Sharath","gotra":"Bharadwaja"}]', 'activeProfile': 'p1',
    'notifPrefs': '{"permissionAsked":true}',
  });
  final repo = await t.runAsync(() => PackRepository.load((p) => File(p).readAsString()));
  KalpamShell.tabIndex.value = 0;
  return AppState(repo: repo!, prefs: await SharedPreferences.getInstance(), clock: () => DateTime.parse(at));
}


/// Bounded pumps instead of pumpAndSettle: the shell carries perpetual
/// tickers, so settle never comes once several tabs have run (the same
/// reason the capture tests pump this way).
Future<void> pumpN(WidgetTester t, [int n = 8]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 120));
  }
}

/// Pops the route owning [f] (the session screens are immersive and
/// have no AppBar back button for pageBack() to find).
Future<void> popRoute(WidgetTester t, Finder f) async {
  Navigator.of(t.element(f)).pop();
  await pumpN(t);
}

/// Waits for a flow condition by pumping: the flow's delays and the
/// fake tracks run on a mix of fake timers and real stopwatches, so the
/// loop pumps fake time while real time accumulates (the name pause
/// alone is 5 real seconds).
Future<void> waitFlow(WidgetTester t, bool Function(PadiFlowController f) ok, String what) async {
  final f = PadiPoojaScreen.debugFlow.value;
  expect(f, isNotNull, reason: 'the Padi flow is running');
  final w = Stopwatch()..start();
  while (!ok(f!)) {
    if (w.elapsed > const Duration(seconds: 25)) break;
    // The sanctum phases precede the steps (founder's order,
    // 9 Dec 2026): release their Hands-on offering waits on the way,
    // as the devotee's tap on the offering button would.
    if (f.awaitingAction) f.performAction();
    await t.pump(const Duration(milliseconds: 50));
  }
  expect(ok(f), isTrue, reason: what);
}

void main() {
  setUp(() {
    debugRecordingPlayer = () => FakeTrack(const Duration(milliseconds: 30));
    gate = FakeAwakeGate();
    ScreenAwake.gate = gate;
    ScreenAwake.resetForTest();
  });
  tearDown(() {
    debugRecordingPlayer = null;
    ScreenAwake.resetForTest();
  });

  testWidgets('stand-in: the Padi scene contract — staircase hit-test, lit events, completion', (t) async {
    final repo = await t.runAsync(() => PackRepository.load((p) => File(p).readAsString()));
    final bridge = SanctumBridge();
    final events = <SanctumEvent>[];
    final sub = bridge.events.listen(events.add);
    await t.pumpWidget(MaterialApp(
      home: SizedBox(width: 400, height: 800, child: SanctumView(bridge: bridge, deity: repo!.deities['ayyappa']!)),
    ));
    await t.pump();
    bridge.send(SanctumCommand.setInsets(top: 0.1, bottom: 0.2));
    bridge.send(SanctumCommand.loadSanctum('padi_pooja', alankaram: 'daily'));
    await t.pump();
    expect(find.byKey(const Key('padi-standin')), findsOneWidget, reason: 'the staircase scene renders');

    // A tap at step 3's tread centre. The staircase spans band-relative
    // y .50 (top, step 18) to .985 (foot, step 1): each band is
    // .485/18 ≈ .02694 tall, step 3's centre is .985 − 2.5 × .02694 ≈
    // .9176; mapped through the insets just sent (top .1, band .7):
    // .1 + .9176 × .7 ≈ .742.
    const absY = 0.742;
    bridge.send(SanctumCommand('effect', {'effect': 'tap:0.500,${absY.toStringAsFixed(3)}'}));
    await t.pump();
    final taps = events.where((e) => e.type == SanctumEventType.padiStepTapped).toList();
    expect(taps, hasLength(1));
    expect(taps.single.value, 3);

    for (var n = 1; n <= 18; n++) {
      bridge.send(SanctumCommand('padiCompleteStep', {'step': n}));
    }
    await t.pump();
    expect(events.where((e) => e.type == SanctumEventType.padiStepLit), hasLength(18));
    expect(events.where((e) => e.type == SanctumEventType.padiComplete), hasLength(1));
    // The subscription is deliberately left open: cancelling a listener
    // on the bridge's sync broadcast stream from outside the tree
    // wedges this Flutter version's test completion (probed 8 Dec 2026);
    // the app itself only cancels from screen dispose, which is safe.
    expect(sub.isPaused, isFalse);
  });

  testWidgets('Padi screen: scene delivered, transport present, panel lamp completes a step, wakelock held then released', (t) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final state = await boot(t);
    KalpamShell.tabIndex.value = 1; // Sannidhanam
    await t.pumpWidget(KalpamApp(state: state));
    await pumpN(t);
    await t.scrollUntilVisible(find.byKey(const Key('pooja-choice-padi')), 160);
    await pumpN(t);
    await t.tap(find.byKey(const Key('pooja-choice-padi')));
    await pumpN(t);

    expect(find.byType(PadiPoojaScreen), findsOneWidget);
    expect(find.byKey(const Key('padi-standin')), findsOneWidget,
        reason: 'REGRESSION (8 Dec 2026): loadSanctum must reach the renderer — the staircase, not the plain sanctum');
    expect(find.byKey(const Key('padi-pause')), findsOneWidget);
    expect(find.byKey(const Key('padi-stop')), findsOneWidget);
    expect(find.byKey(const Key('padi-prev-step')), findsOneWidget);
    expect(ScreenAwake.holders, 1);
    expect(gate.enables, 1);
    expect(gate.disables, 0);

    // Drive to step 1's tap wait (real time: the 5 s name pause runs).
    await waitFlow(t, (f) => f.awaitingTap && f.currentStep == 1, 'step 1 awaits its tap');
    await t.pump();
    expect(find.byKey(const Key('padi-tap-hint')), findsOneWidget);

    // The panel lamp completes the step — the same handler a Unity
    // build uses (it no longer checks which renderer is present).
    await t.tap(find.descendant(of: find.byKey(const Key('padi-step-dots')), matching: find.text('1')));
    await waitFlow(t, (f) => f.litCount == 1, 'step 1 lamp lit via the panel');
    await t.pump();

    // Pause holds the pooja; stop ends it with the stopped state shown.
    await t.tap(find.byKey(const Key('padi-pause')));
    await t.pump();
    expect(PadiPoojaScreen.debugFlow.value!.paused, isTrue);
    await t.tap(find.byKey(const Key('padi-pause')));
    await t.pump();
    expect(PadiPoojaScreen.debugFlow.value!.paused, isFalse);
    await t.tap(find.byKey(const Key('padi-stop')));
    await t.pump();
    expect(find.byKey(const Key('padi-stopped')), findsOneWidget);

    await t.tap(find.byKey(const Key('padi-close')));
    await pumpN(t);
    expect(find.byType(PadiPoojaScreen), findsNothing);
    expect(ScreenAwake.holders, 0);
    expect(gate.disables, 1, reason: 'leaving the pooja restores normal auto-lock');
  });

  testWidgets('Vratam screen holds the wakelock; the pooja it pushes nests (refcounted)', (t) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    PoojaScreen.debugTimeScale = 0.002;
    PoojaScreen.debugUseSensors = false;
    final state = await boot(t);
    await t.pumpWidget(KalpamApp(state: state));
    await pumpN(t);
    await t.drag(find.byType(Scrollable).first, const Offset(0, -150));
    await pumpN(t);
    await t.tap(find.byKey(const ValueKey('hero-join')));
    await pumpN(t);
    await t.ensureVisible(find.byKey(const Key('join-begin')));
    await t.tap(find.byKey(const Key('join-begin')));
    await pumpN(t);
    expect(find.byType(VratamScreen), findsOneWidget);
    expect(ScreenAwake.holders, 1);
    expect(gate.enables, 1);

    await t.ensureVisible(find.byKey(const ValueKey('vratam-tab-vidhanam')));
    await t.tap(find.byKey(const ValueKey('vratam-tab-vidhanam')));
    await pumpN(t);
    // Build 1.2.5: the Begin sits below the 12-step Archana outline —
    // drag until the lazy list builds it.
    final outline = find.ancestor(of: find.text('Moola Mantram'), matching: find.byType(ListView));
    for (var i = 0; i < 15 && find.byKey(const ValueKey('vidhanam-begin')).evaluate().isEmpty; i++) {
      await t.drag(outline, const Offset(0, -400));
      await t.pump(const Duration(milliseconds: 200));
    }
    await t.ensureVisible(find.byKey(const ValueKey('vidhanam-begin')));
    await t.tap(find.byKey(const ValueKey('vidhanam-begin')));
    await pumpN(t);
    expect(find.byType(PoojaScreen), findsOneWidget);
    expect(ScreenAwake.holders, 2, reason: 'the pushed pooja adds its own hold');
    expect(gate.enables, 1, reason: 'the platform wakelock is enabled once');

    await popRoute(t, find.byType(PoojaScreen));
    expect(ScreenAwake.holders, 1);
    expect(gate.disables, 0, reason: 'the vratam underneath still holds it');
    await popRoute(t, find.byType(VratamScreen));
    expect(ScreenAwake.holders, 0);
    expect(gate.disables, 1);
  });

  testWidgets('everyday PoojaScreen holds the wakelock and releases it on exit', (t) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    PoojaScreen.debugTimeScale = 0.002;
    PoojaScreen.debugUseSensors = false;
    final state = await boot(t);
    await t.pumpWidget(KalpamApp(state: state));
    await t.pump(const Duration(milliseconds: 100));
    KalpamShell.go(1);
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(find.byKey(const Key('mode-watch')));
    await t.pump();
    final list = find.descendant(of: find.byType(PoojaSetupBody), matching: find.byType(Scrollable)).first;
    await t.scrollUntilVisible(find.byKey(const Key('begin-pooja')), 200, scrollable: list);
    await t.drag(list, const Offset(0, -300));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.byKey(const Key('begin-pooja')));
    for (var i = 0; i < 40 && find.byType(PoojaScreen).evaluate().isEmpty; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(PoojaScreen), findsOneWidget);
    expect(ScreenAwake.holders, 1);
    expect(gate.enables, 1);
    await t.tap(find.byKey(const Key('pooja-close')));
    await pumpN(t);
    expect(find.byType(PoojaScreen), findsNothing);
    expect(ScreenAwake.holders, 0);
    expect(gate.disables, 1);
  });
}
