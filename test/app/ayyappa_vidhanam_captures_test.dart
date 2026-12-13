// Build 1.2.5 verification captures (small phone, 375×667 @2x): the
// Ayyappa Mandala Deeksha's Vidhanam tab (the everyday Archana as the
// daily routine), its Udyapanam tab (the 3 closing steps with their own
// Begin), and the Archana sanctum opened from the Vidhanam tab. The
// founder's phone is the judge of feel, never the first finder of
// facts — these frames are read by the builder before the build is
// reported. Written to captures/1.2.5/.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/app/app.dart';
import 'package:kalpam/app/app_state.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/features/sannidhanam/pooja_screen.dart';
import 'package:kalpam/features/vratam/vratam_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _shot(WidgetTester t, GlobalKey key, String name) async {
  await t.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2.0);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('captures/1.2.5')..createSync(recursive: true);
    File('${dir.path}/$name').writeAsBytesSync(bytes!.buffer.asUint8List());
    expect(File('${dir.path}/$name').lengthSync(), greaterThan(10000), reason: '$name is a real frame, not a blank');
  });
}

Future<void> _pumpN(WidgetTester t, [int n = 8]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 120));
  }
}

void main() {
  testWidgets('small-screen captures: Mandala Vidhanam tab, Udyapanam tab, Archana from Vidhanam', (t) async {
    t.view.physicalSize = const Size(750, 1334);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    PoojaScreen.debugUseSensors = false;
    SharedPreferences.setMockInitialValues({
      'onboarded': true, 'lang': 'en', 'deity': 'ayyappa', 'godPinned': true, 'city': 'hyderabad',
      'profiles': '[{"id":"p1","name":"Sharath","gotra":"Bharadwaja"}]', 'activeProfile': 'p1',
      'notifPrefs': '{"permissionAsked":true}',
    });
    final repo = await t.runAsync(() => PackRepository.load((p) => File(p).readAsString()));
    final state = AppState(repo: repo!, prefs: await SharedPreferences.getInstance(), clock: () => DateTime.parse('2026-12-13T04:00:00+05:30'));
    final capKey = GlobalKey();
    KalpamShell.tabIndex.value = 0;
    await t.pumpWidget(RepaintBoundary(key: capKey, child: KalpamApp(state: state)));
    await _pumpN(t);

    // Join the Mandala Deeksha from the Today hero.
    await t.scrollUntilVisible(find.byKey(const ValueKey('hero-join')), 200, scrollable: find.byType(Scrollable).first);
    await _pumpN(t, 3);
    await t.tap(find.byKey(const ValueKey('hero-join')));
    await _pumpN(t);
    await t.ensureVisible(find.byKey(const Key('join-begin')));
    await _pumpN(t, 3);
    await t.tap(find.byKey(const Key('join-begin')));
    await _pumpN(t);
    expect(find.byType(VratamScreen), findsOneWidget);

    // Vidhanam tab: the daily Archana outline. (The scrollable tab bar
    // needs the tab scrolled into view before the tap lands at this
    // width — the vratam_screens_test pattern.)
    await t.ensureVisible(find.byKey(const ValueKey('vratam-tab-vidhanam')));
    await _pumpN(t, 3);
    await t.tap(find.byKey(const ValueKey('vratam-tab-vidhanam')));
    await _pumpN(t);
    expect(find.text('Moola Mantram'), findsOneWidget, reason: 'the frame really is the Vidhanam tab');
    await _shot(t, capKey, 'vratam-vidhanam-small.png');

    // Udyapanam tab: the 3 closing steps with their own Begin.
    await t.ensureVisible(find.byKey(const ValueKey('vratam-tab-udyapanam')));
    await _pumpN(t, 3);
    await t.tap(find.byKey(const ValueKey('vratam-tab-udyapanam')));
    await _pumpN(t);
    expect(find.text('Remove the mala'), findsOneWidget, reason: 'the frame really is the Udyapanam tab');
    await _shot(t, capKey, 'vratam-udyapanam-small.png');

    // Back to Vidhanam: open the Archana sanctum from its Begin.
    await t.ensureVisible(find.byKey(const ValueKey('vratam-tab-vidhanam')));
    await _pumpN(t, 3);
    await t.tap(find.byKey(const ValueKey('vratam-tab-vidhanam')));
    await _pumpN(t);
    // Drag the Vidhanam tab's OWN list (the one carrying the step
    // outline) until the lazy ListView builds the Begin button.
    final list = find.ancestor(of: find.text('Moola Mantram'), matching: find.byType(ListView));
    for (var i = 0; i < 15 && find.byKey(const ValueKey('vidhanam-begin')).evaluate().isEmpty; i++) {
      await t.drag(list, const Offset(0, -400));
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(find.byKey(const ValueKey('vidhanam-begin')), findsOneWidget);
    await t.ensureVisible(find.byKey(const ValueKey('vidhanam-begin')));
    await _pumpN(t, 3);
    await t.tap(find.byKey(const ValueKey('vidhanam-begin')));
    await _pumpN(t, 12);
    expect(find.byType(PoojaScreen), findsOneWidget);
    await _shot(t, capKey, 'vidhanam-archana-flow-small.png');
    await t.tap(find.byKey(const Key('pooja-close')));
    await _pumpN(t, 4);
  });
}
