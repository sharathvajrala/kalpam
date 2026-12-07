import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/app/app.dart';
import 'package:kalpam/app/app_state.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppState> makeState(Map<String, Object> prefs) async {
  SharedPreferences.setMockInitialValues(prefs);
  final repo = await PackRepository.load((p) => File(p).readAsString());
  final fixed = DateTime.parse('2026-11-27T07:30:00+05:30');
  return AppState(repo: repo, prefs: await SharedPreferences.getInstance(), clock: () => fixed);
}

void main() {
  testWidgets('onboarding defaults: Day God kept, name/gotram skipped -> generic Sankalpam', (t) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final state = await t.runAsync(() => makeState({}));
    await t.pumpWidget(KalpamApp(state: state!));
    await t.pumpAndSettle();
    await t.tap(find.text('English'));
    await t.pumpAndSettle();
    // God step: Day God is already selected; Next keeps it.
    expect(state.dayGodMode, isTrue);
    expect(find.byKey(const ValueKey('pick-day-god')), findsOneWidget);
    expect(find.text('Choose my god instead'), findsOneWidget);
    final next = find.byKey(const ValueKey('onboarding-next'));
    await t.tap(next);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('city-vijayawada')));
    await t.pumpAndSettle();
    // Name + gotram are optional: Next is enabled and Skip is offered.
    expect(t.widget<FilledButton>(next).onPressed, isNotNull);
    await t.tap(find.byKey(const ValueKey('onboarding-skip')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('remind-morning')), findsOneWidget);
    expect(find.text('6:30 AM'), findsOneWidget);
    expect(find.text('6:30 PM'), findsOneWidget);
    await t.tap(find.text('Begin'));
    await t.pumpAndSettle();
    expect(state.onboarded, isTrue);
    expect(state.profiles, isEmpty);
    expect(state.dayGodMode, isTrue);
    // Friday 27 Nov 2026: Lakshmi leads.
    expect(state.deity.id, 'lakshmi');
    final sk = state.sankalpam(deity: state.deity, vratam: null).full;
    expect(sk, contains('I, your devotee,'));
    expect(sk, contains('Mahalakshmi'));
    expect(sk, isNot(contains(' ,')));
    expect(state.morningReminder.hhmm, '06:30');
    expect(state.eveningReminder.hhmm, '18:30');
    expect(find.byKey(const ValueKey('flagship-hero')), findsOneWidget);
  });

  testWidgets('onboarding: choose my god instead, with name and gotram', (t) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final state = await t.runAsync(() => makeState({}));
    await t.pumpWidget(KalpamApp(state: state!));
    await t.pumpAndSettle();
    await t.tap(find.text('English'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const ValueKey('god-ayyappa')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('god-ayyappa')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('city-vijayawada')));
    await t.pumpAndSettle();
    expect(state.cityId, 'vijayawada');
    await t.enterText(find.byKey(const ValueKey('field-name')), 'Sharath');
    await t.enterText(find.byKey(const ValueKey('field-gotra')), 'Bharadwaja');
    await t.pump();
    expect(find.byKey(const ValueKey('onboarding-skip')), findsNothing);
    await t.tap(find.byKey(const ValueKey('onboarding-next')));
    await t.pumpAndSettle();
    await t.tap(find.text('Begin'));
    await t.pumpAndSettle();
    expect(state.devoteeName, 'Sharath');
    expect(state.gotra, 'Bharadwaja');
    expect(state.dayGodMode, isFalse);
    expect(state.deity.id, 'ayyappa');
    expect(find.textContaining('48 days to Makara Jyothi'), findsOneWidget);
    // The permanent Vratams section (1.2.0) sits between the flagship card
    // and My God, so My God is one scroll down the Today list now (and the
    // flagship card unbuilds once scrolled away — assert it first).
    await t.scrollUntilVisible(find.byKey(const ValueKey('my-god')), 200);
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('my-god'), skipOffstage: false), findsOneWidget);
    await t.scrollUntilVisible(find.byKey(const ValueKey('panchang-strip')), 300);
    expect(find.byKey(const ValueKey('panchang-strip')), findsOneWidget);
  });

  test('a god saved before the pin flag existed falls back to Day God', () async {
    final s = await makeState({'onboarded': true, 'deity': 'ayyappa', 'city': 'hyderabad'});
    expect(s.dayGodMode, isTrue);
    final pinned = await makeState({'onboarded': true, 'deity': 'ayyappa', 'godPinned': true, 'city': 'hyderabad'});
    expect(pinned.deity.id, 'ayyappa');
  });

  test('Sankalpam without name or gotram never leaves a blank (te and en)', () async {
    final s = await makeState({'onboarded': true, 'city': 'hyderabad', 'lang': 'te'});
    final te = s.sankalpam(deity: s.deity, vratam: null).lines;
    expect(te, contains('భక్తుడనైన నేను,'));
    expect(te.every((l) => l.trim().isNotEmpty && !l.contains('  ') && !l.startsWith(',')), isTrue);
    await s.saveFamilyProfile(name: '', gotra: 'Kashyapa');
    expect(s.sankalpam(deity: s.deity, vratam: null).full, contains('Kashyapa గోత్రోద్భవుడనైన'));
    await s.setLang('en');
    expect(s.sankalpam(deity: s.deity, vratam: null).full, contains('I, your devotee of Kashyapa gotra,'));
  });

  testWidgets('no city set: Hyderabad fallback and a Set-your-city prompt', (t) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final state = await t.runAsync(() => makeState({'onboarded': true, 'lang': 'en', 'gpsLat': 17.0, 'gpsLon': 78.0}));
    await t.pumpWidget(KalpamApp(state: state!));
    await t.pumpAndSettle();
    expect(state.city.id, 'hyderabad');
    expect(find.text('Set your city'), findsOneWidget);
    expect(find.text('Subhodayam'), findsOneWidget);
    final prefs = await t.runAsync(SharedPreferences.getInstance);
    expect(prefs!.containsKey('gpsLat'), isFalse, reason: 'coordinates are never kept');
  });

  test('family profiles switch whose Sankalpam is spoken', () async {
    final state = await makeState({'onboarded': true, 'lang': 'te', 'city': 'tirupati'});
    final a = await state.saveFamilyProfile(name: 'శరత్', gotra: 'భారద్వాజ');
    final b = await state.saveFamilyProfile(name: 'లక్ష్మి', gotra: 'కాశ్యప', janmaNakshatra: 4);
    expect(state.activeProfile!.id, a);
    String spoken() => state.sankalpam(deity: state.deity, vratam: null).full;
    expect(spoken(), contains('శరత్'));
    await state.switchProfile(b);
    expect(spoken(), contains('లక్ష్మి'));
    expect(spoken(), contains('కాశ్యప గోత్రస్య'));
    expect(spoken(), contains('తిరుపతి'));
    await state.removeFamilyProfile(b);
    expect(state.activeProfile!.id, a);
    await state.removeFamilyProfile(a);
    expect(state.profiles, hasLength(1), reason: 'one profile always remains');
  });

  test('export contains only the approved fields; delete-all wipes everything', () async {
    final state = await makeState({'onboarded': true, 'lang': 'en', 'city': 'chennai'});
    await state.saveFamilyProfile(name: 'Sharath', gotra: 'Bharadwaja', janmaNakshatra: 5);
    await state.startDeeksha('ayyappa_mandala', DateTime.utc(2026, 11, 16), 41);
    final json = state.exportAll();
    expect(json, contains('"Chennai"'));
    expect(json, contains('Bharadwaja'));
    expect(json, contains('ayyappa_mandala'));
    for (final banned in ['lat', 'lon', 'phone', 'email', 'dob', 'contacts']) {
      expect(json.toLowerCase(), isNot(contains('"$banned')), reason: banned);
    }
    await state.deleteAll();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), isEmpty);
    expect(state.onboarded, isFalse);
    expect(state.profiles, isEmpty);
    expect(state.deekshas, isEmpty);
    expect(state.hasCity, isFalse);
  });
}
