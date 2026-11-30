// iOS run 6 (30 Nov 2026): a RenderFlex overflowed by 17 px on a 402-pt
// iPhone in Telugu. The pooja screens must fit a narrow phone in both modes.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/app/app.dart';
import 'package:kalpam/app/app_state.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/features/sannidhanam/pooja_screen.dart';
import 'package:kalpam/features/sannidhanam/pooja_setup_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final mode in ['mode-handsOn', 'mode-watch']) {
    for (final choice in ['archana5', 'guruswamy_nitya']) {
      testWidgets('Ayyappa $choice ($mode) fits a 402-pt phone in Telugu', (t) async {
        t.view.physicalSize = const Size(1206, 2622);
        t.view.devicePixelRatio = 3;
        addTearDown(t.view.reset);
        PoojaScreen.debugTimeScale = 0.002;
        PoojaScreen.debugUseSensors = false;
        SharedPreferences.setMockInitialValues({
          'onboarded': true, 'lang': 'te', 'deity': 'ayyappa', 'godPinned': true, 'city': 'hyderabad',
          'profiles': '[{"id":"p1","name":"Rama","gotra":"Bharadwaja"}]', 'activeProfile': 'p1',
        });
        final repo = await t.runAsync(() => PackRepository.load((p) => File(p).readAsString()));
        final state = AppState(repo: repo!, prefs: await SharedPreferences.getInstance(), clock: () => DateTime.parse('2026-12-01T06:35:00+05:30'));
        await t.pumpWidget(KalpamApp(state: state));
        await t.pump(const Duration(milliseconds: 100));
        KalpamShell.go(1);
        await t.pump(const Duration(milliseconds: 100));
        final list = find.descendant(of: find.byType(PoojaSetupBody), matching: find.byType(Scrollable)).first;
        await t.tap(find.byKey(Key(mode)));
        await t.pump();
        await t.scrollUntilVisible(find.byKey(Key('pooja-choice-$choice')), 200, scrollable: list);
        await t.tap(find.byKey(Key('pooja-choice-$choice')));
        await t.pump();
        await t.scrollUntilVisible(find.byKey(const Key('begin-pooja')), 200, scrollable: list);
        await t.tap(find.byKey(const Key('begin-pooja')));
        for (var i = 0; i < 300; i++) {
          await t.pump(const Duration(milliseconds: 50));
          expect(t.takeException(), isNull, reason: 'frame $i');
        }
        PoojaScreen.debugSession.value?.stop();
        await t.pump(const Duration(milliseconds: 100));
      });
    }
  }

  for (final day in ['2026-11-30', '2026-12-01']) {
    testWidgets('Today and the morning ritual fit a 402-pt phone in Telugu ($day)', (t) async {
      t.view.physicalSize = const Size(1206, 2622);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      SharedPreferences.setMockInitialValues({
        'onboarded': true, 'lang': 'te', 'city': 'hyderabad', 'archanaFormLast': 'short',
        if (day == '2026-12-01') ...{'deity': 'ayyappa', 'godPinned': true},
        'profiles': '[{"id":"p1","name":"Rama","gotra":"Bharadwaja"}]', 'activeProfile': 'p1',
      });
      final repo = await t.runAsync(() => PackRepository.load((p) => File(p).readAsString()));
      final state = AppState(repo: repo!, prefs: await SharedPreferences.getInstance(), clock: () => DateTime.parse('${day}T06:35:00+05:30'));
      KalpamShell.tabIndex.value = 0;
      await t.pumpWidget(KalpamApp(state: state));
      await t.pump(const Duration(milliseconds: 300));
      for (var i = 0; i < 25; i++) {
        await t.drag(find.byType(Scrollable).first, const Offset(0, -300));
        await t.pump(const Duration(milliseconds: 200));
        expect(t.takeException(), isNull, reason: 'Today, scroll $i');
      }
      for (var i = 0; i < 25; i++) {
        await t.drag(find.byType(Scrollable).first, const Offset(0, 300));
        await t.pump(const Duration(milliseconds: 100));
      }
      final m = find.byKey(const ValueKey('ritual-morning'));
      await t.scrollUntilVisible(m, 250, scrollable: find.byType(Scrollable).first);
      await t.tap(m);
      for (var i = 0; i < 100; i++) {
        await t.pump(const Duration(milliseconds: 100));
        expect(t.takeException(), isNull, reason: 'ritual frame $i');
      }
    });
  }
}
