/// Real-device captures for every report (founder testing rule, 28 Nov
/// 2026): runs the actual app on the iOS Simulator / Android emulator,
/// screenshots each changed screen, and paces the morning ritual and the
/// Sannidhanam in real time so the CI screen recording shows them.
/// Run: flutter drive --driver test_driver/integration_test.dart \
///        --target integration_test/captures_test.dart
library;

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kalpam/app/app.dart';
import 'package:kalpam/app/app_state.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/features/sannidhanam/pooja_screen.dart';
import 'package:kalpam/features/sannidhanam/pooja_setup_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  var n = 0;
  var converted = false;

  Future<void> wait(WidgetTester t, int ms) async {
    final end = DateTime.now().add(Duration(milliseconds: ms));
    while (DateTime.now().isBefore(end)) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> shot(WidgetTester t, String name) async {
    if (Platform.isAndroid && !converted) {
      await binding.convertFlutterSurfaceToImage();
      converted = true;
    }
    await wait(t, 600);
    n++;
    await binding.takeScreenshot('${n.toString().padLeft(2, '0')}-$name');
  }

  Future<void> tapKey(WidgetTester t, Key k) async {
    await t.ensureVisible(find.byKey(k));
    await wait(t, 300);
    await t.tap(find.byKey(k));
    await wait(t, 700);
  }

  testWidgets('captures: onboarding, Today, morning ritual, Settings, Sannidhanam', (t) async {
    // Saturday 28 Nov 2026, 6:35 AM IST: Day God = Venkateswara.
    final fixed = DateTime.parse('2026-11-28T06:35:00+05:30');
    SharedPreferences.setMockInitialValues({'archanaFormLast': 'short'});
    final repo = await PackRepository.load(rootBundle.loadString);
    final state = AppState(repo: repo, prefs: await SharedPreferences.getInstance(), clock: () => fixed);
    PoojaScreen.debugUseSensors = false;
    await t.pumpWidget(KalpamApp(state: state));
    await wait(t, 1500);

    // 1. Onboarding with the new defaults.
    await shot(t, 'onboarding-language');
    await t.tap(find.text('English'));
    await wait(t, 900);
    await shot(t, 'onboarding-god-dayGod-default');
    await tapKey(t, const ValueKey('onboarding-next'));
    await tapKey(t, const ValueKey('city-hyderabad'));
    await shot(t, 'onboarding-name-gotram-optional');
    await tapKey(t, const ValueKey('onboarding-skip'));
    await shot(t, 'onboarding-reminders-630');
    await tapKey(t, const ValueKey('onboarding-next'));
    await wait(t, 1200);

    // 2. Today: My God follows the day, rituals card shows what the morning holds.
    await shot(t, 'today-top');
    await t.scrollUntilVisible(find.byKey(const ValueKey('rituals-card')), 250, scrollable: find.byType(Scrollable).first);
    await wait(t, 500);
    await shot(t, 'today-rituals-card');

    // 3. Morning ritual: Sankalpam (spoken on open), then the archana read aloud.
    await tapKey(t, const ValueKey('ritual-morning'));
    await wait(t, 2500);
    await shot(t, 'ritual-sankalpam-for-day-god');
    await wait(t, 5000);
    for (var guard = 0; guard < 10 && find.byKey(const Key('recite-archana')).evaluate().isEmpty; guard++) {
      await tapKey(t, const Key('ritual-next'));
      await wait(t, 1800);
    }
    await shot(t, 'ritual-archana-read-aloud');
    await tapKey(t, const Key('recite-archana'));
    await wait(t, 9000);
    await shot(t, 'ritual-archana-reciting');
    for (var guard = 0; guard < 40 && find.byKey(const Key('recite-archana')).evaluate().isEmpty && find.byKey(const Key('ritual-next')).evaluate().isEmpty; guard++) {
      await wait(t, 1000);
    }
    for (var guard = 0; guard < 10 && find.byKey(const Key('ritual-complete')).evaluate().isEmpty; guard++) {
      await tapKey(t, const Key('ritual-next'));
      await wait(t, 1200);
    }
    await shot(t, 'ritual-complete');
    await t.pageBack();
    await wait(t, 1200);

    // 4. Settings: Your god (Day God default), optional profiles, reminders.
    await t.scrollUntilVisible(find.byIcon(Icons.settings_outlined), -400, scrollable: find.byType(Scrollable).first);
    await wait(t, 400);
    await t.tap(find.byIcon(Icons.settings_outlined).first);
    await wait(t, 1500);
    await shot(t, 'settings-top');
    await t.scrollUntilVisible(find.byKey(const ValueKey('your-god')), 250, scrollable: find.byType(Scrollable).first);
    await shot(t, 'settings-your-god');
    await t.scrollUntilVisible(find.byKey(const ValueKey('family-profiles')), 250, scrollable: find.byType(Scrollable).first);
    await shot(t, 'settings-profiles-reminders');
    await tapKey(t, const ValueKey('add-profile'));
    await shot(t, 'settings-add-profile-optional');
    await t.enterText(find.byKey(const ValueKey('field-name')), 'Lakshmi');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await wait(t, 600);
    await tapKey(t, const ValueKey('profile-save'));
    await shot(t, 'settings-profile-name-only');
    await t.pageBack();
    await wait(t, 1200);

    // 5. Sannidhanam (stand-in sanctum): Watch Mode, short archana, 3x speed.
    PoojaScreen.debugTimeScale = 1 / 3;
    KalpamShell.go(1);
    await wait(t, 1500);
    await shot(t, 'sannidhanam-setup');
    await tapKey(t, const Key('mode-watch'));
    final list = find.descendant(of: find.byType(PoojaSetupBody), matching: find.byType(Scrollable)).first;
    await t.scrollUntilVisible(find.byKey(const Key('pooja-choice-archana5')), 200, scrollable: list);
    await tapKey(t, const Key('pooja-choice-archana5'));
    await t.scrollUntilVisible(find.byKey(const Key('begin-pooja')), 200, scrollable: list);
    await tapKey(t, const Key('begin-pooja'));
    await wait(t, 6000);
    await shot(t, 'sannidhanam-watch-mode');
    await wait(t, 20000);
    await shot(t, 'sannidhanam-archana');
    for (var i = 0; i < 90 && find.byKey(const Key('pooja-done')).evaluate().isEmpty; i++) {
      await wait(t, 1000);
    }
    await shot(t, 'sannidhanam-complete');
  });
}
