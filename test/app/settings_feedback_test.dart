import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/app/app.dart';
import 'package:kalpam/app/app_state.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/features/settings/feedback_link.dart';
import 'package:kalpam/features/settings/settings_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<AppState> boot(WidgetTester t) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({
      'onboarded': true, 'lang': 'en', 'deity': 'ayyappa', 'godPinned': true, 'city': 'hyderabad',
      'remindMorning': '05:30', 'remindEvening': '18:30',
      'profiles': '[{"id":"p1","name":"Sharath","gotra":"Bharadwaja"}]', 'activeProfile': 'p1',
      'notifPrefs': '{"permissionAsked":true}',
    });
    final repo = await t.runAsync(() => PackRepository.load((p) => File(p).readAsString()));
    final fixed = DateTime.parse('2026-11-27T04:00:00+05:30');
    final state = AppState(repo: repo!, prefs: await SharedPreferences.getInstance(), clock: () => fixed);
    KalpamShell.tabIndex.value = 0;
    return state;
  }

  test('feedback form URL constant points at the hosted Google Form', () {
    expect(
      feedbackFormUrl,
      'https://docs.google.com/forms/d/e/1FAIpQLSd7Y7E44jFQriK8VTModIhnzz_LH8NgLtdxtFuxcjRllVy_ZA/viewform',
    );
  });

  testWidgets('Settings shows a Feedback row in the About card, wired to the form', (t) async {
    final state = await boot(t);
    await t.pumpWidget(KalpamApp(state: state));
    await t.pumpAndSettle();
    final nav = KalpamApp.navigatorKey.currentState!;
    nav.push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
    await t.pumpAndSettle();

    final settingsList = find.descendant(of: find.byType(SettingsScreen), matching: find.byType(Scrollable)).first;
    final tile = find.byKey(const ValueKey('about-feedback'));
    await t.scrollUntilVisible(tile, 300, scrollable: settingsList);
    await t.ensureVisible(tile);
    await t.pumpAndSettle();

    expect(tile, findsOneWidget);
    expect(find.text('Feedback'), findsOneWidget);
    expect(find.text('Tell us what to fix or improve'), findsOneWidget);
    // The row sits in the About card, next to Audio credits.
    expect(
      find.ancestor(of: tile, matching: find.byKey(const ValueKey('about-card'))),
      findsOneWidget,
    );
    // Tapping the row is what opens the form (onTap -> openFeedbackForm).
    expect(t.widget<ListTile>(tile).onTap, isNotNull);
  });
}
