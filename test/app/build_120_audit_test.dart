// Build 1.2.0 audit captures at 375×667 (the founder's small-screen
// rule): the Temples tab at the Events type scale, the country filter
// in action, a diaspora detail rendering a real $ price, and the
// Events tab at the same size for the side-by-side font comparison.
// Captures land in captures/1.2.0/. Network photos never load in the
// harness (the designed gradient hero stands in) — the captures prove
// layout and type; the photo URLs are verified separately.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/app/app.dart';
import 'package:kalpam/app/app_state.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/features/temples/temples_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _tiru() => {
      'id': 'tirumala',
      'name': {'en': 'Sri Venkateswara Swamy Temple, Tirumala', 'te': 'శ్రీ వేంకటేశ్వర స్వామి ఆలయం, తిరుమల'},
      'deity': 'Lord Venkateswara', 'deityTe': 'శ్రీ వేంకటేశ్వర స్వామి',
      'city': 'Tirumala', 'cityTe': 'తిరుమల', 'district': 'Tirupati', 'districtTe': 'తిరుపతి',
      'state': 'Andhra Pradesh', 'stateTe': 'ఆంధ్రప్రదేశ్', 'country': 'India',
      'famousFor': {'en': 'The richest and most visited Hindu temple in the world', 'te': 'ప్రపంచంలోనే అత్యంత ధనిక, అత్యధిక భక్తులు దర్శించే హిందూ ఆలయం'},
      'heroImage': null, 'imageCredit': null, 'imageLicense': null,
      'lastVerified': '2026-12-07', 'phone': null, 'mapsUrl': null,
      'darshanam': {
        'generalHours': [
          {'days': 'Monday, Tuesday', 'daysTe': 'సోమ, మంగళ', 'windows': ['07:00–19:00'], 'breaks': [], 'note': null},
        ],
        'types': [
          {'name': {'en': 'Sarva Darshanam (Free)', 'te': 'సర్వ దర్శనం (ఉచితం)'}, 'mode': 'walk-in', 'priceINR': null},
          {
            'name': {'en': 'Special Entry Darshanam', 'te': 'ప్రత్యేక ప్రవేశ దర్శనం'}, 'mode': 'online', 'priceINR': 300,
            'reportingPoint': 'Report at the ATC car parking area', 'reportingPointTe': 'ATC కార్ పార్కింగ్ వద్ద రిపోర్ట్ చేయండి',
            'notes': {'en': 'Booked online; released a month ahead.', 'te': 'ఆన్‌లైన్‌లో బుక్ చేయాలి.'},
          },
        ],
      },
      'sevas': [
        {'name': {'en': 'Suprabhatam', 'te': 'సుప్రభాతం'}, 'priceINR': 120, 'per': 'person', 'time': '03:00', 'timeTe': '03:00', 'booking': 'online', 'notes': null},
      ],
      'prasadam': [],
      'practical': {},
      'specialQuotas': [],
      'booking': {'officialUrl': 'https://tirupatibalaji.ap.gov.in', 'releaseNote': null},
      'sources': [{'section': 'darshanam', 'url': 'https://tirupatibalaji.ap.gov.in'}],
    };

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
      ],
      'prasadam': [],
      'practical': {},
      'specialQuotas': [],
      'booking': {'officialUrl': 'https://www.svtemple.org', 'releaseNote': null},
      'sources': [{'section': 'sevas', 'url': 'https://www.svtemple.org'}],
    };

const _eventsFeed = '''
{
  "version": 1,
  "generated": "2026-12-07",
  "events": [
    {
      "title": "Maha Padi Puja", "category": "Group Pooja", "city": "Hyderabad", "area": "Osmangunj",
      "venue": "Ayyappa Temple", "address": "Jam Bagh, Hyderabad",
      "dates": "25 November 2026 – 14 January 2027", "recurrence": "", "time": "6:00 PM",
      "cost": "Free", "organizer": "Seva Samithi", "contact": "",
      "description": "Annual Maha Padi Puja with all 18 steps.",
      "source_url": "https://example.org/", "verified_on": "2026-12-04",
      "source_quality": "official", "country": "India", "state": "Telangana"
    },
    {
      "title": "Weekly Gita Classes", "category": "Classes", "city": "Seattle", "area": "Bothell",
      "venue": "HTCC", "address": "", "dates": "", "recurrence": "Weekly on Wednesdays",
      "time": "7:00 PM", "cost": "", "organizer": "HTCC", "contact": "",
      "description": "Weekly classes for all ages.",
      "source_url": "https://example.org/classes", "verified_on": "2026-12-05",
      "country": "United States", "state": "Washington"
    }
  ]
}
''';

