import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/features/events/events_repository.dart';
import 'package:kalpam/features/events/kalpam_event.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Build 28, Phase 3: the Events feed parse, the past-one-off filter, the
/// contact actions and the offline cache.
const _feed = '''
{
  "version": 1,
  "generated": "2026-12-05",
  "events": [
    {
      "title": "Maha Padi Puja",
      "category": "Group Pooja",
      "city": "Hyderabad",
      "area": "Osmangunj",
      "venue": "Ayyappa Temple",
      "address": "Jam Bagh, Hyderabad",
      "dates": "25 November 2026 – 14 January 2027",
      "recurrence": "",
      "time": "6:00 PM",
      "cost": "Free",
      "organizer": "Seva Samithi",
      "contact": "+91 77290 03004; info@example.org",
      "description": "Annual Maha Padi Puja.",
      "source_url": "https://example.org/",
      "verified_on": "2026-12-04",
      "source_quality": "official",
      "country": "India",
      "state": "Telangana"
    },
    {
      "title": "Old One-Off Satsang",
      "category": "Satsang",
      "city": "Hyderabad",
      "area": "",
      "venue": "Community Hall",
      "address": "",
      "dates": "Sunday 20 December 2026",
      "recurrence": "",
      "time": "",
      "cost": "",
      "organizer": "",
      "contact": "",
      "description": "A one-off that has already happened.",
      "source_url": "https://example.org/old",
      "verified_on": "2026-12-04",
      "country": "India",
      "state": "Telangana"
    },
    {
      "title": "Weekly Gita Classes",
      "category": "Classes",
      "city": "Seattle",
      "area": "Bothell",
      "venue": "HTCC",
      "address": "",
      "dates": "",
      "recurrence": "Weekly on Wednesdays",
      "time": "7:00 PM",
      "cost": "",
      "organizer": "HTCC",
      "contact": "425-483-7115",
      "description": "Weekly classes.",
      "source_url": "https://example.org/classes",
      "verified_on": "2026-12-05",
      "country": "United States",
      "state": "Washington"
    }
  ]
}
''';

void main() {
  final now = DateTime(2026, 12, 24); // before the Padi Puja ends, after the one-off

  test('feed parses; the past one-off is dropped, recurring and current stay', () {
    final events = parseEventsFeed(_feed, now: now);
    expect(events.map((e) => e.title), ['Maha Padi Puja', 'Weekly Gita Classes']);
  });

  test('date ranges parse from the published display formats', () {
    final events = jsonDecodeEvents(_feed);
    final padi = events.first;
    expect(padi.startDate, DateTime(2026, 11, 25));
    expect(padi.endDate, DateTime(2027, 1, 14));
    expect(padi.isPast(now), isFalse);
    final oneOff = events[1];
    expect(oneOff.startDate, DateTime(2026, 12, 20));
    expect(oneOff.isPast(now), isTrue);
    final weekly = events[2];
    expect(weekly.startDate, isNull, reason: 'a recurring line has no fixed date');
    expect(weekly.isPast(DateTime(2030, 1, 1)), isFalse, reason: 'recurring listings never expire in-app');
    expect(weekly.calendarUri, isNull);
  });

  test('phones come out of the mixed contact line; emails do not', () {
    final events = jsonDecodeEvents(_feed);
    expect(events.first.phones, ['+91 77290 03004']);
    expect(events.first.callUri.toString(), 'tel:+917729003004');
    expect(events.first.whatsappUri.toString(), startsWith('https://wa.me/917729003004'));
    expect(events[2].phones, ['425-483-7115']);
    expect(events[1].firstPhone, isNull);
    expect(events[1].callUri, isNull);
  });

  test('calendar link is an all-day Google Calendar template', () {
    final padi = jsonDecodeEvents(_feed).first;
    final uri = padi.calendarUri!;
    expect(uri.host, 'calendar.google.com');
    expect(uri.queryParameters['dates'], '20261125/20270115');
    expect(uri.queryParameters['text'], 'Maha Padi Puja');
  });

  test('repository: refresh caches, cache serves offline, bad body keeps the old copy', () async {
    SharedPreferences.setMockInitialValues({});
    var body = _feed;
    final repo = EventsRepository(fetcher: (_) async => body);
    final fresh = await repo.refresh(now: now);
    expect(fresh.length, 2);

    final offline = EventsRepository(fetcher: (_) async => throw Exception('no network'));
    expect((await offline.cached(now: now))!.length, 2, reason: 'offline shows the last copy');

    body = 'not json';
    await expectLater(repo.refresh(now: now), throwsA(anything));
    expect((await repo.cached(now: now))!.length, 2, reason: 'a bad download never replaces the cache');
    expect(jsonEncode(EventsRepository.feedUrl.host), '"kalpamapp.com"');
  });
}
