/// Sannidhanam device capture (founder proof rule, 28 Nov 2026): runs the
/// real app on the iOS Simulator / Android emulator: Today's Ayyappa Pooja
/// tile, the two-pooja Sannidhanam, a HANDS-ON 5-minute Archana through the
/// upachara icon bar (Sankalpam, bell, deepam, flower shower, naivedyam,
/// archana one flower per name, aarti circles with the armed plate,
/// namaskaram, closing), a WATCH MODE pooja, and the Bhajans tab, in real
/// time so the screen recording shows it.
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
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/features/sannidhanam/pooja_screen.dart';
import 'package:kalpam/features/sannidhanam/pooja_setup_screen.dart';
import 'package:kalpam/features/sannidhanam/sanctum_view.dart';
import 'package:kalpam/pooja_engine/pooja_session.dart';
import 'package:kalpam/pooja_engine/sanctum_bridge.dart';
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

  Finder sanctum() =>
      find.byKey(const Key('sanctum-input')).evaluate().isNotEmpty ? find.byKey(const Key('sanctum-input')) : find.byType(SanctumView);

  Rect area(WidgetTester t) => t.getRect(sanctum());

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

  /// Performs the current step the way a devotee does now: by tapping the
  /// glowing upachara icon (actions fire only from the icon bar), and for
  /// the aarti, circling the armed plate around Swamy.
  Future<void> perform(WidgetTester t, PoojaSession s) async {
    final icon = s.expectedIcon;
    if (icon == null) {
      await wait(t, 500);
      return;
    }
    // During the Sankalpam name pause the bar gives way to the name line
    // for 5 seconds; 05b then plays by itself (no tap).
    if (s.namePause) {
      await wait(t, 700);
      return;
    }
    final bar = find.descendant(of: find.byKey(const Key('upachara-bar')), matching: find.byType(Scrollable));
    if (bar.evaluate().isEmpty) {
      await wait(t, 500);
      return;
    }
    // The strip can change under us (the Sankalpam pause, a step change),
    // so take one small step at a time and let the loop call again.
    final target = find.byKey(Key('icon-$icon'));
    try {
      if (target.evaluate().isEmpty) {
        // The bar slides to the glowing icon by itself; if it is still off
        // screen, scroll toward it (left of the visible icons → drag right).
        final visible = [
          for (final id in PoojaSession.icons)
            if (find.byKey(Key('icon-$id')).evaluate().isNotEmpty) PoojaSession.icons.indexOf(id),
        ];
        final want = PoojaSession.icons.indexOf(icon);
        final leftOf = visible.isNotEmpty && want >= 0 && want < visible.first;
        await t.drag(bar.first, Offset(leftOf ? 200 : -120, 0));
        await wait(t, 300);
        return;
      }
      await t.ensureVisible(target);
      await wait(t, 250);
      if (target.evaluate().isEmpty || s.expectedIcon != icon) return;
      await t.tap(target);
    } on StateError {
      await wait(t, 500);
      return;
    }
    await wait(t, 900);
  }

  /// Taps an icon of the bar, scrolling it into view first.
  Future<void> tapIcon(WidgetTester t, String id) async {
    final k = find.byKey(Key('icon-$id'));
    final bar = find.descendant(of: find.byKey(const Key('upachara-bar')), matching: find.byType(Scrollable));
    for (var i = 0; i < 4 && k.evaluate().isEmpty && bar.evaluate().isNotEmpty; i++) {
      await t.drag(bar.first, Offset(i < 2 ? -200 : 200, 0));
      await wait(t, 300);
    }
    if (k.evaluate().isEmpty) return;
    await t.ensureVisible(k);
    await t.tap(k);
    await t.pump(const Duration(milliseconds: 50));
  }

  /// Dhoopam: three turns with the ganta; the smoke shot mid-turn. Unity
  /// logs "[Kalpam] dhoop rate=<r> alive=<n>" once a second meanwhile.
  Future<void> dhoop(WidgetTester t, PoojaSession s, String name) async {
    await tapIcon(t, 'dhoopam');
    // ignore: avoid_print
    print('KALPAM_INFO dhoopam tapped: running=${s.runningAction} (${s.runningSeconds}s)');
    await wait(t, 4300);
    await shot(t, name);
    await wait(t, 6200);
    // ignore: avoid_print
    print('KALPAM_INFO dhoopam done: running=${s.runningAction}');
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
    await shot(t, '00-today-ayyappa-pooja-tile');

    // ---------------------------------------------------------- hands-on
    // The Ayyappa Pooja tile on Today opens the Sannidhanam with Ayyappa.
    await tapKey(t, const ValueKey('today-ayyappa-pooja'));
    await wait(t, 1500);
    await shot(t, '01-sannidhanam-setup');
    KalpamApp.navigatorKey.currentState!.pop();
    await wait(t, 800);
    KalpamShell.go(1);
    await wait(t, 1500);
    await tapKey(t, const Key('mode-handsOn'));
    final list = find.descendant(of: find.byType(PoojaSetupBody), matching: find.byType(Scrollable)).first;
    await t.scrollUntilVisible(find.byKey(const Key('pooja-choice-guruswamy_nitya')), 200, scrollable: list);
    await wait(t, 500);
    await shot(t, '01b-three-pooja-choices');
    // Three choices now: the Archana card may have scrolled out of the list.
    if (find.byKey(const Key('pooja-choice-archana5')).evaluate().isEmpty) {
      await t.scrollUntilVisible(find.byKey(const Key('pooja-choice-archana5')), -200, scrollable: list);
    }
    await tapKey(t, const Key('pooja-choice-archana5'));
    await t.scrollUntilVisible(find.byKey(const Key('begin-pooja')), 200, scrollable: list);
    await tapKey(t, const Key('begin-pooja'));

    // The 3D sanctum loads (Unity) or the stand-in appears.
    for (var i = 0; i < 40 && (PoojaScreen.debugSession.value?.status ?? PoojaStatus.notStarted) == PoojaStatus.notStarted; i++) {
      await wait(t, 500);
    }
    await wait(t, 1500);
    await shot(t, '02-sanctum-loaded');
    // Touching the scene performs nothing; a drag only moves the view.
    final s0 = PoojaScreen.debugSession.value!;
    final at0 = s0.stepIndex;
    await swipe(t, const Offset(0.3, 0.4), const Offset(0.7, 0.45));
    await t.tapAt(t.getRect(sanctum()).center);
    await wait(t, 600);
    // ignore: avoid_print
    print('KALPAM_INFO scene touch performed nothing: ${s0.stepIndex == at0 && s0.actionsDone == 0}');
    // Dhoopam smoke at the default tier, mid-turn (a free offering during
    // the Sankalpam: it never moves the pooja on).
    await dhoop(t, s0, '02b-dhoopam-smoke-mid-turn');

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
    var archanaBar = false;
    while (s.status != PoojaStatus.completed && s.step.upachara != 'closing' && guard++ < 260) {
      final up = s.step.upachara;
      final before = s.stepIndex;
      await perform(t, s);
      tries = s.stepIndex == before ? tries + 1 : 0;
      if (tries > 0 && tries % 10 == 0) {
        // ignore: avoid_print
        print(
          'KALPAM_STALL step=${s.stepIndex + 1} ${s.step.upachara} expected=${s.expectedIcon} pause=${s.namePause} '
          'waitVoice=${s.waitingForVoice} actions=${s.actionsDone}/${s.step.target} free=${s.lastFreeEffect} '
          'bar=${find.byKey(const Key('upachara-bar')).evaluate().length} icon=${find.byKey(Key('icon-$up')).evaluate().length}',
        );
      }
      if (tries > 40) fail('Step "$up" did not advance after 40 attempts');
      if (up == 'archana' && !archanaBar) {
        archanaBar = true;
        await wait(t, 3000);
        await shot(t, '06a-icon-bar-during-archana');
      }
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
    final watchShots = {
      'deepam': '11-watch-deepam',
      'pushpam': '12-watch-flowers',
      'aarti': '13-watch-aarti',
      'archana': '14-watch-archana',
    };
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
    for (final l in [...s.playLog, ...w.playLog].where((l) => l.contains('unity-error'))) {
      // ignore: avoid_print
      print(l);
    }
    // ignore: avoid_print
    print('KALPAM_INFO unity errors: ${[...s.playLog, ...w.playLog].where((l) => l.contains('unity-error')).length}');

    // Low-end test: the lowest quality tier, fps logged, the smoke still seen.
    if (find.byKey(const Key('pooja-done')).evaluate().isNotEmpty) await tapKey(t, const Key('pooja-done'));
    await wait(t, 1000);
    KalpamShell.go(1);
    await wait(t, 1500);
    final list3 = find.descendant(of: find.byType(PoojaSetupBody), matching: find.byType(Scrollable)).first;
    if (find.byKey(const Key('mode-handsOn')).evaluate().isEmpty) {
      await t.scrollUntilVisible(find.byKey(const Key('mode-handsOn')), -200, scrollable: list3);
    }
    await tapKey(t, const Key('mode-handsOn'));
    await t.scrollUntilVisible(find.byKey(const Key('begin-pooja')), 200, scrollable: list3);
    await tapKey(t, const Key('begin-pooja'));
    for (var i = 0; i < 40 && (PoojaScreen.debugSession.value?.status ?? PoojaStatus.notStarted) == PoojaStatus.notStarted; i++) {
      await wait(t, 500);
    }
    final low = PoojaScreen.debugSession.value!;
    final fps = <double>[];
    final sub = low.bridge.events.listen((e) {
      if (e.type == SanctumEventType.fps && e.value != null) fps.add(e.value!);
    });
    low.bridge.send(SanctumCommand.setQuality(0));
    await wait(t, 1500);
    await dhoop(t, low, '18-low-tier-dhoopam-smoke');
    await wait(t, 4000);
    await sub.cancel();
    // ignore: avoid_print
    print(
      'KALPAM_FPS tier=0 samples=${fps.length} min=${fps.isEmpty ? '-' : fps.reduce(math.min)} '
      'avg=${fps.isEmpty ? '-' : (fps.reduce((a, b) => a + b) / fps.length).toStringAsFixed(1)} all=$fps',
    );
    KalpamApp.navigatorKey.currentState!.popUntil((r) => r.isFirst);
    await wait(t, 1000);
    if (find.byKey(const Key('pooja-done')).evaluate().isNotEmpty) await tapKey(t, const Key('pooja-done'));
    await wait(t, 1000);

    // Bhajans tab: only the delivered recordings.
    KalpamShell.go(3);
    await wait(t, 1500);
    await shot(t, '16-bhajans-tab');
    await t.drag(find.byType(Scrollable).first, const Offset(0, -500));
    await wait(t, 800);
    await shot(t, '17-bhajans-tab-more');
  }, timeout: const Timeout(Duration(minutes: 25)));
}
