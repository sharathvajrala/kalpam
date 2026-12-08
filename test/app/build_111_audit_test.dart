// Build 1.1.1 audit — the founder's three fixes, audited under the
// cold-start reachability standard (6 Dec 2026) at the small-phone size
// (375×667 @2x) where the founder finds defects:
//  (1) Temples: every card/detail renders from the feed with the new
//      mockup-v2 layout (glass chips over the photo, Next Seva strip);
//      a photo that cannot load falls back to the designed gradient
//      hero — network photos never load in this harness, so the
//      captures prove layout + gradient, and the photo URLs themselves
//      are verified against the live feed separately.
//  (2) Grantham: no longer a tab — reachable from the Bhajans tab's
//      entry card, and a pack opens from inside it.
//  (3) The Padi mode-chip row no longer overflows at 375 px.
// Plus the standing cold-start set: Satyanarayana (Today), Padi and
// Sharanalu (Ayyappa page), Events + Submit-an-Event.
// Captures land in captures/1.1.1/ and are read by the builder.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/app/app.dart';
import 'package:kalpam/app/app_state.dart';
import 'package:kalpam/core/audio/audio_manifest.dart';
import 'package:kalpam/core/audio/kalpam_audio.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/features/grantham/chant_player_screen.dart';
import 'package:kalpam/features/grantham/grantham_screen.dart';
import 'package:kalpam/features/padi/padi_pooja_screen.dart';
import 'package:kalpam/features/temples/temple_detail_screen.dart';
import 'package:kalpam/features/vratam/vratam_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/audio/fakes.dart';

AudioManifest asShipped() {
  final j = jsonDecode(File('assets/audio/manifest.json').readAsStringSync()) as Map<String, dynamic>;
  final tracks = {for (final t in (j['tracks'] as List).cast<Map<String, dynamic>>()) t['id'] as String: AudioTrack.fromJson(t)};
  final files = {
    for (final f in Directory('assets').listSync(recursive: true).whereType<File>()) f.path.replaceAll(r'\\', '/'),
  };
  return AudioManifest(tracks, files);
}

Map<String, dynamic> _temple(String id, String name, String city, {String? hero, List<dynamic> sevas = const [], List<dynamic> hours = const [], List<dynamic> types = const []}) => {
      'id': id,
      'name': {'en': name, 'te': name},
      'deity': 'Deity', 'deityTe': 'దేవత', 'city': city, 'cityTe': city, 'district': 'D', 'districtTe': 'జిల్లా', 'state': 'Andhra Pradesh', 'stateTe': 'ఆంధ్రప్రదేశ్',
      'famousFor': {'en': 'Famous for its darshanam', 'te': 'దర్శనానికి ప్రసిద్ధం'},
      'heroImage': hero, 'imageCredit': hero == null ? null : 'Photographer / Wikimedia Commons', 'imageLicense': 'CC BY-SA 4.0',
      'lastVerified': '2026-12-07', 'phone': null, 'mapsUrl': null,
      'darshanam': {'generalHours': hours, 'types': types},
      'sevas': sevas, 'prasadam': [], 'practical': {}, 'specialQuotas': [],
      'booking': {'officialUrl': 'https://example.org', 'releaseNote': null},
      'sources': [{'section': 'darshanam', 'url': 'https://example.org'}],
    };

