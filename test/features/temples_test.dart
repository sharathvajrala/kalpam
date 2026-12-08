// Build 1.2.0 WS4: the Temples tab — feed parsing, the price semantics
// (null + unverified is never "Free"), the on-device open-now indicator,
// and the list + detail rendering from a cached feed.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/app/app.dart';
import 'package:kalpam/app/app_state.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/features/temples/temple.dart';
import 'package:kalpam/features/temples/temples_repository.dart';
import 'package:kalpam/features/temples/temples_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _tiru() => {
      'id': 'tirumala',
      'name': {'en': 'Sri Venkateswara Swamy Temple, Tirumala', 'te': 'శ్రీ వేంకటేశ్వర స్వామి ఆలయం, తిరుమల'},
      'deity': 'Lord Venkateswara', 'deityTe': 'శ్రీ వేంకటేశ్వర స్వామి',
      'city': 'Tirumala', 'cityTe': 'తిరుమల', 'district': 'Tirupati', 'districtTe': 'తిరుపతి',
      'state': 'Andhra Pradesh', 'stateTe': 'ఆంధ్రప్రదేశ్',
      'famousFor': {'en': 'The Lord of the Seven Hills', 'te': 'ఏడుకొండల స్వామి'},
      'heroImage': null, 'imageCredit': null, 'imageLicense': null,
      'lastVerified': '2026-12-06', 'phone': '0877-2233333', 'mapsUrl': null,
      'darshanam': {
        'generalHours': [
          {
            'days': 'Monday, Tuesday', 'daysTe': 'సోమవారం, మంగళవారం',
            'windows': ['07:00–19:00', '20:00–01:00'],
            'breaks': [{'window': '19:00–20:00', 'note': {'en': 'Suddhi', 'te': 'శుద్ధి'}}],
            'note': {'en': 'May continue beyond 01:00.', 'te': 'రాత్రి 1 దాటినా కొనసాగవచ్చు.'},
          },
        ],
        'types': [
          {
            'name': {'en': 'Sarva Darshanam (free darshan)', 'te': 'సర్వ దర్శనం'},
            'mode': 'walk-in', 'priceINR': null,
            'waitTime': {'typicalWeekday': '6–12 hours', 'typicalWeekdayTe': '6–12 గంటలు', 'typicalWeekendFestival': '12–24 hours', 'typicalWeekendFestivalTe': '12–24 గంటలు', 'basis': 'Estimate.', 'basisTe': 'అంచనా.', 'lastChecked': '2026-12-06'},
          },
          {
            'name': {'en': 'Special Entry Darshanam', 'te': 'ప్రత్యేక ప్రవేశ దర్శనం'},
            'mode': 'online-booking', 'priceINR': 300,
            'waitTime': {'typicalWeekday': '2–4 hours', 'typicalWeekdayTe': '2–4 గంటలు', 'typicalWeekendFestival': '3–6 hours', 'typicalWeekendFestivalTe': '3–6 గంటలు', 'basis': 'Estimate.', 'basisTe': 'అంచనా.', 'lastChecked': '2026-12-06'},
          },
        ],
      },
      'sevas': [
        {'name': {'en': 'Suprabhatam', 'te': 'సుప్రభాతం'}, 'priceINR': 120, 'priceAsOf': '2019-09', 'per': 'person', 'time': '03:00–03:30, daily', 'timeTe': '03:00–03:30, ప్రతిరోజూ', 'booking': 'online', 'notes': {'en': 'First seva.', 'te': 'తొలి సేవ.'}},
      ],
      'prasadam': [
        {'name': 'Srivari Laddu Prasadam', 'nameTe': 'శ్రీవారి లడ్డూ ప్రసాదం', 'priceINR': null, 'priceUnverified': true, 'where': 'Laddu counters', 'whereTe': 'లడ్డూ కౌంటర్లు'},
      ],
      'practical': {'dressCode': {'en': 'Traditional dress.', 'te': 'సంప్రదాయ వస్త్రం.'}, 'bestTime': null, 'crowdNote': null, 'phonesLockers': null},
      'specialQuotas': [],
      'booking': {'officialUrl': 'https://ttdevasthanams.ap.gov.in', 'releaseNote': {'en': 'Quotas release monthly.', 'te': 'కోటాలు నెలనెలా.'}},
      'sources': [{'section': 'darshanam', 'url': 'https://www.tirumala.org/DailySevas.aspx'}],
    };

