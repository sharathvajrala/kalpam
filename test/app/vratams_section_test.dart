// Build 1.2.0 WS1 — the Satyanarayana reachability fix, audited under
// the NEW standard (founder, 6 Dec 2026): cold start, an ordinary day
// OUTSIDE any season window, and the vratam must be findable and
// startable in at most 2 taps from Today. In 1.1.0 the vratam shipped
// but its only door was the Dec 21–25 flagship card.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/app/app.dart';
import 'package:kalpam/app/app_state.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/features/vratam/vratam_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppState> boot(WidgetTester t, {String at = '2026-12-07T04:00:00+05:30'}) async {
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

void main() {
  testWidgets('cold start OUTSIDE Dec 21–25: Satyanarayana is listed on Today with its next Pournami', (t) async {
    final state = await boot(t); // Mon 7 Dec 2026 — the Mandala hero's day, no Pournami card anywhere
    await t.pumpWidget(KalpamApp(state: state));
    await t.pumpAndSettle();
    // The flagship spot belongs to Ayyappa Mandala today — and the
    // permanent section still lists BOTH vratams.
    await t.scrollUntilVisible(find.byKey(const ValueKey('today-vratams')), 120);
    expect(find.byKey(const ValueKey('today-vratams')), findsOneWidget);
    expect(find.byKey(const ValueKey('vratam-row-satyanarayana')), findsOneWidget);
    expect(find.byKey(const ValueKey('vratam-row-ayyappa_mandala')), findsOneWidget);
    // Satyanarayana leads (the recurring/single-day vratams sort first).
    final satyaY = t.getTopLeft(find.byKey(const ValueKey('vratam-row-satyanarayana'))).dy;
    final mandalaY = t.getTopLeft(find.byKey(const ValueKey('vratam-row-ayyappa_mandala'))).dy;
    expect(satyaY < mandalaY, isTrue);
    // Its next occasion comes from the app's own panchangam: compute the
    // first day from today whose panchangam touches Pournami (tithi 15)
    // and require the row to show exactly that date.
    var d = state.today;
    DateTime? next;
    for (var i = 0; i < 40 && next == null; i++) {
      if (state.panchangFor(d).tithisInDay.contains(15)) {
        next = d;
      } else {
        d = d.add(const Duration(days: 1));
      }
    }
    expect(next, isNotNull);
    expect(next!.isAfter(DateTime.utc(2026, 12, 20)) && next.isBefore(DateTime.utc(2026, 12, 26)), isTrue,
        reason: 'the panchangam\'s next Pournami sits in the flagship window, peaking 24 Dec');
    expect(find.textContaining('Next Pournami · ${next.day} Dec ${next.year}'), findsOneWidget);
  });

  testWidgets('startable in 2 taps: row tap opens the join sheet, joining lands on the vratam tracker', (t) async {
    final state = await boot(t);
    await t.pumpWidget(KalpamApp(state: state));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const ValueKey('vratam-row-satyanarayana')), 120);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('vratam-row-satyanarayana'))); // tap 1
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('join-begin')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('join-begin')), findsOneWidget, reason: 'the join sheet is the same door the season card opens');
    await t.tap(find.byKey(const Key('join-begin'))); // tap 2
    await t.pumpAndSettle();
    expect(find.byType(VratamScreen), findsOneWidget);
    expect(state.deekshas['satyanarayana'], isNotNull);
    expect(state.deekshas['satyanarayana']!.totalDays, 1);
    expect(find.byKey(const ValueKey('vratam-tracker')), findsOneWidget, reason: 'joined: the tracker is live — the vratam has been started');
  });

  testWidgets('the Mandala row keeps its join flow from the same section', (t) async {
    final state = await boot(t);
    await t.pumpWidget(KalpamApp(state: state));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const ValueKey('vratam-row-ayyappa_mandala')), 120);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('vratam-row-ayyappa_mandala')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('join-begin')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('join-begin')), findsOneWidget);
    await t.tap(find.byKey(const Key('join-begin')));
    await t.pumpAndSettle();
    expect(find.byType(VratamScreen), findsOneWidget);
    expect(state.deekshas['ayyappa_mandala'], isNotNull);
  });

  testWidgets('inside the Pournami window the section still lists both vratams (the card keeps its spot)', (t) async {
    final state = await boot(t, at: '2026-12-24T04:00:00+05:30'); // Pournami day itself
    await t.pumpWidget(KalpamApp(state: state));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const ValueKey('today-vratams')), 120);
    expect(find.byKey(const ValueKey('vratam-row-satyanarayana')), findsOneWidget);
    expect(find.textContaining('Pournami today'), findsOneWidget);
  });
}