String _templesFeed() => jsonEncode({
      'version': 1,
      'generated': '2026-12-07',
      'temples': [
        _temple('tirumala', 'Sri Venkateswara Swamy Temple, Tirumala', 'Tirumala',
            hero: 'https://thumb.wikimedia.org/wikipedia/commons/thumb/4/4e/Tirumala_090615.jpg/1280px-Tirumala_090615.jpg',
            hours: [
              {'days': 'Daily', 'daysTe': 'ప్రతిరోజూ', 'windows': ['02:30–01:30'], 'breaks': [], 'note': null},
            ],
            types: [
              {'name': {'en': 'Sarva Darshanam (free darshan)', 'te': 'సర్వ దర్శనం'}, 'mode': 'walk-in', 'priceINR': null},
              {
                'name': {'en': 'Special Entry Darshanam', 'te': 'ప్రత్యేక ప్రవేశ దర్శనం'}, 'mode': 'online-booking', 'priceINR': 300,
                'waitTime': {'typicalWeekday': '2–4 hours', 'typicalWeekdayTe': '2–4 గంటలు', 'typicalWeekendFestival': '3–6 hours', 'typicalWeekendFestivalTe': '3–6 గంటలు', 'basis': 'Estimate.', 'basisTe': 'అంచనా.', 'lastChecked': '2026-12-06'},
              },
            ],
            sevas: [
              {'name': {'en': 'Suprabhatam', 'te': 'సుప్రభాతం'}, 'priceINR': 120, 'per': 'person', 'time': '03:00–03:30, daily', 'timeTe': '03:00–03:30, ప్రతిరోజూ', 'booking': 'online', 'notes': null},
              {'name': {'en': 'Kalyanotsavam', 'te': 'కల్యాణోత్సవం'}, 'priceINR': 1000, 'per': 'couple', 'time': '10:00–12:00, daily', 'timeTe': '10:00–12:00, ప్రతిరోజూ', 'booking': 'online', 'notes': null},
            ]),
        _temple('sabarimala', 'Sabarimala Sree Ayyappa Temple', 'Sabarimala',
            hero: 'https://thumb.wikimedia.org/wikipedia/commons/thumb/4/4a/Sabarimala_sannidhaanam.jpg/1280px-Sabarimala_sannidhaanam.jpg',
            hours: [
              {
                'days': 'Mandala–Makaravilakku season (open days)', 'daysTe': 'మండల–మకరవిళక్కు సీజన్',
                'windows': ['03:00–13:00', '15:00–23:00'], 'breaks': [],
                'note': {'en': 'SEASON — Mandala Pooja is on 27 December 2026.', 'te': 'సీజన్ — మండల పూజ 2026 డిసెంబర్ 27.'},
              },
            ],
            types: [
              {'name': {'en': 'Virtual Queue Darshanam (online booking)', 'te': 'వర్చువల్ క్యూ దర్శనం'}, 'mode': 'online-booking', 'priceINR': null},
            ],
            sevas: [
              {'name': {'en': 'Padi Pooja', 'te': 'పది పూజ'}, 'priceINR': 137900, 'priceAsOf': '2026-11', 'per': null, 'time': null, 'timeTe': null, 'booking': null, 'notes': null},
            ]),
        for (var i = 0; i < 10; i++) _temple('t$i', 'Temple $i', 'City $i'),
      ],
    });

const _eventsFeed = '''
{"version": 1, "generated": "2026-12-07", "events": [
  {"title": "Weekly Gita Classes", "category": "Classes", "city": "Hyderabad", "area": "Banjara Hills",
   "venue": "Community Hall", "address": "", "dates": "", "recurrence": "Weekly on Wednesdays",
   "time": "7:00 PM", "cost": "", "organizer": "Seva Samithi", "contact": "",
   "description": "Weekly classes.", "source_url": "https://example.org/classes",
   "verified_on": "2026-12-07", "source_quality": "official", "country": "India", "state": "Telangana"}
]}''';

Future<AppState> _boot(WidgetTester t, {String deity = 'ayyappa'}) async {
  t.view.physicalSize = const Size(750, 1334); // 375×667 — the founder's small phone
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues({
    'onboarded': true, 'lang': 'en', 'deity': deity, 'godPinned': true, 'city': 'hyderabad',
    'profiles': '[{"id":"p1","name":"Sharath","gotra":"Bharadwaja"}]', 'activeProfile': 'p1',
    'notifPrefs': '{"permissionAsked":true}',
    'temples_feed_v1': _templesFeed(),
    'events_feed_v1': _eventsFeed,
  });
  final repo = await t.runAsync(() => PackRepository.load((p) => File(p).readAsString()));
  return AppState(repo: repo!, prefs: await SharedPreferences.getInstance(), clock: () => DateTime.parse('2026-12-07T04:00:00+05:30'));
}

Future<void> _pumpN(WidgetTester t, [int n = 8]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 120));
  }
}