Map<String, dynamic> _sab() => {
      'id': 'sabarimala',
      'name': {'en': 'Sabarimala Sree Ayyappa Temple', 'te': 'శబరిమల శ్రీ అయ్యప్ప ఆలయం'},
      'deity': 'Lord Ayyappa', 'deityTe': 'అయ్యప్ప స్వామి',
      'city': 'Sabarimala', 'cityTe': 'శబరిమల', 'district': 'Pathanamthitta', 'districtTe': 'పతనంతిట్ట',
      'state': 'Kerala', 'stateTe': 'కేరళ',
      'famousFor': {'en': 'The Mandala–Makaravilakku pilgrimage', 'te': 'మండల–మకరవిళక్కు యాత్ర'},
      'heroImage': null, 'imageCredit': 'Ambannan007', 'imageLicense': 'CC0 1.0',
      'lastVerified': '2026-12-06', 'phone': '+91-4735-202026', 'mapsUrl': null,
      'darshanam': {
        'generalHours': [
          {
            'days': 'Mandala–Makaravilakku season (open days)', 'daysTe': 'మండల–మకరవిళక్కు సీజన్',
            'windows': ['03:00–13:00', '15:00–23:00'],
            'breaks': [],
            'note': {'en': 'SEASON — OPEN NOW (Mandala season). Mandala Pooja is on 27 December 2026.', 'te': 'సీజన్ — ఇప్పుడు తెరిచి ఉంది (మండల సీజన్). మండల పూజ 2026 డిసెంబర్ 27.'},
          },
        ],
        'types': [
          {'name': {'en': 'Virtual Queue Darshanam (online booking)', 'te': 'వర్చువల్ క్యూ దర్శనం'}, 'mode': 'online-booking', 'priceINR': null},
        ],
      },
      'sevas': [
        {'name': {'en': 'Padi Pooja', 'te': 'పది పూజ'}, 'priceINR': 137900, 'priceAsOf': '2026-11', 'per': null, 'time': null, 'timeTe': null, 'booking': null, 'notes': null},
      ],
      'prasadam': [],
      'practical': {'dressCode': {'en': 'Black or dark mundu; irumudi for the 18 steps.', 'te': 'నల్ల ముండు; 18 మెట్లకు ఇరుముడి.'}, 'bestTime': null, 'crowdNote': null, 'phonesLockers': null},
      'specialQuotas': [],
      'booking': {'officialUrl': 'https://sabarimalaonline.org', 'releaseNote': null},
      'sources': [{'section': 'season', 'url': 'https://sabarimalaonline.org'}],
    };

