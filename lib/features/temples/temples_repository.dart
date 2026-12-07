/// Loads the hosted Temples feed, caching the last good copy on-device.
///
/// Same pattern as the Events feed (founder decision, 5 Dec 2026): the
/// feed lives on the app's own website so temple facts — timings, sevas,
/// prices — can be corrected without an app update; the app renders the
/// freshest copy it has and falls back to the cache offline. A malformed
/// or empty download never replaces a good cache.
library;

import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import 'temple.dart';

typedef Json = Map<String, dynamic>;

class TemplesFeed {
  const TemplesFeed({required this.temples, required this.generated});
  final List<Temple> temples;
  final String generated;

  static TemplesFeed? tryParse(String body) {
    try {
      final j = jsonDecode(body);
      if (j is! Map) return null;
      final list = j['temples'];
      if (list is! List || list.isEmpty) return null;
      final temples = [for (final e in list) Temple.fromJson((e as Map).cast<String, dynamic>())];
      // A temple without an id or a name is a malformed feed, not a
      // listing: refuse the whole download rather than render blanks.
      if (temples.any((t) => t.id.isEmpty || t.name.en.isEmpty)) return null;
      if (temples.isEmpty) return null;
      return TemplesFeed(temples: temples, generated: (j['generated'] as String?) ?? '');
    } catch (_) {
      return null;
    }
  }
}

class TemplesRepository {
  TemplesRepository({HttpClient Function()? clientFactory, this.feedUrl = defaultFeedUrl})
      : _clientFactory = clientFactory ?? HttpClient.new;

  static const defaultFeedUrl = 'https://kalpamapp.com/temples-feed.json';
  static const _cacheKey = 'temples_feed_v1';

  final HttpClient Function() _clientFactory;
  final String feedUrl;

  Future<TemplesFeed?> loadCached() async {
    final prefs = await SharedPreferences.getInstance();
    final body = prefs.getString(_cacheKey);
    return body == null ? null : TemplesFeed.tryParse(body);
  }

  /// Fetches the live feed; on success the cache is replaced and the
  /// fresh feed returned. Any failure returns null (the caller keeps
  /// showing the cache).
  Future<TemplesFeed?> refresh() async {
    final body = await _fetch();
    if (body == null) return null;
    final feed = TemplesFeed.tryParse(body);
    if (feed == null) return null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_cacheKey, body);
    return feed;
  }

  Future<String?> _fetch() async {
    final client = _clientFactory();
    try {
      final req = await client.getUrl(Uri.parse(feedUrl)).timeout(const Duration(seconds: 10));
      final res = await req.close().timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return null;
      return await res.transform(utf8.decoder).join().timeout(const Duration(seconds: 10));
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }
}