void main() {
  Future<AppState> boot(WidgetTester t, List<Map<String, dynamic>> temples, int tab) async {
    t.view.physicalSize = const Size(1125, 2001);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({
      'onboarded': true, 'lang': 'en', 'deity': 'ayyappa', 'godPinned': true, 'city': 'hyderabad',
      'profiles': '[{"id":"p1","name":"Sharath","gotra":"Bharadwaja"}]', 'activeProfile': 'p1',
      'notifPrefs': '{"permissionAsked":true}',
      'temples_feed_v1': jsonEncode({'version': 1, 'generated': '2026-12-07', 'temples': temples}),
      'events_feed_v1': _eventsFeed,
    });
    final repo = await t.runAsync(() => PackRepository.load((p) => File(p).readAsString()));
    final state = AppState(repo: repo!, prefs: await SharedPreferences.getInstance());
    KalpamShell.tabIndex.value = tab;
    return state;
  }

  Future<void> pumpN(WidgetTester t, [int n = 10]) async {
    for (var i = 0; i < n; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> shot(WidgetTester t, String name) async {
    await pumpN(t);
    // The capture runs in runAsync, exactly as the 1.1.1 harness does:
    // toImage awaited in the fake-async zone can deadlock the test.
    await t.runAsync(() async {
      final boundary = t.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('cap')));
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final dir = Directory('captures/1.2.0')..createSync(recursive: true);
      File('${dir.path}/$name').writeAsBytesSync(bytes!.buffer.asUint8List());
      expect(File('${dir.path}/$name').lengthSync(), greaterThan(8000), reason: '$name is a real frame, not a blank');
    });
  }

  testWidgets('1.2.0 captures: temples list at the Events type scale + events list, 375x667', (t) async {
    final state = await boot(t, [_tiru(), _pitts()], 4);
    await t.pumpWidget(RepaintBoundary(key: const ValueKey('cap'), child: KalpamApp(state: state)));
    await shot(t, 'temples-list-375.png');
    expect(find.byKey(const ValueKey('temples-country-United States')), findsOneWidget, reason: 'the country chips ride the list');
    KalpamShell.tabIndex.value = 3;
    await shot(t, 'events-list-375.png');
    expect(find.text('Maha Padi Puja'), findsWidgets);
    expect(t.takeException(), isNull);
  });

  testWidgets('1.2.0 captures: the country filter shows only that country, 375x667', (t) async {
    final state = await boot(t, [_tiru(), _pitts()], 4);
    await t.pumpWidget(RepaintBoundary(key: const ValueKey('cap'), child: KalpamApp(state: state)));
    await pumpN(t);
    await t.tap(find.byKey(const ValueKey('temples-country-United States')));
    await shot(t, 'temples-list-us-375.png');
    expect(find.byKey(const ValueKey('temple-card-pittsburgh-venkateswara')), findsOneWidget);
    expect(find.byKey(const ValueKey('temple-card-tirumala')), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('1.2.0 captures: a diaspora detail renders its real dollar price, 375x667', (t) async {
    final state = await boot(t, [_pitts()], 4);
    await t.pumpWidget(RepaintBoundary(key: const ValueKey('cap'), child: KalpamApp(state: state)));
    await pumpN(t);
    await t.tap(find.byKey(const ValueKey('temple-card-pittsburgh-venkateswara')));
    await pumpN(t);
    for (var i = 0; i < 20 && find.text('\$25\nper person').evaluate().isEmpty; i++) {
      await t.drag(find.byType(CustomScrollView), const Offset(0, -350));
      await pumpN(t, 3);
    }
    expect(find.text('\$25\nper person'), findsOneWidget, reason: 'the verified dollar price renders on the detail');
    await shot(t, 'temples-detail-usd-375.png');
    expect(t.takeException(), isNull);
  });
}
