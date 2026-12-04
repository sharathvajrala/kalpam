import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/data/cities.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tzdata;

/// Data sanity for the expanded city list (Dec 2026). The first 30 entries
/// are the original hand-written list; the rest are generated from GeoNames
/// (CC BY 4.0). These tests pin the invariants the picker and the
/// Panchangam engine rely on.
void main() {
  setUpAll(() => tzdata.initializeTimeZones());

  test('list grew far beyond the original 30, originals all preserved', () {
    expect(cities.length, greaterThan(1800));
    const originalIds = [
      'hyderabad', 'vijayawada', 'visakhapatnam', 'tirupati', 'guntur',
      'warangal', 'rajahmundry', 'kakinada', 'nellore', 'kurnool',
      'karimnagar', 'nizamabad', 'anantapur', 'kadapa', 'chennai',
      'bengaluru', 'kochi', 'thiruvananthapuram', 'sabarimala', 'madurai',
      'coimbatore', 'mumbai', 'pune', 'delhi', 'kolkata', 'varanasi',
      'singapore', 'kuala_lumpur', 'dubai', 'doha',
    ];
    final ids = cities.map((c) => c.id).toSet();
    for (final id in originalIds) {
      expect(ids, contains(id), reason: 'original city $id must be preserved');
    }
    // cityById falls back to cities.first; that must stay Hyderabad.
    expect(cities.first.id, 'hyderabad');
  });

  test('ids are unique and well-formed', () {
    final seen = <String>{};
    for (final c in cities) {
      expect(seen.add(c.id), isTrue, reason: 'duplicate id ${c.id}');
      expect(c.id, matches(RegExp(r'^[a-z0-9_]+$')), reason: c.id);
    }
  });

  test('no duplicate places (same name, zone and coordinates)', () {
    final seen = <String>{};
    for (final c in cities) {
      final key = '${c.name.en.toLowerCase()}|${c.tzName}|${c.lat}|${c.lon}';
      expect(seen.add(key), isTrue, reason: 'duplicate place $key');
    }
  });

  test('coordinates are in range', () {
    for (final c in cities) {
      expect(c.lat, inInclusiveRange(-90, 90), reason: c.id);
      expect(c.lon, inInclusiveRange(-180, 180), reason: c.id);
    }
  });

  test('every tzName is a valid IANA zone and the fixed offset is its '
      'standard-time offset', () {
    // The Dart timezone package ships a partial database (345 locations):
    // a few valid IANA zones are absent from it. Those zones are pinned
    // here with their standard-time offsets (all are no-DST zones except
    // the two EU zones, whose standard offset is CET +60). A tzName that
    // is missing from BOTH the database and this table fails the test.
    const packageGaps = <String, int>{
      'Asia/Bahrain': 180,
      'Asia/Kuala_Lumpur': 480,
      'Asia/Kuwait': 180,
      'Asia/Muscat': 240,
      'Europe/Amsterdam': 60,
      'Europe/Stockholm': 60,
    };
    for (final c in cities) {
      int standard;
      try {
        final loc = tz.getLocation(c.tzName);
        final jan = tz.TZDateTime(loc, 2026, 1, 15).timeZoneOffset.inMinutes;
        final jul = tz.TZDateTime(loc, 2026, 7, 15).timeZoneOffset.inMinutes;
        standard = jan < jul ? jan : jul;
      } on Exception {
        final pinned = packageGaps[c.tzName];
        expect(pinned, isNotNull,
            reason: '${c.id}: tzName ${c.tzName} is not a known IANA zone');
        standard = pinned!;
      }
      expect(c.utcOffsetMin, standard,
          reason: '${c.id}: offset ${c.utcOffsetMin} != standard $standard '
              'for ${c.tzName}');
      expect(c.utcOffsetMin, inInclusiveRange(-720, 840), reason: c.id);
    }
  });

  test('founder-named coverage targets are present', () {
    final byId = {for (final c in cities) c.id: c};
    for (final id in [
      'nalgonda', 'hanamkonda', 'khammam', 'suryapet', 'karimnagar',
      'vijayawada', 'tirupati', 'amaravati', 'erie',
    ]) {
      expect(byId, contains(id), reason: '$id must be listed');
    }
    // 'erie' is Erie, Colorado (the founder's home town); Erie, PA is
    // listed separately as erie_pennsylvania.
    expect(byId['erie']!.tzName, 'America/Denver');
    expect(byId['nalgonda']!.name.en, 'Nalgonda');
    expect(byId['nalgonda']!.tzName, 'Asia/Kolkata');
  });

  test('picker search predicate narrows the full list correctly', () {
    // Same predicate as CityChooser: English substring or Telugu substring.
    List<String> search(String q) => cities
        .where((c) =>
            q.isEmpty ||
            c.name.en.toLowerCase().contains(q.toLowerCase()) ||
            c.name.of('te').contains(q))
        .map((c) => c.id)
        .toList();
    expect(search('warangal'), contains('warangal'));
    expect(search('nalgonda'), ['nalgonda']);
    expect(search('హైదరాబాదు'), contains('hyderabad'));
    expect(search('zzzz'), isEmpty);
    expect(search('nagar').length, lessThan(cities.length));
  });
}
