// Build 1.2.0 WS2: Padi Pooja is enterable from the Ayyappa sanctum
// (and from the Grantham library), opens its own scene screen with both
// modes offered, and its flow starts. The full clip sequence is proven
// in test/pooja_engine/padi_flow_test.dart.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/app/app.dart';
import 'package:kalpam/app/app_state.dart';
import 'package:kalpam/core/audio/kalpam_audio.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/features/padi/padi_pooja_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/audio/fakes.dart';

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
  final state = AppState(repo: repo!, prefs: await SharedPreferences.getInstance(), clock: () => DateTime.parse('2026-12-07T04:00:00+05:30'));
  return state;
}

void main() {
  setUp(() {
    debugRecordingPlayer = () => FakeTrack(const Duration(milliseconds: 30));
  });
  tearDown(() => debugRecordingPlayer = null);

  testWidgets('enterable from the Ayyappa sanctum setup, with both modes and the flow running', (t) async {
    final state = await boot(t);
    KalpamShell.tabIndex.value = 1; // Sannidhanam
    await t.pumpWidget(KalpamApp(state: state));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('pooja-choice-padi')), 160);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('pooja-choice-padi')), findsOneWidget);
    await t.tap(find.byKey(const Key('pooja-choice-padi')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byType(PadiPoojaScreen), findsOneWidget);
    expect(find.text('Padi Pooja'), findsWidgets);
    // Both modes are offered (Padi keeps Hands-on — no Darshan lock).
    expect(find.text('Hands-on Pooja'), findsOneWidget);
    expect(find.text('Watch Mode'), findsOneWidget);
    final flow = PadiPoojaScreen.debugFlow.value;
    expect(flow, isNotNull);
    expect(flow!.handsOn, isTrue);
    // The flow is running: give the (faked) audio real time to advance it
    // out of the opening phase.
    for (var i = 0; i < 20 && flow.phase.name == 'opening'; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await t.pump();
    }
    expect(flow.phase.name, isNot('opening'), reason: 'clips are bound and playing');
    await t.tap(find.byKey(const Key('padi-close')));
    await t.pumpAndSettle();
    expect(find.byType(PadiPoojaScreen), findsNothing);
  });

  testWidgets('enterable from the Grantham library too', (t) async {
    final state = await boot(t);
    KalpamShell.tabIndex.value = 2; // Bhajans — Grantham lives inside it since 1.1.1
    await t.pumpWidget(KalpamApp(state: state));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('bhajans-grantham-entry')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('grantham-padi-pooja')), 160);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('grantham-padi-pooja')), findsOneWidget);
    await t.tap(find.byKey(const Key('grantham-padi-pooja')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byType(PadiPoojaScreen), findsOneWidget);
    await t.tap(find.byKey(const Key('padi-close')));
    await t.pumpAndSettle();
    expect(find.byType(PadiPoojaScreen), findsNothing);
  });
}
