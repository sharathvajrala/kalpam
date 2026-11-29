/// Day God sanctums proof (founder, 29 Nov 2026, plates v2): for each
/// weekday in Day God mode, the god the weekday map names opens in the
/// Sannidhanam with its own painted plate and the SAME interaction flow as
/// Ayyappa. Per god the run takes:
///   `<n>-<god>-0-today`        Today, with the Day God for that weekday
///   `<n>-<god>-1-sanctum`      the plate sanctum, loaded, Hands-on
///   `<n>-<god>-2-pushpam`      Pushpam mid-shower (flowers onto that peetham)
///   `<n>-<god>-3-aarathi`      Aarathi circling before that god's idol
///   `<n>-<god>-4-watch`        Watch Mode running the same pooja by itself
/// Every icon of the bar is tapped once per god as a free offering (the
/// full 8-icon flow), and the step-by-step Hands-on Archana is exercised by
/// sanctum_test.dart (god-agnostic engine).
///
/// Run: flutter drive --driver test_driver/integration_test.dart \
///        --target integration_test/day_gods_test.dart --dart-define=KALPAM_UNITY=true
library;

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

  Future<void> shot(WidgetTester t, String name, {int before = 400}) async {
    await wait(t, before);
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

  /// Taps an icon of the bar, scrolling it into view first.
  Future<bool> tapIcon(WidgetTester t, String id) async {
    final k = find.byKey(Key('icon-$id'));
    final bar = find.descendant(of: find.byKey(const Key('upachara-bar')), matching: find.byType(Scrollable));
    for (var i = 0; i < 6 && k.evaluate().isEmpty && bar.evaluate().isNotEmpty; i++) {
      await t.drag(bar.first, Offset(i < 3 ? -200 : 200, 0));
      await wait(t, 300);
    }
    if (k.evaluate().isEmpty) return false;
    await t.ensureVisible(k);
    await t.tap(k);
    await t.pump(const Duration(milliseconds: 50));
    return true;
  }

  Future<PoojaSession> begin(WidgetTester t, String mode) async {
    KalpamShell.go(1);
    await wait(t, 1500);
    final list = find.descendant(of: find.byType(PoojaSetupBody), matching: find.byType(Scrollable)).first;
    if (find.byKey(Key('mode-$mode')).evaluate().isEmpty) {
      await t.scrollUntilVisible(find.byKey(Key('mode-$mode')), -200, scrollable: list);
    }
    await tapKey(t, Key('mode-$mode'));
    await t.scrollUntilVisible(find.byKey(const Key('begin-pooja')), 200, scrollable: list);
    PoojaScreen.debugSession.value = null;
    await tapKey(t, const Key('begin-pooja'));
    for (var i = 0; i < 60 && (PoojaScreen.debugSession.value?.status ?? PoojaStatus.notStarted) == PoojaStatus.notStarted; i++) {
      await wait(t, 500);
    }
    return PoojaScreen.debugSession.value!;
  }

  Future<void> leave(WidgetTester t) async {
    KalpamApp.navigatorKey.currentState!.popUntil((r) => r.isFirst);
    await wait(t, 1200);
    if (find.byKey(const Key('pooja-done')).evaluate().isNotEmpty) await tapKey(t, const Key('pooja-done'));
    await wait(t, 800);
  }

  testWidgets('Day God sanctums: plate, Pushpam, Aarathi, Watch Mode for each weekday', (t) async {
    // Mon 30 Nov .. Sun 6 Dec 2026, 6:35 AM IST.
    var now = DateTime.parse('2026-11-30T06:35:00+05:30');
    SharedPreferences.setMockInitialValues({
      'onboarded': true,
      'lang': 'en',
      'city': 'hyderabad',
      'deity': AppState.dayGodId,
      'godPinned': false,
      'archanaFormLast': 'short',
    });
    final repo = await PackRepository.load(rootBundle.loadString);
    final state = AppState(repo: repo, prefs: await SharedPreferences.getInstance(), clock: () => now);
    PoojaScreen.debugUseSensors = false;
    PoojaScreen.debugTimeScale = 1;
    // ignore: avoid_print
    print('KALPAM_INFO unity=${SanctumView.willUseUnity}');
    await t.pumpWidget(KalpamApp(state: state));
    await wait(t, 2000);

    const expected = ['shiva', 'hanuman', 'ganapathy', 'sai_baba', 'lakshmi', 'venkateswara', 'surya'];
    final wrong = <String>[];
    for (var day = 0; day < 7; day++) {
      now = DateTime.parse('2026-11-30T06:35:00+05:30').add(Duration(days: day));
      await state.setProfile(deity: AppState.dayGodId);
      final god = state.deity.id;
      final tag = '${day + 1}-$god';
      // ignore: avoid_print
      print('KALPAM_INFO day=${now.weekday} dayGod=$god expected=${expected[day]} sanctum=${PoojaSetupBodyGate.openSanctums.contains(god)}');
      if (god != expected[day]) wrong.add('${now.weekday}:$god');
      KalpamShell.go(0);
      await wait(t, 1500);
      await shot(t, '$tag-0-today');

      // ------------------------------------------------ Hands-on
      final s = await begin(t, 'handsOn');
      // The sanctum shot waits until Unity has said `ready` (the loading
      // cover is gone), then lets the plate settle. On the first day Unity
      // cold-starts, so it gets longer (run 41's Android Shiva frame was
      // taken while Unity was still loading and came out black).
      final loading = find.descendant(of: find.byType(SanctumView), matching: find.byType(CircularProgressIndicator));
      for (var i = 0; i < 60 && loading.evaluate().isNotEmpty; i++) {
        await wait(t, 500);
      }
      // ignore: avoid_print
      print('KALPAM_INFO $god sanctum ready=${loading.evaluate().isEmpty}');
      await wait(t, day == 0 ? 6000 : 2500);
      await shot(t, '$tag-1-sanctum');
      // Pushpam: three handfuls over 1.2 s; the shot catches them falling.
      await tapIcon(t, 'pushpam');
      await shot(t, '$tag-2-pushpam', before: 900);
      await wait(t, 2500);
      // Aarathi: three circles of 3.3 s; the shot is mid-circle.
      final aarti = await tapIcon(t, 'aarti');
      // ignore: avoid_print
      print('KALPAM_INFO $god aarti tapped=$aarti running=${s.runningAction}');
      await shot(t, '$tag-3-aarathi', before: 1800);
      await wait(t, 8500);
      // The rest of the bar, one free offering each (same timings, same
      // inert-tap rule while one runs).
      for (final icon in ['deepam', 'dhoopam', 'bell', 'shankh', 'coconut', 'naivedyam']) {
        final ok = await tapIcon(t, icon);
        await wait(t, 400);
        final ran = s.runningAction ?? '-';
        // ignore: avoid_print
        print('KALPAM_INFO $god icon=$icon tapped=$ok running=$ran last=${s.lastTap}');
        await wait(t, (PoojaSession.actionLength(icon) * 1000).round() + 600);
      }
      // ignore: avoid_print
      print('KALPAM_INFO $god unity errors: ${s.playLog.where((l) => l.contains('unity-error')).length}');
      await leave(t);

      // ------------------------------------------------ Watch Mode
      PoojaScreen.debugTimeScale = 0.5;
      final w = await begin(t, 'watch');
      var watched = false;
      for (var i = 0; i < 260 && w.status != PoojaStatus.completed; i++) {
        if (!watched && w.step.upachara == 'aarti') {
          watched = true;
          await shot(t, '$tag-4-watch', before: 1600);
        }
        await wait(t, 500);
      }
      // ignore: avoid_print
      print('KALPAM_INFO $god watch status=${w.status.name} aartiSeen=$watched steps=${w.vidhanam.steps.length}');
      PoojaScreen.debugTimeScale = 1;
      await leave(t);
    }
    // ignore: avoid_print
    print('KALPAM_INFO weekday map ${wrong.isEmpty ? 'ok' : 'WRONG $wrong'}');
    expect(wrong, isEmpty);
  }, timeout: const Timeout(Duration(minutes: 60)));
}
