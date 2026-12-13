// Build-21 audit N1 / brief item 5: the flagship vratam screens are real
// (Tracker, Katha, Samagri, Udyapanam), and no main tab is a construction page.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/app/app.dart';
import 'package:kalpam/app/app_state.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/features/common/pending_screen.dart';
import 'package:kalpam/features/sannidhanam/pooja_screen.dart';
import 'package:kalpam/features/vratam/vratam_screen.dart';
import 'package:kalpam/pooja_engine/pooja_session.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<AppState> boot(WidgetTester t, {String at = '2026-11-27T04:00:00+05:30'}) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({
      'onboarded': true, 'lang': 'en', 'deity': 'ayyappa', 'godPinned': true, 'city': 'hyderabad',
      'profiles': '[{"id":"p1","name":"Sharath","gotra":"Bharadwaja"}]', 'activeProfile': 'p1',
      'notifPrefs': '{"permissionAsked":true}',
    });
    final repo = await t.runAsync(() => PackRepository.load((p) => File(p).readAsString()));
    final state = AppState(repo: repo!, prefs: await SharedPreferences.getInstance(), clock: () => DateTime.parse(at));
    KalpamShell.tabIndex.value = 0;
    return state;
  }

  testWidgets('hero Join opens a REAL tracker: day ring, checklists that persist, Sankalpam, no construction page', (t) async {
    final state = await boot(t);
    await t.pumpWidget(KalpamApp(state: state));
    await t.pumpAndSettle();
    await t.drag(find.byType(Scrollable).first, const Offset(0, -150));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('hero-join')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('join-begin')));
    await t.tap(find.byKey(const Key('join-begin')));
    await t.pumpAndSettle();

    expect(find.byType(VratamScreen), findsOneWidget);
    expect(find.byType(PendingScreen), findsNothing, reason: 'no "Screen group 3 — in review queue" stub');
    expect(find.textContaining('in review queue'), findsNothing);
    expect(find.byKey(const ValueKey('vratam-tracker')), findsOneWidget);
    expect(find.text('Day 1 of 41'), findsOneWidget);
    expect(find.text('40 days left'), findsOneWidget);
    // Morning checklist from the pack; a tick is saved on the deeksha record.
    final wake = find.byKey(const ValueKey('check-m:wake'));
    await t.ensureVisible(wake);
    await t.tap(wake);
    await t.pumpAndSettle();
    expect(state.deekshas['ayyappa_mandala']!.checksOn(state.today), contains('m:wake'));
    await t.scrollUntilVisible(find.byKey(const ValueKey('vratam-sankalpam')), 300,
        scrollable: find.descendant(of: find.byType(VratamScreen), matching: find.byType(Scrollable)).first);
    expect(find.textContaining('Sharath'), findsWidgets, reason: 'the Sankalpam names the devotee');

    // Katha: chapters from the pack, today's marked, text only (no fake play).
    await t.tap(find.byKey(const ValueKey('vratam-tab-katha')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('katha-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('katha-today')), findsOneWidget);
    expect(find.text('The child of Pampa'), findsOneWidget);
    expect(find.byIcon(Icons.play_arrow), findsNothing);

    // Samagri: a checklist that remembers.
    await t.ensureVisible(find.byKey(const ValueKey('vratam-tab-samagri')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('vratam-tab-samagri')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const ValueKey('samagri-samagri-mala')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('samagri-samagri-mala')));
    await t.pumpAndSettle();
    expect(state.checklist('ayyappa_mandala:samagri'), contains('mala'));
    expect(find.textContaining('1/'), findsWidgets);

    // Udyapanam: the conclusion tab carries the closing steps.
    await t.ensureVisible(find.byKey(const ValueKey('vratam-tab-udyapanam')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('vratam-tab-udyapanam')));
    await t.pumpAndSettle();
    expect(find.text('Udyapana Sankalpam'), findsOneWidget);
    // Vidhanam: the pooja itself, with a real Begin. Since build 1.2.5
    // the tab lists the 12-step daily Archana, so the Begin sits below
    // the fold — drag the outline until the lazy list builds it.
    await t.ensureVisible(find.byKey(const ValueKey('vratam-tab-vidhanam')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('vratam-tab-vidhanam')));
    await t.pumpAndSettle();
    final outline = find.ancestor(of: find.text('Moola Mantram'), matching: find.byType(ListView));
    for (var i = 0; i < 15 && find.byKey(const ValueKey('vidhanam-begin')).evaluate().isEmpty; i++) {
      await t.drag(outline, const Offset(0, -400));
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(find.byKey(const ValueKey('vidhanam-begin')), findsOneWidget);
  });

  testWidgets('Pournami morning: the Satyanarayana season card is the hero and Join reaches its tracker', (t) async {
    final state = await boot(t, at: '2026-12-24T04:00:00+05:30');
    await t.pumpWidget(KalpamApp(state: state));
    await t.pumpAndSettle();
    final hero = find.byKey(const ValueKey('flagship-hero'));
    expect(hero, findsOneWidget);
    expect(find.descendant(of: hero, matching: find.text('Satyanarayana Vratam')), findsOneWidget);
    await t.drag(find.byType(Scrollable).first, const Offset(0, -150));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('hero-join')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('join-begin')));
    await t.tap(find.byKey(const Key('join-begin')));
    await t.pumpAndSettle();
    expect(find.byType(VratamScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('vratam-tracker')), findsOneWidget);
    expect(state.deekshas['satyanarayana'], isNotNull);
    expect(state.deekshas['satyanarayana']!.totalDays, 1);
    expect(state.deekshas['ayyappa_mandala'], isNull, reason: 'the Pournami card joins Satyanarayana, not Mandala');
  });

  testWidgets('Vratam Vidhanam runs Darshan-only: Watch badge, no mode switch, no do-it-for-me (founder rule, 5 Dec 2026)', (t) async {
    PoojaScreen.debugUseSensors = false;
    final state = await boot(t);
    await t.pumpWidget(KalpamApp(state: state));
    await t.pumpAndSettle();
    await t.drag(find.byType(Scrollable).first, const Offset(0, -150));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('hero-join')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('join-begin')));
    await t.tap(find.byKey(const Key('join-begin')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const ValueKey('vratam-tab-vidhanam')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('vratam-tab-vidhanam')));
    await t.pumpAndSettle();
    // Build 1.2.5: the Begin sits below the 12-step Archana outline —
    // drag until the lazy list builds it.
    final outline = find.ancestor(of: find.text('Moola Mantram'), matching: find.byType(ListView));
    for (var i = 0; i < 15 && find.byKey(const ValueKey('vidhanam-begin')).evaluate().isEmpty; i++) {
      await t.drag(outline, const Offset(0, -400));
      await t.pump(const Duration(milliseconds: 200));
    }
    await t.ensureVisible(find.byKey(const ValueKey('vidhanam-begin')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('vidhanam-begin')));
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    final s = PoojaScreen.debugSession.value!;
    expect(s.vidhanam.isVratam, isTrue, reason: 'the launched vidhanam is a vratam flow');
    expect(s.mode, PoojaMode.watch, reason: 'a vratam has no Hands-on variant');
    expect(s.modeLocked, isTrue);
    expect(find.byKey(const Key('mode-badge-watch')), findsOneWidget);
    expect(find.byKey(const Key('switch-mode')), findsNothing, reason: 'no mode switch is offered in a vratam');
    expect(find.byKey(const Key('do-for-me')), findsNothing, reason: 'nothing waits for the devotee in Darshan');
    await t.tap(find.byKey(const Key('pooja-close')));
    await t.pump(const Duration(milliseconds: 500));
  });

  testWidgets('five tabs since 1.1.1: Temples is the fifth, Grantham has no tab, Groups stays hidden', (t) async {
    final state = await boot(t);
    await t.pumpWidget(KalpamApp(state: state));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('tab-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('tab-3')), findsOneWidget);
    expect(find.byKey(const ValueKey('tab-4')), findsOneWidget);
    expect(find.byKey(const ValueKey('tab-5')), findsNothing, reason: 'there is no sixth tab anymore');
    expect(find.text('Groups'), findsNothing);
    expect(find.text('Events'), findsOneWidget);
    expect(find.text('Temples'), findsOneWidget);
    expect(find.text('Grantham'), findsNothing, reason: 'Grantham moved inside Bhajans — no tab label');
  });
}
