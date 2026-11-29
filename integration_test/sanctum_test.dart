/// Sannidhanam device capture (founder proof rule, 28 Nov 2026): runs the
/// real app on the iOS Simulator / Android emulator, performs an Ayyappa
/// pooja HANDS-ON through the gesture layer (Sankalpam, bell, deepam,
/// flower shower, naivedyam, archana one flower per name, aarti circles,
/// namaskaram, closing) and then starts a WATCH MODE pooja, in real time so
/// the screen recording shows it.
///
/// Built with --dart-define=KALPAM_UNITY=true it exercises the Unity 3D
/// sanctum; without, the Flutter stand-in. Prints `KALPAM_SHOT name` when
/// a screenshot should be taken: the CI script takes it from the simulator /
/// emulator screen itself, because Flutter's own screenshot API cannot see
/// the Unity platform view.
///
/// Run: flutter drive --driver test_driver/integration_test.dart \
///        --target integration_test/sanctum_test.dart [--dart-define=KALPAM_UNITY=true]
library;

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kalpam/app/app.dart';
import 'package:kalpam/app/app_state.dart';
import 'package:kalpam/core/content/models.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/features/sannidhanam/pooja_screen.dart';
import 'package:kalpam/features/sannidhanam/pooja_setup_screen.dart';
import 'package:kalpam/features/sannidhanam/sanctum_view.dart';
import 'package:kalpam/pooja_engine/pooja_session.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> wait(WidgetTester t, int ms) async {
    final end = DateTime.now().add(Duration(milliseconds: ms));
    while (DateTime.now().isBefore(end)) {
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> shot(WidgetTester t, String name) async {
    await wait(t, 400);
    // ignore: avoid_print
    print('KALPAM_SHOT $name');
    await wait(t, 1400);
  }

  Future<void> tapKey(WidgetTester t, Key k) async {
    await t.ensureVisible(find.byKey(k));
    await wait(t, 300);
    await t.tap(find.byKey(k));
    await wait(t, 700);
  }

  Finder sanctum() => find.byKey(const Key('sanctum-input')).evaluate().isNotEmpty
      ? find.byKey(const Key('sanctum-input'))
      : find.byType(SanctumView);

  Rect area(WidgetTester t) => t.getRect(sanctum());

  Future<void> tapSanctum(WidgetTester t, {double x = 0.5, double y = 0.55}) async {
    final r = area(t);
    await t.tapAt(Offset(r.left + r.width * x, r.top + r.height * y));
    await wait(t, 450);
  }

  Future<void> swipe(WidgetTester t, Offset from, Offset to, {int steps = 14, int ms = 360}) async {
    final r = area(t);
    Offset p(Offset n) => Offset(r.left + r.width * n.dx, r.top + r.height * n.dy);
    final g = await t.startGesture(p(from));
    for (var i = 1; i <= steps; i++) {
      await g.moveTo(p(Offset.lerp(from, to, i / steps)!));
      await t.pump(Duration(milliseconds: ms ~/ steps));
    }
    await g.up();
    await wait(t, 500);
  }

  /// One clockwise circle around the idol with the aarti plate.
  Future<void> circle(WidgetTester t, {double seconds = 2.6}) async {
    final r = area(t);
    const steps = 48;
    Offset at(double a) => Offset(r.left + r.width * (0.5 + 0.28 * math.cos(a)), r.top + r.height * (0.5 + 0.22 * math.sin(a)));
    final g = await t.startGesture(at(-math.pi / 2));
    for (var i = 1; i <= steps + 3; i++) {
      await g.moveTo(at(-math.pi / 2 + 2 * math.pi * i / steps));
      await t.pump(Duration(milliseconds: (seconds * 1000 / steps).round()));
    }
    await g.up();
    await wait(t, 300);
  }

  Future<void> hold(WidgetTester t, int ms) async {
    final r = area(t);
    final g = await t.startGesture(r.center);
    await wait(t, ms);
    await g.up();
    await wait(t, 400);
  }

  /// Performs whatever the current step asks for, the way a devotee would.
  Future<void> perform(WidgetTester t, PoojaSession s) async {
    final step = s.step;
    switch (step.action) {
      case PoojaAction.tap:
        await tapSanctum(t);
      case PoojaAction.shake: // bell: tap fallback (no accelerometer in CI)
        await tapSanctum(t, x: 0.7, y: 0.35);
        await wait(t, 500);
      case PoojaAction.shower:
        // The 3D view runs behind the step panel, so stay in its upper part.
        await swipe(t, const Offset(0.5, 0.62), const Offset(0.5, 0.2));
        await wait(t, 900);
      case PoojaAction.dragCircle:
        await circle(t);
      case PoojaAction.pour:
        await swipe(t, const Offset(0.4, 0.2), const Offset(0.4, 0.9), steps: 30, ms: 1600);
      case PoojaAction.swipeDown:
        await swipe(t, const Offset(0.6, 0.3), const Offset(0.6, 0.85), steps: 6, ms: 120);
      case PoojaAction.blow: // shankh: press and hold
        await hold(t, 1300);
      case PoojaAction.walkAround:
        for (var i = 0; i < 3; i++) {
          await swipe(t, const Offset(0.15, 0.5), const Offset(0.85, 0.5), steps: 16, ms: 700);
        }
      case PoojaAction.archana:
        await tapSanctum(t, x: 0.5, y: 0.55);
      case PoojaAction.none:
        await wait(t, 500);
    }
  }

  testWidgets('Sannidhanam: hands-on Ayyappa pooja, then Watch Mode', (t) async {
    // Wednesday: Ayyappa is the Day God; pin him anyway so the run is stable.
    final fixed = DateTime.parse('2026-12-02T06:35:00+05:30');
    SharedPreferences.setMockInitialValues({
      'onboarded': true,
      'lang': 'en',
      'city': 'hyderabad',
      'deity': 'ayyappa',
      'godPinned': true,
      'archanaFormLast': 'short',
    });
    final repo = await PackRepository.load(rootBundle.loadString);
    final state = AppState(repo: repo, prefs: await SharedPreferences.getInstance(), clock: () => fixed);
    PoojaScreen.debugUseSensors = false;
    PoojaScreen.debugTimeScale = 1;
    // ignore: avoid_print
    print('KALPAM_INFO unity=${SanctumView.willUseUnity}');
    await t.pumpWidget(KalpamApp(state: state));
    await wait(t, 2000);

    // ---------------------------------------------------------- hands-on
    KalpamShell.go(1);
    await wait(t, 1500);
    await shot(t, '01-sannidhanam-setup');
    await tapKey(t, const Key('mode-handsOn'));
    final list = find.descendant(of: find.byType(PoojaSetupBody), matching: find.byType(Scrollable)).first;
    await t.scrollUntilVisible(find.byKey(const Key('pooja-choice-archana5')), 200, scrollable: list);
    await tapKey(t, const Key('pooja-choice-archana5'));
    await t.scrollUntilVisible(find.byKey(const Key('begin-pooja')), 200, scrollable: list);
    await tapKey(t, const Key('begin-pooja'));

    // The 3D sanctum loads (Unity) or the stand-in appears.
    for (var i = 0; i < 40 && (PoojaScreen.debugSession.value?.status ?? PoojaStatus.notStarted) == PoojaStatus.notStarted; i++) {
      await wait(t, 500);
    }
    await wait(t, 1500);
    await shot(t, '02-sanctum-loaded');

    final shots = <String, String>{
      'deepam': '03-deepam-lit',
      'pushpam': '04-flower-shower',
      'archana': '06-archana-flowers',
      'aarti': '07-aarti',
      'naivedyam': '05-naivedyam',
    };
    final s = PoojaScreen.debugSession.value!;
    var guard = 0;
    var tries = 0;
    while (s.status != PoojaStatus.completed && s.step.upachara != 'closing' && guard++ < 260) {
      final up = s.step.upachara;
      final before = s.stepIndex;
      await perform(t, s);
      tries = s.stepIndex == before ? tries + 1 : 0;
      if (tries > 40) fail('Step "$up" did not advance after 40 attempts');
      if (s.stepIndex != before || s.status == PoojaStatus.completed) {
        final name = shots.remove(up);
        if (name != null) await shot(t, name);
        await wait(t, 700);
      }
    }
    // Closing: Harivarasanam, the nada closes by itself.
    await wait(t, 8000);
    await shot(t, '08-closing-curtains');
    for (var i = 0; i < 40 && find.byKey(const Key('pooja-done')).evaluate().isEmpty; i++) {
      await wait(t, 1000);
    }
    await shot(t, '09-hands-on-complete');
    await tapKey(t, const Key('pooja-done'));
    await wait(t, 1500);

    // -------------------------------------------------------- Watch Mode
    PoojaScreen.debugTimeScale = 0.6;
    // "Back to Today" leaves the sanctum; open the Sannidhanam tab again.
    KalpamShell.go(1);
    await wait(t, 1500);
    final list2 = find.descendant(of: find.byType(PoojaSetupBody), matching: find.byType(Scrollable)).first;
    if (find.byKey(const Key('mode-watch')).evaluate().isEmpty) {
      await t.scrollUntilVisible(find.byKey(const Key('mode-watch')), -200, scrollable: list2);
    }
    await tapKey(t, const Key('mode-watch'));
    await t.scrollUntilVisible(find.byKey(const Key('begin-pooja')), 200, scrollable: list2);
    await tapKey(t, const Key('begin-pooja'));
    for (var i = 0; i < 40 && (PoojaScreen.debugSession.value?.status ?? PoojaStatus.notStarted) == PoojaStatus.notStarted; i++) {
      await wait(t, 500);
    }
    await wait(t, 2500);
    await shot(t, '10-watch-mode-started');
    final w = PoojaScreen.debugSession.value!;
    final watchShots = {'deepam': '11-watch-deepam', 'pushpam': '12-watch-flowers', 'aarti': '13-watch-aarti', 'archana': '14-watch-archana'};
    for (var i = 0; i < 220 && w.status != PoojaStatus.completed; i++) {
      final name = watchShots[w.step.upachara];
      if (name != null && w.actionsDone >= 0) {
        await wait(t, 2600);
        if (watchShots.remove(w.step.upachara) != null) await shot(t, name);
      }
      await wait(t, 500);
    }
    await wait(t, 2000);
    await shot(t, '15-watch-complete');
  }, timeout: const Timeout(Duration(minutes: 15)));
}
