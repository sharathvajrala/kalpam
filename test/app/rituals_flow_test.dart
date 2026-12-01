import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/core/audio/kalpam_audio.dart';
import 'package:kalpam/app/app.dart';
import 'package:kalpam/app/app_state.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/core/rituals/daily_rituals.dart';
import 'package:kalpam/core/voice/voice_guide.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Day God Thursday: Sai Baba leads, morning Nitya Archana completes and shows done', (t) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    VoiceGuide.spokenLog = [];
    SharedPreferences.setMockInitialValues({
      'onboarded': true, 'lang': 'en', 'deity': 'day', 'city': 'vijayawada',
      'profiles': '[{"id":"p1","name":"Sharath","gotra":"Bharadwaja"}]', 'activeProfile': 'p1',
    });
    final repo = await t.runAsync(() => PackRepository.load((p) => File(p).readAsString()));
    final fixed = DateTime.parse('2026-11-26T06:30:00+05:30'); // Thursday
    final state = AppState(repo: repo!, prefs: await SharedPreferences.getInstance(), clock: () => fixed);
    KalpamShell.tabIndex.value = 0;
    await t.pumpWidget(KalpamApp(state: state));
    await t.pumpAndSettle();

    await t.scrollUntilVisible(find.byKey(const ValueKey('my-god')), 300);
    expect(find.text("Today's God · by the day"), findsOneWidget);
    expect(find.text('Sri Shirdi Sai Baba'), findsWidgets);
    await t.scrollUntilVisible(find.byKey(const ValueKey('rituals-card')), 300);
    expect(find.text('Morning Nitya Archana'), findsOneWidget);

    await t.tap(find.byKey(const ValueKey('ritual-morning')));
    await t.pumpAndSettle();
    expect(find.textContaining('Sai Baba'), findsWidgets);
    expect(find.textContaining('shraddha and saburi'), findsOneWidget, reason: 'Sankalpam names the god and purpose');

    for (var guard = 0; guard < 60 && find.byKey(const Key('ritual-complete')).evaluate().isEmpty; guard++) {
      final offer = find.byKey(const Key('offer-flower'));
      final next = find.byKey(const Key('ritual-next'));
      final target = offer.evaluate().isNotEmpty ? offer : next;
      await t.ensureVisible(target);
      await t.tap(target);
      await t.pumpAndSettle();
    }
    expect(find.byKey(const Key('ritual-complete')), findsOneWidget);
    expect(state.ritualDone(RitualSlot.morning), isTrue);
    expect(VoiceGuide.spokenLog, isNot(contains('ఓం సాయినాథాయ నమః')), reason: 'D-A: a flower never sends the name to a device voice');
    VoiceGuide.spokenLog = null;
  });

  testWidgets('every morning ritual: Sankalpam for the day god and the archana (16 names), no fake voice', (t) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    VoiceGuide.spokenLog = [];
    SharedPreferences.setMockInitialValues({
      'onboarded': true, 'lang': 'en', 'city': 'hyderabad', 'archanaFormLast': 'short', // no name, no gotram, Day God
    });
    final repo = await t.runAsync(() => PackRepository.load((p) => File(p).readAsString()));
    final fixed = DateTime.parse('2026-11-30T06:30:00+05:30'); // Monday: Shiva
    final state = AppState(repo: repo!, prefs: await SharedPreferences.getInstance(), clock: () => fixed);
    KalpamShell.tabIndex.value = 0;
    await t.pumpWidget(KalpamApp(state: state));
    await t.pumpAndSettle();

    await t.scrollUntilVisible(find.byKey(const ValueKey('ritual-morning-includes')), 300);
    expect(find.text('Sankalpam for Lord Shiva · Archana 16 names'), findsOneWidget);
    expect(find.text('Reminder 6:30 AM'), findsOneWidget);

    await t.ensureVisible(find.byKey(const ValueKey('ritual-morning')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('ritual-morning')), warnIfMissed: true);
    await t.pumpAndSettle();
    expect(find.text('Sankalpam for Lord Shiva'), findsOneWidget);
    // Nothing plays until the devotee taps play (no music bed, no voice).
    // Shiva has no recorded Sankalpam yet: the text is shown, silently.
    await t.pump(const Duration(seconds: 10));
    expect(VoiceGuide.spokenLog, isEmpty);
    expect(KalpamAudio.instance.program, isNull);
    expect(find.byKey(const Key('speak-sankalpam')), findsNothing);
    expect(find.text("Guruswamy's voice for this is coming. Follow the text on screen."), findsWidgets);

    for (var guard = 0; guard < 10 && find.byKey(const Key('offer-flower')).evaluate().isEmpty; guard++) {
      final next = find.byKey(const Key('ritual-next'));
      await t.ensureVisible(next);
      await t.tap(next);
      await t.pumpAndSettle();
    }
    // D-A (founder, 30 Nov 2026): with no recording in this build there is
    // no "Read aloud" button and nothing is sent to a device voice; the 16
    // names are shown and the devotee offers a flower for each.
    expect(find.byKey(const Key('recite-archana')), findsNothing, reason: 'no silent fake reading');
    expect(find.text("Guruswamy's voice for this is coming. Follow the text on screen."), findsWidgets);
    final names = state.ritualPlan(RitualSlot.morning).archana!.names;
    expect(names.length, 16);
    expect(find.byKey(const Key('ritual-name')), findsOneWidget, reason: 'the names are shown');
    for (var i = 0; i < names.length + 4 && find.byKey(const Key('offer-flower')).evaluate().isNotEmpty; i++) {
      await t.ensureVisible(find.byKey(const Key('offer-flower')));
      await t.tap(find.byKey(const Key('offer-flower')));
      await t.pump(const Duration(milliseconds: 300));
    }
    expect(VoiceGuide.spokenLog, isEmpty, reason: 'nothing was sent to a device voice');
    expect(find.byKey(const Key('offer-flower')), findsNothing, reason: 'moved on past the archana');
    VoiceGuide.spokenLog = null;
  });
}