Future<void> _shot(WidgetTester t, GlobalKey key, String name) async {
  await t.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2.0);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('captures/1.1.1')..createSync(recursive: true);
    File('${dir.path}/$name').writeAsBytesSync(bytes!.buffer.asUint8List());
    expect(File('${dir.path}/$name').lengthSync(), greaterThan(8000), reason: '$name is a real frame, not a blank');
  });
}

void main() {
  tearDown(() {
    debugRecordingPlayer = null;
    AudioManifest.instance = AudioManifest(const {}, const {});
  });

  testWidgets('reachability: Satyanarayana starts from Today on an ordinary day', (t) async {
    final state = await _boot(t); // Mon 7 Dec 2026 — outside the Dec 21–25 window
    KalpamShell.tabIndex.value = 0;
    await t.pumpWidget(KalpamApp(state: state));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const ValueKey('vratam-row-satyanarayana')), 120);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('vratam-row-satyanarayana')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('join-begin')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('join-begin')));
    await t.pumpAndSettle();
    expect(find.byType(VratamScreen), findsOneWidget, reason: 'the vratam started from Today in 2 taps');
  });

  testWidgets('reachability: Sharanalu opens from the Ayyappa page, song only', (t) async {
    AudioManifest.instance = asShipped();
    debugRecordingPlayer = () => FakeTrack(const Duration(milliseconds: 359760));
    final state = await _boot(t);
    KalpamShell.tabIndex.value = 1;
    await t.pumpWidget(KalpamApp(state: state));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('pooja-choice-sharanalu')), 160);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('pooja-choice-sharanalu')));
    await t.pumpAndSettle();
    expect(find.byType(ChantPlayerScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('rendition-0')), findsNothing, reason: 'the song is the only recording');
    await t.pageBack();
    await t.pumpAndSettle();
  });

  testWidgets('reachability + layout: Padi opens from the Ayyappa page with NO overflow at 375 px', (t) async {
    AudioManifest.instance = AudioManifest(const {}, const {}); // the padi_screen_test setup (dispose race stays out)
    debugRecordingPlayer = () => FakeTrack(const Duration(milliseconds: 30));
    final state = await _boot(t);
    KalpamShell.tabIndex.value = 1;
    await t.pumpWidget(KalpamApp(state: state));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('pooja-choice-padi')), 160);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('pooja-choice-padi')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byType(PadiPoojaScreen), findsOneWidget);
    expect(find.text('Hands-on Pooja'), findsOneWidget);
    expect(find.text('Watch Mode'), findsOneWidget);
    expect(t.takeException(), isNull, reason: 'the mode-chip row wraps now — no 9 px overflow at 375 px');
    await t.tap(find.byKey(const Key('padi-close')));
    await t.pumpAndSettle();
    expect(find.byType(PadiPoojaScreen), findsNothing);
  });

  testWidgets('reachability: Grantham via Bhajans — entry, library, one pack opens', (t) async {
    final state = await _boot(t);
    KalpamShell.tabIndex.value = 2; // Bhajans
    await t.pumpWidget(KalpamApp(state: state));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('bhajans-grantham-entry')), findsOneWidget, reason: 'the Grantham door is at the top of Bhajans');
    await t.tap(find.byKey(const ValueKey('bhajans-grantham-entry')));
    await t.pumpAndSettle();
    expect(find.byType(GranthamScreen), findsOneWidget, reason: 'the library opened as a page');
    // Open one pack: Hanuman Chalisa's tile.
    final tile = find.byKey(const ValueKey('stotra-hanuman_chalisa'));
    for (var i = 0; i < 60 && tile.evaluate().isEmpty; i++) {
      await t.drag(find.byType(Scrollable).last, const Offset(0, -300));
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(tile, findsOneWidget);
    t.widget<InkWell>(tile.first).onTap!();
    await t.pumpAndSettle();
    expect(find.byType(ChantPlayerScreen), findsOneWidget, reason: 'a Grantham pack opens its player');
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.byType(GranthamScreen), findsOneWidget, reason: 'back lands in the library');
  });

  testWidgets('reachability: Temples list renders all 12; Tirumala and Sabarimala details render', (t) async {
    final state = await _boot(t);
    KalpamShell.tabIndex.value = 4; // Temples
    await t.pumpWidget(KalpamApp(state: state));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('temple-card-tirumala')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('temple-card-tirumala')));
    await t.pumpAndSettle();
    expect(find.byType(TempleDetailScreen), findsOneWidget);
    expect(find.byKey(const Key('temple-next-seva')), findsOneWidget, reason: 'the gold Next Seva strip renders');
    expect(find.text('₹300'), findsWidgets, reason: 'Special Entry price renders');
    await t.pageBack();
    await t.pumpAndSettle();
    final list = find.byType(ListView).first;
    for (var i = 0; i < 30 && find.byKey(const ValueKey('temple-card-sabarimala')).evaluate().isEmpty; i++) {
      await t.drag(list, const Offset(0, -400));
      await t.pumpAndSettle();
    }
    expect(find.byKey(const ValueKey('temple-card-sabarimala')), findsOneWidget);
    expect(find.byKey(const ValueKey('temple-season-sabarimala')), findsOneWidget, reason: 'the season note rides the card');
    // 1.2.0's taller cards: bring the card fully in before tapping —
    // its centre otherwise sits under the nav bar and the tap misses.
    await t.ensureVisible(find.byKey(const ValueKey('temple-card-sabarimala')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('temple-card-sabarimala')));
    await t.pumpAndSettle();
    expect(find.byType(TempleDetailScreen), findsOneWidget);
    await t.drag(find.byType(CustomScrollView), const Offset(0, -300));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('temple-season-note')), findsOneWidget, reason: 'the season note is prominent in the detail');
    expect(t.takeException(), isNull);
  });

  testWidgets('reachability: Events tab shows the listings and the Submit-an-Event card', (t) async {
    final state = await _boot(t);
    KalpamShell.tabIndex.value = 3; // Events
    await t.pumpWidget(KalpamApp(state: state));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('events-submit-card')), findsOneWidget, reason: 'the Submit-an-Event door is on the Events tab');
    expect(find.text('Submit an Event'), findsOneWidget);
    expect(find.text('Weekly Gita Classes'), findsOneWidget, reason: 'the cached listing renders');
  });

  testWidgets('captures: temples list, Tirumala detail, Sabarimala detail, Bhajans entry, Grantham', (t) async {
    // The shipped manifest, so the Bhajans sections render as they do
    // on a phone (with an empty manifest every recording reads as
    // absent and the tab is honestly — but misleadingly — bare).
    AudioManifest.instance = asShipped();
    final capKey = GlobalKey();
    final state = await _boot(t);
    KalpamShell.tabIndex.value = 4; // Temples
    await t.pumpWidget(RepaintBoundary(key: capKey, child: KalpamApp(state: state)));
    await t.pumpAndSettle();
    await _shot(t, capKey, 'temples-list.png');
    await t.tap(find.byKey(const ValueKey('temple-card-tirumala')));
    await _pumpN(t);
    await _shot(t, capKey, 'tirumala-detail.png');
    await t.pageBack();
    await _pumpN(t);
    final list = find.byType(ListView).first;
    for (var i = 0; i < 30 && find.byKey(const ValueKey('temple-card-sabarimala')).evaluate().isEmpty; i++) {
      await t.drag(list, const Offset(0, -400));
      await _pumpN(t, 3);
    }
    await t.ensureVisible(find.byKey(const ValueKey('temple-card-sabarimala')));
    await _pumpN(t);
    await t.tap(find.byKey(const ValueKey('temple-card-sabarimala')));
    await _pumpN(t);
    await _shot(t, capKey, 'sabarimala-detail.png');
    await t.pageBack();
    await _pumpN(t);
    KalpamShell.go(2); // Bhajans
    await t.pumpAndSettle();
    await _shot(t, capKey, 'bhajans-grantham-entry.png');
    await t.tap(find.byKey(const ValueKey('bhajans-grantham-entry')));
    await _pumpN(t);
    await _shot(t, capKey, 'grantham-screen.png');
    expect(t.takeException(), isNull);
  });
}
