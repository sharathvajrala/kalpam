// Build-21 audit N10 / brief item 8: the Sannidhanam greeting is never
// another god's.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/app/app.dart';
import 'package:kalpam/app/app_state.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<AppState> app(WidgetTester t, String deity) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({'onboarded': true, 'lang': 'en', 'deity': deity, 'godPinned': true, 'city': 'hyderabad'});
    final repo = await t.runAsync(() => PackRepository.load((p) => File(p).readAsString()));
    return AppState(repo: repo!, prefs: await SharedPreferences.getInstance(), clock: () => DateTime.parse('2026-11-27T07:30:00+05:30'));
  }

  testWidgets('Durga devotee: Durga\'s own greeting, not Ayyappa\'s', (t) async {
    final s = await app(t, 'durga');
    KalpamShell.tabIndex.value = 1;
    await t.pumpWidget(KalpamApp(state: s));
    await t.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const ValueKey('sannidhanam-greeting-durga')), findsOneWidget);
    expect(find.text(s.repo.deities['durga']!.greeting.of('en')), findsOneWidget);
    expect(find.text(s.repo.deities['ayyappa']!.greeting.of('en')), findsNothing);
  });

  testWidgets('Murugan devotee: his own greeting now that his plate has landed', (t) async {
    // Was 'a neutral welcome until his plate lands' (build-21 N10); his
    // plate landed 2 Dec 2026, so like every other god he is greeted with
    // his own words.
    final s = await app(t, 'subrahmanya');
    KalpamShell.tabIndex.value = 1;
    await t.pumpWidget(KalpamApp(state: s));
    await t.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const ValueKey('sannidhanam-greeting-subrahmanya')), findsOneWidget);
    expect(find.text(s.repo.deities['subrahmanya']!.greeting.of('en')), findsOneWidget);
    expect(find.text(s.repo.deities['ayyappa']!.greeting.of('en')), findsNothing);
  });

  testWidgets('Ayyappa devotee: his own greeting', (t) async {
    final s = await app(t, 'ayyappa');
    KalpamShell.tabIndex.value = 1;
    await t.pumpWidget(KalpamApp(state: s));
    await t.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const ValueKey('sannidhanam-greeting-ayyappa')), findsOneWidget);
  });
}