/// A diaspora temple (build 1.2.0): prices live in `priceLocal` +
/// `currency` because `priceINR` cannot hold dollars; the entry also
/// carries its `country` for the tab's filter.
Map<String, dynamic> _pitts() => {
      'id': 'pittsburgh-venkateswara',
      'name': {'en': 'Sri Venkateswara Temple, Pittsburgh', 'te': 'శ్రీ వేంకటేశ్వర ఆలయం, పిట్స్‌బర్గ్'},
      'deity': 'Lord Venkateswara', 'deityTe': 'శ్రీ వేంకటేశ్వర స్వామి',
      'city': 'Penn Hills', 'cityTe': 'పెన్ హిల్స్', 'district': 'Allegheny', 'districtTe': 'అల్లెఘెనీ',
      'state': 'Pennsylvania', 'stateTe': 'పెన్సిల్వేనియా', 'country': 'United States',
      'famousFor': {'en': 'The first Venkateswara temple in the US', 'te': 'అమెరికాలో తొలి వేంకటేశ్వర ఆలయం'},
      'heroImage': null, 'imageCredit': null, 'imageLicense': null,
      'lastVerified': '2026-12-07', 'phone': null, 'mapsUrl': null,
      'darshanam': {
        'generalHours': [],
        'types': [
          {'name': {'en': 'General Darshanam', 'te': 'సాధారణ దర్శనం'}, 'mode': 'walk-in', 'priceINR': null},
        ],
      },
      'sevas': [
        {
          'name': {'en': 'Archana', 'te': 'అర్చన'}, 'priceINR': null, 'priceUnverified': true, 'priceLocal': 25, 'currency': 'USD',
          'per': 'person', 'time': null, 'timeTe': null, 'booking': 'offline',
          'notes': {'en': 'Archana \$25 per person, as published.', 'te': 'అర్చన \$25.'},
        },
        {
          'name': {'en': 'Abhishekam', 'te': 'అభిషేకం'}, 'priceINR': null, 'priceUnverified': true,
          'per': null, 'time': null, 'timeTe': null, 'booking': null, 'notes': null,
        },
      ],
      'prasadam': [],
      'practical': {},
      'specialQuotas': [],
      'booking': {'officialUrl': 'https://www.svtemple.org', 'releaseNote': null},
      'sources': [{'section': 'sevas', 'url': 'https://www.svtemple.org'}],
    };

String _feedBody(int extra) => jsonEncode({
      'version': 1,
      'generated': '2026-12-06',
      'temples': [
        _tiru(),
        _sab(),
        for (var i = 0; i < extra; i++)
          {
            'id': 't$i',
            'name': {'en': 'Temple $i', 'te': 'ఆలయం $i'},
            'deity': 'Deity', 'deityTe': 'దేవత', 'city': 'City', 'cityTe': 'నగరం', 'district': 'D', 'districtTe': 'జిల్లా', 'state': 'S', 'stateTe': 'రాష్ట్రం',
            'famousFor': {'en': 'F', 'te': 'ఎఫ్'}, 'heroImage': null, 'imageCredit': null, 'imageLicense': null,
            'lastVerified': '2026-12-06', 'phone': null, 'mapsUrl': null,
            'darshanam': {'generalHours': [], 'types': []},
            'sevas': [], 'prasadam': [], 'practical': {}, 'specialQuotas': [],
            'booking': {'officialUrl': null, 'releaseNote': null}, 'sources': [],
          },
      ],
    });

/// Boots the real app with the feed cache pre-seeded (the repository's
/// live refresh fails closed in tests, so the cache is what renders).
Future<AppState> _boot(WidgetTester t, String feedBody) async {
  t.view.physicalSize = const Size(1170, 2532);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues({
    'onboarded': true, 'lang': 'en', 'deity': 'ayyappa', 'godPinned': true, 'city': 'hyderabad',
    'profiles': '[{"id":"p1","name":"Sharath","gotra":"Bharadwaja"}]', 'activeProfile': 'p1',
    'notifPrefs': '{"permissionAsked":true}',
    'temples_feed_v1': feedBody,
  });
  final repo = await t.runAsync(() => PackRepository.load((p) => File(p).readAsString()));
  final state = AppState(repo: repo!, prefs: await SharedPreferences.getInstance(), clock: () => DateTime.parse('2026-12-07T04:00:00+05:30'));
  KalpamShell.tabIndex.value = 4; // Temples is the fifth tab since 1.1.1
  return state;
}


