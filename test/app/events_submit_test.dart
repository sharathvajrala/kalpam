import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/app/app_scope.dart';
import 'package:kalpam/app/app_state.dart';
import 'package:kalpam/app/theme.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/features/events/events_repository.dart';
import 'package:kalpam/features/events/events_screen.dart';
import 'package:kalpam/features/events/submit_event_link.dart';
import 'package:kalpam/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The Submit an Event door on the Events tab: the form-URL constant, and
/// the card rendering at the top of the tab in the loaded, empty and
/// offline states — mirroring settings_feedback_test.dart.
const _feed = '''
{
  "version": 1,
  "generated": "2026-12-05",
  "events": [
    {
      "title": "Weekly Gita Classes",
      "category": "Classes",
      "city": "Hyderabad",
      "area": "Banjara Hills",
      "venue": "Community Hall",
      "address": "",
      "dates": "",
      "recurrence": "Weekly on Wednesdays",
      "time": "7:00 PM",
      "cost": "",
      "organizer": "Seva Samithi",
      "contact": "",
      "description": "Weekly classes.",
      "source_url": "https://example.org/classes",
      "verified_on": "2026-12-05",
      "source_quality": "official",
      "country": "India",
      "state": "Telangana"
    }
  ]
}
''';

const _emptyFeed = '{"version": 1, "generated": "2026-12-06", "events": []}';

void main() {
  Future<void> pumpEvents(WidgetTester t, EventsRepository repo) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({
      'onboarded': true, 'lang': 'en', 'deity': 'ayyappa', 'godPinned': true, 'city': 'hyderabad',
      'remindMorning': '05:30', 'remindEvening': '18:30',
      'profiles': '[{"id":"p1","name":"Sharath","gotra":"Bharadwaja"}]', 'activeProfile': 'p1',
      'notifPrefs': '{"permissionAsked":true}',
    });
    final packs = await t.runAsync(() => PackRepository.load((p) => File(p).readAsString()));
    final fixed = DateTime.parse('2026-11-27T04:00:00+05:30');
    final state = AppState(repo: packs!, prefs: await SharedPreferences.getInstance(), clock: () => fixed);
    await t.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: kalpamTheme(elder: state.elderMode),
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: EventsScreen(repository: repo),
        ),
      ),
    );
    // Let the cached()/refresh() futures land and the state rebuild.
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  void expectSubmitDoor(WidgetTester t) {
    final tile = find.byKey(const ValueKey('events-submit'));
    expect(tile, findsOneWidget);
    expect(find.text('Submit an Event'), findsOneWidget);
    expect(find.text('Know of a temple event? Tell us — we verify it before listing.'), findsOneWidget);
    // The row sits in its GoldCard, like the Settings rows sit in theirs.
    expect(
      find.ancestor(of: tile, matching: find.byKey(const ValueKey('events-submit-card'))),
      findsOneWidget,
    );
    // Tapping the row is what opens the form (onTap -> openSubmitEventForm).
    expect(t.widget<ListTile>(tile).onTap, isNotNull);
    // The lists-not-organize framing stays on the tab.
    expect(find.text('Temple and community listings near your city. Kalpam lists, does not organize.'), findsOneWidget);
  }

  test('submit-event form URL constant points at the hosted Google Form', () {
    expect(
      submitEventFormUrl,
      'https://docs.google.com/forms/d/e/1FAIpQLSfOgG27bKRu8JPPSy6fdFsiJaQzqQpbl7YVLdFtTPGkieyCww/viewform',
    );
  });

  test('submit strings are bilingual (en + te)', () {
    final te = lookupAppLocalizations(const Locale('te'));
    expect(te.eventsSubmit, 'ఈవెంట్ సమర్పించండి');
    expect(te.eventsSubmitDesc, 'ఆలయ కార్యక్రమం గురించి తెలుసా? మాకు చెప్పండి — మేము ధృవీకరించిన తర్వాతే జాబితా చేస్తాము');
  });

  testWidgets('Events tab shows Submit an Event at the top, above the listings', (t) async {
    await pumpEvents(t, EventsRepository(fetcher: (_) async => _feed));
    expectSubmitDoor(t);
    expect(find.text('Weekly Gita Classes'), findsOneWidget);
    // The door sits above the first listing card.
    final doorY = t.getTopLeft(find.byKey(const ValueKey('events-submit'))).dy;
    final listingY = t.getTopLeft(find.text('Weekly Gita Classes')).dy;
    expect(doorY, lessThan(listingY));
  });

  testWidgets('Submit an Event stays visible when the feed is empty', (t) async {
    await pumpEvents(t, EventsRepository(fetcher: (_) async => _emptyFeed));
    expectSubmitDoor(t);
    expect(find.text('No listings for this city yet.'), findsOneWidget);
  });

  testWidgets('Submit an Event stays visible when the feed cannot load (offline)', (t) async {
    await pumpEvents(t, EventsRepository(fetcher: (_) async => throw Exception('no network')));
    expectSubmitDoor(t);
    expect(find.text('Events could not be loaded. Please check your connection.'), findsOneWidget);
  });
}
