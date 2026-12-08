// Build 28 Phase 2b: the Satyanarayana Vratam screen end to end — join
// the one-day vratam, read the katha, and begin the pooja from the
// Vidhanam tab. The Begin button is the sanctum-host proof: Satyanarayana
// has no registry deity pack, so without the pack's own host the tab could
// only offer "join first" forever.
// Build 1.2.0: the founder's section order — Samagri, Vidhanam, Katha,
// Udyapanam, Tracker — and the screen opens on Samagri, not the Tracker.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/app/app.dart';
import 'package:kalpam/app/app_state.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/features/sannidhanam/pooja_screen.dart';
import 'package:kalpam/features/vratam/vratam_screen.dart';
import 'package:kalpam/pooja_engine/pooja_session.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<AppState> boot(WidgetTester t) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({
      'onboarded': true, 'lang': 'en', 'deity': 'ayyappa', 'godPinned': true, 'city': 'hyderabad',
      'profiles': '[{"id":"p1","name":"Sharath","gotra":"Bharadwaja"}]', 'activeProfile': 'p1',
      'notifPrefs': '{"permissionAsked":true}',
    });
    final repo = await t.runAsync(() => PackRepository.load((p) => File(p).readAsString()));
    final state = AppState(repo: repo!, prefs: await SharedPreferences.getInstance(), clock: () => DateTime.parse('2026-12-06T06:30:00+05:30'));
    KalpamShell.tabIndex.value = 0;
    return state;
  }

  testWidgets('Satyanarayana: join, katha, and Begin opens his own sanctum in Darshan only', (t) async {
    PoojaScreen.debugUseSensors = false;
    final state = await boot(t);
    await t.pumpWidget(KalpamApp(state: state));
    await t.pumpAndSettle();
    final nav = Navigator.of(t.element(find.byType(Scaffold).first));
    nav.push(MaterialPageRoute(builder: (_) => const VratamScreen(vratamId: 'satyanarayana')));
    await t.pumpAndSettle();
    expect(find.byType(VratamScreen), findsOneWidget);
    // The founder's order, and Samagri is where the screen opens.
    expect(VratamScreen.tabs, [VratamTab.samagri, VratamTab.vidhanam, VratamTab.katha, VratamTab.udyapanam, VratamTab.tracker]);
    expect(find.byKey(const ValueKey('samagri-samagri-kalasham')), findsOneWidget, reason: 'the screen opens on Samagri (1.2.0), not the Tracker');
    // The Tracker is still there — last — carrying the join door.
    await t.ensureVisible(find.byKey(const ValueKey('vratam-tab-tracker')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('vratam-tab-tracker')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('vratam-not-joined')), findsOneWidget);

    // Join the one-day vratam.
    await t.tap(find.byKey(const ValueKey('vratam-start')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('join-begin')));
    await t.tap(find.byKey(const Key('join-begin')));
    await t.pumpAndSettle();
    expect(state.deekshas['satyanarayana'], isNotNull);
    expect(state.deekshas['satyanarayana']!.totalDays, 1);
    expect(find.byKey(const ValueKey('vratam-tracker')), findsOneWidget);

    // Katha: all five chapters, the first marked for today, text only
    // until the recordings land (D-A: no fake play button).
    await t.tap(find.byKey(const ValueKey('vratam-tab-katha')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('katha-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('katha-today')), findsOneWidget, reason: 'chapter 1 is today\'s katha on the one-day vratam');
    final kathaList = find.descendant(of: find.byType(TabBarView), matching: find.byType(Scrollable)).first;
    for (var n = 2; n <= 5; n++) {
      await t.scrollUntilVisible(find.byKey(ValueKey('katha-$n')), 300, scrollable: kathaList);
      await t.pumpAndSettle();
      expect(find.byKey(ValueKey('katha-$n')), findsOneWidget, reason: 'chapter $n');
    }
    expect(find.byIcon(Icons.play_arrow), findsNothing);

    // Samagri: the vratam's own checklist.
    await t.ensureVisible(find.byKey(const ValueKey('vratam-tab-samagri')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('vratam-tab-samagri')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('samagri-samagri-kalasham')));
    await t.pumpAndSettle();
    expect(state.checklist('satyanarayana:samagri'), contains('kalasham'));

    // Udyapanam: the conclusion tab — the closing steps of the vidhi
    // and the door back to the Vidhanam.
    await t.ensureVisible(find.byKey(const ValueKey('vratam-tab-udyapanam')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('vratam-tab-udyapanam')));
    await t.pumpAndSettle();
    for (var i = 0; i < 10 && find.byKey(const ValueKey('udyapanam-go-vidhanam')).evaluate().isEmpty; i++) {
      await t.drag(find.byType(ListView), const Offset(0, -600));
      await t.pumpAndSettle();
    }
    expect(find.byKey(const ValueKey('udyapanam-go-vidhanam')), findsOneWidget, reason: 'the conclusion points at the Vidhanam');
    await t.ensureVisible(find.byKey(const ValueKey('udyapanam-go-vidhanam')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('udyapanam-go-vidhanam')));
    await t.pumpAndSettle();
    // Vidhanam: the full vidhi outline and a REAL Begin (the host).
    // The Begin button sits below the 77-step outline; drag the list
    // until it is built (an explicit scrollable finder would catch the
    // TabBarView's own horizontal pager instead of this list).
    for (var i = 0; i < 15 && find.byKey(const ValueKey('vidhanam-begin')).evaluate().isEmpty; i++) {
      await t.drag(find.byType(ListView), const Offset(0, -2200));
      await t.pumpAndSettle();
    }
    expect(find.byKey(const ValueKey('vidhanam-begin')), findsOneWidget,
        reason: 'the pack sanctum host makes Begin possible without a registry deity');
    expect(find.byKey(const ValueKey('vidhanam-join-first')), findsNothing);
    await t.ensureVisible(find.byKey(const ValueKey('vidhanam-begin')));
    await t.tap(find.byKey(const ValueKey('vidhanam-begin')));
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    final s = PoojaScreen.debugSession.value!;
    expect(s.vidhanam.id, 'satyanarayana:udyapanam');
    expect(s.vidhanam.isVratam, isTrue);
    expect(s.vidhanam.steps.length, 77);
    expect(s.mode, PoojaMode.watch, reason: 'vratams are Darshan only');
    expect(s.modeLocked, isTrue);
    expect(s.deity.id, 'satyanarayana');
    expect(s.deity.sceneId, 'sanctum_satyanarayana', reason: 'his own sanctum and plate, not another god\'s');
    expect(find.byKey(const Key('switch-mode')), findsNothing);
    await t.tap(find.byKey(const Key('pooja-close')));
    await t.pump(const Duration(milliseconds: 500));
  });
}
