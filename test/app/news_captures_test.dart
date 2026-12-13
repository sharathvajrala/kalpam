// Build 1.2.4 verification captures (small phone, 375×667 @2x): the
// Ghanta Naadam dashboard card, the Events | News sub-tab list, and
// the Tirumala page's news strip. The founder's phone is the judge of
// feel, never the first finder of facts — these frames are read by
// the builder before the build is reported. Written to
// captures/1.2.4/.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/app/app.dart';
import 'package:kalpam/app/app_state.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _newsWithBrief() {
  final j = jsonDecode(File('test/fixtures/news-feed-2026-12-13.json').readAsStringSync()) as Map<String, dynamic>;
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

Future<void> _shot(WidgetTester t, GlobalKey key, String name) async {
  await t.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2.0);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('captures/1.2.4')..createSync(recursive: true);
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
  testWidgets('small-screen captures: dashboard brief card, News sub-tab, Tirumala strip', (t) async {
    t.view.physicalSize = const Size(750, 1334);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({
      'onboarded': true, 'lang': 'en', 'deity': 'ayyappa', 'godPinned': true, 'city': 'hyderabad',
      'profiles': '[{"id":"p1","name":"Sharath","gotra":"Bharadwaja"}]', 'activeProfile': 'p1',
      'notifPrefs': '{"permissionAsked":true}',
      'news_feed_v1': _newsWithBrief(),
      'temples_feed_v1': _templesFeed(),
      'news_heard_edition_v1': 'an-older-edition',
      'news_read_edition_v1': 'an-older-edition',
    });
    final repo = await t.runAsync(() => PackRepository.load((p) => File(p).readAsString()));
    final state = AppState(repo: repo!, prefs: await SharedPreferences.getInstance(), clock: () => DateTime.parse('2026-12-13T09:00:00+05:30'));
    final capKey = GlobalKey();
    KalpamShell.tabIndex.value = 0;
    await t.pumpWidget(RepaintBoundary(key: capKey, child: KalpamApp(state: state)));
    await _pumpN(t);
    await _shot(t, capKey, 'today-ghanta-naadam-small.png');

    KalpamShell.go(3); // Events
    await _pumpN(t);
    await t.tap(find.byKey(const Key('events-subtab-news')));
    await _pumpN(t);
    await _shot(t, capKey, 'events-news-subtab-small.png');

    KalpamShell.go(4); // Temples
    await _pumpN(t);
    await t.tap(find.byKey(const ValueKey('temple-card-tirumala')));
    await _pumpN(t);
    await t.scrollUntilVisible(find.byKey(const Key('temple-news-strip')), 120);
    await _pumpN(t);
    await _shot(t, capKey, 'temple-tirumala-news-strip-small.png');
  });
}