/// The tab's vertical list (the country chip row is a second,
/// horizontal ListView since 1.2.0).
Finder templeList() => find.descendant(
      of: find.byType(TemplesScreen),
      matching: find.byWidgetPredicate((w) => w is ListView && w.scrollDirection == Axis.vertical),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('feed parse: the published shape parses; junk and empty feeds are refused', () {
    final feed = TemplesFeed.tryParse(_feedBody(10));
    expect(feed, isNotNull);
    expect(feed!.temples.length, 12);
    expect(feed.temples.first.id, 'tirumala');
    expect(feed.temples[1].id, 'sabarimala');
    expect(TemplesFeed.tryParse('not json'), isNull);
    expect(TemplesFeed.tryParse('{"version":1,"temples":[]}'), isNull);
    expect(TemplesFeed.tryParse('{"version":1,"temples":[{"id":"x"}]}'), isNull, reason: 'a temple missing its bilingual name is a bad feed');
  });

  test('price semantics: null is Free, null + unverified is See official site, never Free', () {
    String label(int? p, bool u) => templePriceLabel(p, u, freeLabel: 'Free', seeOfficialLabel: 'See official site');
    expect(label(null, false), 'Free');
    expect(label(null, true), 'See official site');
    expect(label(300, false), '₹300');
    expect(label(0, false), '₹0');
    final tiru = Temple.fromJson(_tiru());
    expect(tiru.darshanFromINR, 0, reason: 'the free Sarva Darshanam is the from-price');
    expect(tiru.prasadam.single.priceUnverified, isTrue);
  });

  test('open-now: computed from the plain weekday blocks, breaks close it, seasons stay unknown', () {
    final tiru = Temple.fromJson(_tiru());
    // Monday 7 Dec 2026, 10:00 IST — inside 07:00–19:00.
    expect(tiru.openNow(DateTime(2026, 12, 7, 10, 0)), isTrue);
    // Monday 19:30 — the Suddhi break.
    expect(tiru.openNow(DateTime(2026, 12, 7, 19, 30)), isFalse);
    // Monday 23:30 — the night window 20:00–01:00.
    expect(tiru.openNow(DateTime(2026, 12, 7, 23, 30)), isTrue);
    // Wednesday — no plain block matches (only Mon/Tue published here).
    expect(tiru.openNow(DateTime(2026, 12, 9, 10, 0)), isNull);
    final sab = Temple.fromJson(_sab());
    expect(sab.openNow(DateTime(2026, 12, 7, 10, 0)), isNull, reason: 'a seasonal temple never gets a guessed indicator');
    expect(sab.seasonNote, isNotNull);
    expect(sab.seasonNote!.en, contains('Mandala Pooja is on 27 December 2026'));
    expect(tiru.seasonNote, isNull);
  });

  test('next seva: the earliest published start still ahead today, else tomorrow\'s first', () {
    final tiru = Temple.fromJson(_tiru());
    final early = tiru.nextSeva(DateTime(2026, 12, 7, 2, 0));
    expect(early, isNotNull);
    expect(early!.seva.name.en, 'Suprabhatam');
    expect(early.tomorrow, isFalse, reason: 'Suprabhatam is still ahead at 02:00');
    final late = tiru.nextSeva(DateTime(2026, 12, 7, 10, 0));
    expect(late, isNotNull);
    expect(late!.seva.name.en, 'Suprabhatam');
    expect(late.tomorrow, isTrue, reason: 'at 10:00 the next Suprabhatam is tomorrow\'s');
    final sab = Temple.fromJson(_sab());
    expect(sab.nextSeva(DateTime(2026, 12, 7, 2, 0)), isNull, reason: 'the Padi Pooja publishes no start time — no strip, no guess');
  });

  test('local currency: priceLocal + currency parse and render; absent fields keep the old semantics', () {
    final pitts = Temple.fromJson(_pitts());
    expect(pitts.country, 'United States');
    final archana = pitts.sevas.first;
    expect(archana.priceLocal, 25);
    expect(archana.currency, 'USD');
    String item({int? inr, bool unv = false, double? local, String? cur}) =>
        templeItemPrice(priceINR: inr, priceUnverified: unv, priceLocal: local, currency: cur, freeLabel: 'Free', seeOfficialLabel: 'See official site');
    expect(item(local: 25, cur: 'USD', unv: true), r'$25', reason: 'a verified local price wins over the unverified-INR label');
    expect(item(local: 10.5, cur: 'GBP'), '£10.50');
    expect(item(inr: 300), '₹300', reason: 'India items render exactly as before');
    expect(item(unv: true), 'See official site', reason: 'unverified with no local price still points at the official site');
    expect(item(), 'Free');
    expect(formatTemplePrice(5, 'MYR'), 'MYR 5', reason: 'a currency without a symbol renders its code');
    expect(pitts.darshanFromLocal, (amount: 0.0, currency: 'INR'), reason: 'the free general darshanam is the from-price');
    // An old feed (no country, no priceLocal) still parses — the fields
    // are optional on purpose: the live feed gains them before this
    // build ships, and old caches must keep working after it.
    final tiru = Temple.fromJson(_tiru());
    expect(tiru.country, '');
    expect(tiru.sevas.single.priceLocal, isNull);
    expect(tiru.darshanFromLocal, (amount: 0.0, currency: 'INR'));
  });

  testWidgets('country filter: chips list the feed countries; a tap shows only that country', (t) async {
    final body = jsonEncode({
      'version': 1,
      'generated': '2026-12-07',
      'temples': [
        {..._tiru(), 'country': 'India'},
        _pitts(),
        _sab(),
      ],
    });
    final state = await _boot(t, body);
    await t.pumpWidget(KalpamApp(state: state));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('temples-country-all')), findsOneWidget);
    expect(find.byKey(const ValueKey('temples-country-India')), findsOneWidget);
    expect(find.byKey(const ValueKey('temples-country-United States')), findsOneWidget);
    expect(find.byKey(const ValueKey('temple-card-tirumala')), findsOneWidget);
    final listInit = templeList();
    for (var i = 0; i < 10 && find.byKey(const ValueKey('temple-card-pittsburgh-venkateswara')).evaluate().isEmpty; i++) {
      await t.drag(listInit, const Offset(0, -300));
      await t.pumpAndSettle();
    }
    expect(find.byKey(const ValueKey('temple-card-pittsburgh-venkateswara')), findsOneWidget);
    for (var i = 0; i < 10 && find.byKey(const ValueKey('temples-country-United States')).evaluate().isEmpty; i++) {
      await t.drag(listInit, const Offset(0, 300));
      await t.pumpAndSettle();
    }
    await t.pumpAndSettle();
    // Filter to the United States: only Pittsburgh remains.
    await t.tap(find.byKey(const ValueKey('temples-country-United States')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('temple-card-pittsburgh-venkateswara')), findsOneWidget);
    expect(find.byKey(const ValueKey('temple-card-tirumala')), findsNothing);
    expect(find.byKey(const ValueKey('temple-card-sabarimala')), findsNothing);
    // The detail renders the seva's real dollar price.
    await t.ensureVisible(find.byKey(const ValueKey('temple-card-pittsburgh-venkateswara')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('temple-card-pittsburgh-venkateswara')));
    await t.pumpAndSettle();
    for (var i = 0; i < 20 && find.textContaining(r'$25').evaluate().isEmpty; i++) {
      await t.drag(find.byType(CustomScrollView), const Offset(0, -400));
      await t.pumpAndSettle();
    }
    expect(find.text('\$25\nper person'), findsOneWidget, reason: 'the Archana renders its verified \$25 price, not "See official site"');
    expect(find.text('See official site'), findsOneWidget, reason: 'the Abhishekam, with no verified amount anywhere, still points at the official site');
    // Back, and All restores every temple.
    await t.pageBack();
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('temples-country-all')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('temple-card-tirumala')), findsOneWidget);
    // The second card sits below the fold at this size (1.2.0's taller
    // type and chip row): scroll it into the build range, then assert.
    final list0 = templeList();
    for (var i = 0; i < 10 && find.byKey(const ValueKey('temple-card-pittsburgh-venkateswara')).evaluate().isEmpty; i++) {
      await t.drag(list0, const Offset(0, -300));
      await t.pumpAndSettle();
    }
    expect(find.byKey(const ValueKey('temple-card-pittsburgh-venkateswara')), findsOneWidget);
  });

  testWidgets('the tab lists all 12 from the cache and a detail page renders waits, prices and the stamp', (t) async {
    final state = await _boot(t, _feedBody(10));
    await t.pumpWidget(KalpamApp(state: state));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('temple-card-tirumala')), findsOneWidget);
    final listTop = templeList();
    for (var i = 0; i < 10 && find.byKey(const ValueKey('temple-card-sabarimala')).evaluate().isEmpty; i++) {
      await t.drag(listTop, const Offset(0, -300));
      await t.pumpAndSettle();
    }
    expect(find.byKey(const ValueKey('temple-card-sabarimala')), findsOneWidget);
    expect(find.byKey(const ValueKey('temple-season-sabarimala')), findsOneWidget, reason: 'the season note rides the card');
    for (var i = 0; i < 10 && find.byKey(const ValueKey('temple-card-tirumala')).evaluate().isEmpty; i++) {
      await t.drag(listTop, const Offset(0, 300));
      await t.pumpAndSettle();
    }
    await t.pumpAndSettle();
    // Scroll the last card in (all 12 listed), then back to the top.
    final list = find.descendant(of: find.byType(TemplesScreen), matching: find.byType(ListView));
    for (var i = 0; i < 30 && find.byKey(const ValueKey('temple-card-t9')).evaluate().isEmpty; i++) {
      await t.drag(list, const Offset(0, -400));
      await t.pumpAndSettle();
    }
    expect(find.byKey(const ValueKey('temple-card-t9')), findsOneWidget);
    for (var i = 0; i < 30 && find.byKey(const ValueKey('temple-card-tirumala')).evaluate().isEmpty; i++) {
      await t.drag(list, const Offset(0, 400));
      await t.pumpAndSettle();
    }
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const ValueKey('temple-card-tirumala')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('temple-card-tirumala')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('temple-next-seva')), findsOneWidget, reason: 'the gold Next Seva strip rides under the pills');
    expect(find.text('₹300'), findsWidgets, reason: 'the Special Entry price renders');
    expect(find.text('6–12 hours'), findsWidgets, reason: 'the Sarva wait range renders');
    for (var i = 0; i < 30 && find.byKey(const Key('temple-verified-stamp')).evaluate().isEmpty; i++) {
      await t.drag(find.byType(CustomScrollView), const Offset(0, -400));
      await t.pumpAndSettle();
    }
    expect(find.byKey(const Key('temple-book-cta')), findsOneWidget);
    expect(find.byKey(const Key('temple-verified-stamp')), findsOneWidget);
    expect(find.textContaining('tirumala.org'), findsOneWidget, reason: 'the verified stamp names its source');
    expect(find.text('See official site'), findsWidgets, reason: 'the unverified laddu price never says Free');
  });

  testWidgets('Sabarimala detail carries the season note prominently', (t) async {
    final state = await _boot(t, _feedBody(10));
    await t.pumpWidget(KalpamApp(state: state));
    await t.pumpAndSettle();
    // The cards grew with 1.2.0's type scale; scroll the card into the
    // build range, then fully in before tapping (its centre otherwise
    // sits under the nav bar).
    final sabList = templeList();
    for (var i = 0; i < 10 && find.byKey(const ValueKey('temple-card-sabarimala')).evaluate().isEmpty; i++) {
      await t.drag(sabList, const Offset(0, -300));
      await t.pumpAndSettle();
    }
    await t.ensureVisible(find.byKey(const ValueKey('temple-card-sabarimala')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('temple-card-sabarimala')));
    await t.pumpAndSettle();
    await t.drag(find.byType(CustomScrollView), const Offset(0, -300));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('temple-season-note')), findsOneWidget);
    expect(find.textContaining('27 December 2026'), findsWidgets);
    for (var i = 0; i < 30 && find.text('₹137900').evaluate().isEmpty; i++) {
      await t.drag(find.byType(CustomScrollView), const Offset(0, -400));
      await t.pumpAndSettle();
    }
    expect(find.text('₹137900'), findsOneWidget, reason: 'the Padi Pooja seva price renders, as published');
  });
}
