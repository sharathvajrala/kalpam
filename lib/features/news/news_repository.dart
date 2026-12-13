/// Loads the hosted Temple News feed, caching the last good copy
/// on-device.
///
/// Same pattern as the Events and Temples feeds: the feed lives on the
/// app's own website so new stories publish without an app update; the
/// app renders the freshest copy it has and falls back to the cache
/// offline. A malformed or empty download never replaces a good cache.
library;

import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import 'temple_news_item.dart';

class NewsRepository {
  NewsRepository({HttpClient Function()? clientFactory, this.feedUrl = defaultFeedUrl})
      : _clientFactory = clientFactory ?? HttpClient.new;

  static const defaultFeedUrl = 'https://kalpamapp.com/news-feed.json';
  static const _cacheKey = 'news_feed_v1';

  final HttpClient Function() _clientFactory;
  final String feedUrl;

  Future<NewsFeed?> loadCached() async {
    final prefs = await SharedPreferences.getInstance();
    final body = prefs.getString(_cacheKey);
    return body == null ? null : NewsFeed.tryParse(body);
  }

  /// Fetches the live feed; on success the cache is replaced and the
  /// fresh feed returned. Any failure returns null (the caller keeps
  /// showing the cache).
  Future<NewsFeed?> refresh() async {
    final body = await _fetch();
    if (body == null) return null;
    final feed = NewsFeed.tryParse(body);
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
