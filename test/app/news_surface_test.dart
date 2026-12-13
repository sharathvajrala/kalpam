// Build 1.2.4 widget verification: the Ghanta Naadam card on the
// dashboard, the Events | News sub-tab, the freshness markers, and
// the per-temple news strip — all through the real app, fed by the
// seeded caches (the test zone's HTTP fails closed, so the cache is
// what renders and no announcement can misfire offline).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/app/app.dart';
import 'package:kalpam/app/app_state.dart';
import 'package:kalpam/core/audio/kalpam_audio.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/features/news/temple_news_item.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/audio/fakes.dart';

String _liveNews() => File('test/fixtures/news-feed-2026-12-13.json').readAsStringSync();

/// The live edition plus the documented `brief` block.
String _newsWithBrief() {
  final j = jsonDecode(_liveNews()) as Map<String, dynamic>;
  j['brief'] = {
    'date': '2026-12-13',
    'telugu_url': 'https://kalpamapp.com/audio/news-briefs/2026-12-13-telugu.mp3',
    'english_url': 'https://kalpamapp.com/audio/news-briefs/2026-12-13-english.mp3',
    'telugu_duration': 131,
    'english_duration': 156,
  };
  return jsonEncode(j);
}

Map<String, dynamic> _temple(String id, String nameEn, String nameTe) => {
      'id': id,
      'name': {'en': nameEn, 'te': nameTe},
      'deity': 'Lord Venkateswara', 'deityTe': 'శ్రీ వేంకటేశ్వర స్వామి',
      'city': 'Tirumala', 'cityTe': 'తిరుమల', 'district': 'Tirupati', 'districtTe': 'తిరుపతి',
      'state': 'Andhra Pradesh', 'stateTe': 'ఆంధ్రప్రదేశ్',
      'famousFor': {'en': 'The Lord of the Seven Hills', 'te': 'ఏడుకొండల స్వామి'},
      'heroImage': null, 'imageCredit': null, 'imageLicense': null,
      'lastVerified': '2026-12-06', 'phone': null, 'mapsUrl': null,
      'darshanam': {
        'generalHours': [
          {'days': 'Daily', 'daysTe': 'ప్రతిరోజూ', 'windows': ['07:00–19:00'], 'breaks': [], 'note': null},
        ],
        'types': [
          {'name': {'en': 'Sarva Darshanam (free darshan)', 'te': 'సర్వ దర్శనం'}, 'mode': 'walk-in', 'priceINR': null},
        ],
      },
      'sevas': [
        {'name': {'en': 'Suprabhatam', 'te': 'సుప్రభాతం'}, 'priceINR': 120, 'priceAsOf': '2019-09', 'per': 'person', 'time': '03:00–03:30, daily', 'timeTe': '03:00–03:30, ప్రతిరోజూ', 'booking': 'online', 'notes': null},
      ],
      'prasadam': [],
      'practical': {'dressCode': {'en': 'Traditional dress code applies.', 'te': 'సంప్రదాయ వస్త్రధారణ.'}, 'bestTime': null, 'crowdNote': null, 'phonesLockers': null},
      'specialQuotas': [],
      'booking': {'officialUrl': 'https://ttdevasthanams.ap.gov.in', 'releaseNote': null},
      'sources': [
        {'section': 'darshanam', 'url': 'https://www.tirumala.org/DailySevas.aspx'},
      ],
    };

String _templesFeed() => jsonEncode({
      'version': 1,
      'generated': '2026-12-06',
      'temples': [
        _temple('tirumala', 'Sri Venkateswara Swamy Temple, Tirumala', 'శ్రీ వేంకటేశ్వర స్వామి ఆలయం, తిరుమల'),
        _temple('sabarimala', 'Sabarimala Sree Ayyappa Temple', 'శబరిమల శ్రీ అయ్యప్ప ఆలయం'),
      ],
    });

/// pumpAndSettle never returns once several tabs have run (perpetual
/// tickers elsewhere in the shell); widget tests use bounded pumps.
Future<void> _pumpN(WidgetTester t, [int n = 8]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 120));
  }
}

