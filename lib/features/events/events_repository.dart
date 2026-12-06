import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import 'kalpam_event.dart';

/// Fetches the hosted Events feed and keeps the last good copy on the
/// device, so the tab works offline with the previous list (build 28).
/// The feed itself is a static file published with the Kalpam website —
/// the app bundles no event data.
typedef FeedFetcher = Future<String> Function(Uri url);

class EventsRepository {
  EventsRepository({FeedFetcher? fetcher}) : _fetcher = fetcher ?? _httpGet;

  static final Uri feedUrl = Uri.parse('https://kalpamapp.com/events-feed.json');
  static const _cacheKey = 'events_feed_v1';

  final FeedFetcher _fetcher;

  static Future<String> _httpGet(Uri url) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await client.getUrl(url);
      final res = await req.close();
      if (res.statusCode != 200) {
        throw HttpException('events feed HTTP ${res.statusCode}', uri: url);
      }
      return await res.transform(const Utf8Decoder()).join();
    } finally {
      client.close();
    }
  }

  /// The last downloaded copy, or null when the feed has never loaded.
  Future<List<KalpamEvent>?> cached({DateTime? now}) async {
    final prefs = await SharedPreferences.getInstance();
    final body = prefs.getString(_cacheKey);
    if (body == null || body.isEmpty) return null;
    try {
      return parseEventsFeed(body, now: now);
    } catch (_) {
      return null;
    }
  }

  /// Downloads the feed, replaces the cached copy and returns the events.
  Future<List<KalpamEvent>> refresh({DateTime? now}) async {
    final body = await _fetcher(feedUrl);
    final events = parseEventsFeed(body, now: now); // throws on a bad body
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_cacheKey, body);
    return events;
  }
}
