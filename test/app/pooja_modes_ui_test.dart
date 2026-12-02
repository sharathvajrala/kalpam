// Build-21 audit R3 / brief item 1 (screen side): the two modes must not
// render identically. Each shows its own badge and its own controls, and
// the switch flips them on the running pooja.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/app/app.dart';
import 'package:kalpam/app/app_state.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/features/sannidhanam/pooja_screen.dart';
import 'package:kalpam/features/sannidhanam/pooja_setup_screen.dart';
import 'package:kalpam/pooja_engine/pooja_session.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final mode in PoojaMode.values) {
    testWidgets('Guruswamy Nitya Pooja in ${mode.name}: its own strip', (t) async {
      t.view.physicalSize = const Size(1170, 2532);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      PoojaScreen.debugTimeScale = 1;
      PoojaScreen.debugUseSensors = false;
      SharedPreferences.setMockInitialValues({
        'onboarded': true, 'lang': 'en', 'deity': 'ayyappa', 'godPinned': true, 'city': 'hyderabad',
      });
      final repo = await t.runAsync(() => PackRepository.load((p) => File(p).readAsString()));
      final state = AppState(repo: repo!, prefs: await SharedPreferences.getInstance(), clock: () => DateTime.parse('2026-11-27T07:30:00+05:30'));
      await t.pumpWidget(KalpamApp(state: state));
      await t.pump(const Duration(milliseconds: 100));
      KalpamShell.go(1);
      await t.pump(const Duration(milliseconds: 100));
      await t.tap(find.byKey(Key('mode-${mode.name}')));
      await t.pump();
      final list = find.descendant(of: find.byType(PoojaSetupBody), matching: find.byType(Scrollable)).first;
      await t.scrollUntilVisible(find.byKey(const Key('pooja-choice-guruswamy_nitya')), 200, scrollable: list);
      await t.runAsync(() => Scrollable.ensureVisible(t.element(find.byKey(const Key('pooja-choice-guruswamy_nitya'))), alignment: 0.5));
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(find.byKey(const Key('pooja-choice-guruswamy_nitya')));
      await t.pump();
      await t.scrollUntilVisible(find.byKey(const Key('begin-pooja')), 200, scrollable: list);
      await t.runAsync(() => Scrollable.ensureVisible(t.element(find.byKey(const Key('begin-pooja'))), alignment: 0.5));
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(find.byKey(const Key('begin-pooja')));
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      final s = PoojaScreen.debugSession.value!;
      expect(s.mode, mode);
      expect(s.guided, mode == PoojaMode.watch, reason: 'the mode decides, not the pooja id');
      expect(find.byKey(Key('mode-badge-${mode.name}')), findsOneWidget);
      expect(find.byKey(Key('gesture-strip-${mode.name}')), findsOneWidget);
      expect(find.byKey(const Key('do-for-me')), mode == PoojaMode.handsOn ? findsOneWidget : findsNothing);
      // The switch re-enters the step under the other mode.
      await t.tap(find.byKey(const Key('switch-mode')));
      await t.pump(const Duration(milliseconds: 100));
      final other = mode == PoojaMode.watch ? PoojaMode.handsOn : PoojaMode.watch;
      expect(find.byKey(Key('mode-badge-${other.name}')), findsOneWidget);
      expect(s.guided, other == PoojaMode.watch);
      await t.tap(find.byKey(const Key('pooja-close')));
      await t.pump(const Duration(milliseconds: 500));
    });
  }
}