Future<AppState> _boot(WidgetTester t, Map<String, Object> extraPrefs, {int tab = 0}) async {
  t.view.physicalSize = const Size(1170, 2532);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues({
    'onboarded': true, 'lang': 'en', 'deity': 'ayyappa', 'godPinned': true, 'city': 'hyderabad',
    'profiles': '[{"id":"p1","name":"Sharath","gotra":"Bharadwaja"}]', 'activeProfile': 'p1',
    'notifPrefs': '{"permissionAsked":true}',
    ...extraPrefs,
  });
  final repo = await t.runAsync(() => PackRepository.load((p) => File(p).readAsString()));
  final state = AppState(repo: repo!, prefs: await SharedPreferences.getInstance(), clock: () => DateTime.parse('2026-12-13T09:00:00+05:30'));
  KalpamShell.tabIndex.value = tab;
  return state;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('dashboard: brief card with a New badge; playing the brief clears the badge and records it heard', (t) async {
    debugUrlTrackPlayer = () => FakeTrack(const Duration(seconds: 120));
    addTearDown(() => debugUrlTrackPlayer = null);
    final body = _newsWithBrief();
    final edition = NewsFeed.tryParse(body)!.editionKey;
    final state = await _boot(t, {
      'news_feed_v1': body,
      'news_heard_edition_v1': 'an-older-edition',
      'news_read_edition_v1': 'an-older-edition',
    });
    await t.pumpWidget(KalpamApp(state: state));
    await _pumpN(t);

    expect(find.byKey(const Key('ghanta-naadam-card')), findsOneWidget);
    expect(find.byKey(const Key('brief-new-badge')), findsOneWidget, reason: 'an unheard edition shows New on the card');
    expect(find.textContaining('2:11'), findsOneWidget, reason: 'the Telugu duration is the default language line');
    // Telugu is the default toggle.
    final teChip = t.widget<ChoiceChip>(find.byKey(const Key('brief-lang-te')));
    expect(teChip.selected, isTrue);

    final card = find.byKey(const Key('ghanta-naadam-card'));
    await t.tap(find.byKey(const Key('brief-play-toggle')));
    await _pumpN(t);
    expect(find.descendant(of: card, matching: find.byIcon(Icons.pause)), findsOneWidget, reason: 'one tap plays the brief');
    expect(find.byKey(const Key('brief-new-badge')), findsNothing, reason: 'heard clears the marker');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('news_heard_edition_v1'), edition);

    await t.tap(find.byKey(const Key('brief-play-toggle')));
    await _pumpN(t);
    expect(find.descendant(of: card, matching: find.byIcon(Icons.play_arrow)), findsOneWidget, reason: 'a second tap pauses');
  });

  testWidgets('first-ever open: no New anywhere, and the markers are established silently', (t) async {
    final body = _newsWithBrief();
    final edition = NewsFeed.tryParse(body)!.editionKey;
    final state = await _boot(t, {'news_feed_v1': body});
    await t.pumpWidget(KalpamApp(state: state));
    await _pumpN(t);

    expect(find.byKey(const Key('ghanta-naadam-card')), findsOneWidget);
    expect(find.byKey(const Key('brief-new-badge')), findsNothing, reason: 'no New for the pre-install backlog');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('news_heard_edition_v1'), edition);
    expect(prefs.getString('news_read_edition_v1'), edition);

    KalpamShell.go(3); // Events
    await _pumpN(t);
    expect(find.byKey(const Key('news-subtab-new-dot')), findsNothing);
  });

  testWidgets('no brief block in the feed (the live 13 Dec edition): the dashboard simply has no card', (t) async {
    final state = await _boot(t, {'news_feed_v1': _liveNews()});
    await t.pumpWidget(KalpamApp(state: state));
    await _pumpN(t);
    expect(find.byKey(const Key('ghanta-naadam-card')), findsNothing);
    expect(find.byKey(const Key('brief-new-badge')), findsNothing);
  });

  testWidgets('Events | News sub-tab: reachable from a cold start, lists the feed, dot clears on reading', (t) async {
    final body = _liveNews();
    final edition = NewsFeed.tryParse(body)!.editionKey;
    final state = await _boot(t, {
      'news_feed_v1': body,
      'news_heard_edition_v1': 'an-older-edition',
      'news_read_edition_v1': 'an-older-edition',
    }, tab: 3);
    await t.pumpWidget(KalpamApp(state: state));
    await _pumpN(t);

    // The Events side is what opens first; the News side carries the dot.
    expect(find.byKey(const Key('events-submit-card')), findsOneWidget);
    expect(find.byKey(const Key('news-subtab-new-dot')), findsOneWidget);

    await t.tap(find.byKey(const Key('events-subtab-news')));
    await _pumpN(t);
    expect(find.textContaining('Padmavathi Ammavaru blesses devotees'), findsOneWidget, reason: 'newest item first');
    await t.scrollUntilVisible(find.textContaining('Local devotees can register for Vaikuntha Dwara'), 150);
    await _pumpN(t);
    expect(find.textContaining('Local devotees can register for Vaikuntha Dwara'), findsOneWidget);
    await t.scrollUntilVisible(find.textContaining('Kondagattu extends darshan hours'), 150);
    await _pumpN(t);
    expect(find.textContaining('Kondagattu extends darshan hours'), findsOneWidget, reason: 'the oldest item is at the end of the list');
    expect(find.byKey(const Key('news-subtab-new-dot')), findsNothing, reason: 'reading clears the sub-tab marker');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('news_read_edition_v1'), edition);

    await t.tap(find.byKey(const Key('events-subtab-events')));
    await _pumpN(t);
    expect(find.byKey(const Key('events-submit-card')), findsOneWidget, reason: 'the Events side is still there');
  });

  testWidgets('News sub-tab offline with no cache: a plain failure message, no crash, no marker games', (t) async {
    final state = await _boot(t, {}, tab: 3);
    await t.pumpWidget(KalpamApp(state: state));
    await _pumpN(t);
    await t.tap(find.byKey(const Key('events-subtab-news')));
    await _pumpN(t);
    expect(find.text('News could not be loaded. Please check your connection.'), findsOneWidget);
    expect(find.byKey(const Key('news-subtab-new-dot')), findsNothing);
  });

  testWidgets('temple page strip: Tirumala shows only Tirumala items; a temple without news shows no strip', (t) async {
    final state = await _boot(t, {
      'temples_feed_v1': _templesFeed(),
      'news_feed_v1': _liveNews(),
    }, tab: 4);
    await t.pumpWidget(KalpamApp(state: state));
    await _pumpN(t);

    await t.tap(find.byKey(const ValueKey('temple-card-tirumala')));
    await _pumpN(t);
    await t.scrollUntilVisible(find.byKey(const Key('temple-news-strip')), 120);
    await _pumpN(t);
    final strip = find.byKey(const Key('temple-news-strip'));
    expect(strip, findsOneWidget);
    expect(
      find.descendant(of: strip, matching: find.textContaining('Local devotees can register')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: strip, matching: find.textContaining('Dhanurmasam begins')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: strip, matching: find.textContaining('Kondagattu')),
      findsNothing,
      reason: 'the strip shows only this temple\u2019s items',
    );
    expect(
      find.descendant(of: strip, matching: find.textContaining('Tiruchanoor')),
      findsNothing,
      reason: 'the Tiruchanoor item has no temple page and must not leak onto Tirumala\u2019s',
    );

    await t.pageBack();
    await _pumpN(t);
    await t.scrollUntilVisible(find.byKey(const ValueKey('temple-card-sabarimala')), 120);
    await _pumpN(t);
    await t.tap(find.byKey(const ValueKey('temple-card-sabarimala')));
    await _pumpN(t);
    await t.scrollUntilVisible(find.byKey(const Key('temple-verified-stamp')), 200);
    await _pumpN(t);
    expect(find.byKey(const Key('temple-news-strip')), findsNothing, reason: 'no news for Sabarimala in this edition — no strip');
  });
}
