/// One item from the hosted Temple News feed (build 1.2.4).
///
/// The feed is a static JSON file published with the Kalpam website
/// (news-feed.json); every item was gathered by Dwarapalak from the
/// temple's official channels and summarised in our own words, in
/// English and Telugu, with a link to the original source. The app
/// renders the summaries and links out — it never republishes the
/// source's own text.
library;

import 'dart:convert';

class TempleNewsItem {
  const TempleNewsItem({
    required this.temple,
    required this.headlineEn,
    required this.headlineTe,
    required this.summaryEn,
    required this.summaryTe,
    required this.date,
    required this.sourceName,
    required this.sourceUrl,
  });

  /// The temple the item belongs to, as the feed names it — a display
  /// name ("Tirumala (TTD)"), NOT a Temples-feed slug. See
  /// [matchesTemple] for how the two are reconciled.
  final String temple;
  final String headlineEn;
  final String headlineTe;
  final String summaryEn;
  final String summaryTe;

  /// Publication date of the source item, ISO ("2026-12-13").
  final String date;
  final String sourceName;
  final String sourceUrl;

  factory TempleNewsItem.fromJson(Map<String, dynamic> j) {
    String s(String k) => (j[k] ?? '').toString().trim();
    return TempleNewsItem(
      temple: s('temple'),
      headlineEn: s('headline_en'),
      headlineTe: s('headline_te'),
      summaryEn: s('summary_en'),
      summaryTe: s('summary_te'),
      date: s('date'),
      sourceName: s('source_name'),
      sourceUrl: s('source_url'),
    );
  }

  DateTime? get dateValue => DateTime.tryParse(date);

  /// The item's stable identity, used by the on-device announcement
  /// marker: the source's date plus its URL (the headline stands in
  /// when a source URL is missing).
  String get identityKey => '$date|${sourceUrl.isNotEmpty ? sourceUrl : headlineEn}';

  static Set<String> _tokensOf(String s) {
    final noParens = s.replaceAll(RegExp(r'\([^)]*\)'), ' ');
    return noParens
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
        .split(' ')
        .where((w) => w.isNotEmpty)
        .toSet();
  }

  /// Whether this item belongs to the temple whose Temples-feed id is
  /// [templeId] ("kondagattu", "omaha-hindu-temple", …).
  ///
  /// The news feed names temples in prose while the Temples feed keys
  /// them by slug, so the match is: every token of the slug appears in
  /// the item's temple name, ignoring case, punctuation and the
  /// parenthesised body ("(TTD)"). Every slug in the feed carries at
  /// least one distinctive token (a place or the temple's own name),
  /// so a generic name cannot false-match. Items whose temple has no
  /// page in the Temples feed at all — Tiruchanoor and Tirupati in the
  /// first edition — match nothing and appear only in the News tab.
  bool matchesTemple(String templeId) {
    final keyTokens = templeId.split('-').where((w) => w.isNotEmpty).toSet();
    if (keyTokens.isEmpty) return false;
    final itemTokens = _tokensOf(temple);
    return keyTokens.every(itemTokens.contains);
  }
}

/// The week's Ghanta Naadam audio brief, linked from the feed's
/// `brief` block: one MP3 per language, published by Dwarapalak
/// alongside the feed. Absent from editions published before the
/// block existed — the dashboard player simply stays hidden then.
class NewsBrief {
  const NewsBrief({
    required this.teluguUrl,
    required this.englishUrl,
    required this.date,
    required this.teluguDuration,
    required this.englishDuration,
  });

  final String teluguUrl;
  final String englishUrl;

  /// The brief's edition date, ISO ("2026-12-13").
  final String date;

  /// Display durations ("2:11"), or empty when the feed doesn't say.
  final String teluguDuration;
  final String englishDuration;

  DateTime? get dateValue => DateTime.tryParse(date);

  String urlFor(String lang) => lang == 'te' ? teluguUrl : englishUrl;
  String durationFor(String lang) => lang == 'te' ? teluguDuration : englishDuration;

  /// Parses the block, tolerating the duration shapes a publisher
  /// might use: seconds as a number (131), a ready display string
  /// ("2:11"), per-language keys (`telugu_duration`) or a nested
  /// `durations` map. Null when the block is missing or carries no
  /// playable URL — a malformed brief never poisons the news list.
  static NewsBrief? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final j = raw.cast<String, dynamic>();
    String s(String k) => (j[k] ?? '').toString().trim();
    final teluguUrl = s('telugu_url');
    final englishUrl = s('english_url');
    if (teluguUrl.isEmpty && englishUrl.isEmpty) return null;
    final nested = j['durations'] is Map ? (j['durations'] as Map).cast<String, dynamic>() : const <String, dynamic>{};
    String dur(String key, String nestedKey) {
      final v = j[key] ?? nested[nestedKey] ?? nested[key];
      if (v is num) {
        final total = v.round();
        return '${total ~/ 60}:${(total % 60).toString().padLeft(2, '0')}';
      }
      return (v ?? '').toString().trim();
    }

    return NewsBrief(
      teluguUrl: teluguUrl,
      englishUrl: englishUrl,
      date: s('date'),
      teluguDuration: dur('telugu_duration', 'telugu'),
      englishDuration: dur('english_duration', 'english'),
    );
  }
}

/// The parsed news feed: items newest first (feed order kept between
/// items sharing a date), plus the feed's `generated` stamp and its
/// optional Ghanta Naadam `brief` block.
class NewsFeed {
  const NewsFeed({required this.items, required this.generated, this.brief});
  final List<TempleNewsItem> items;
  final String generated;
  final NewsBrief? brief;

  TempleNewsItem? get newest => items.isEmpty ? null : items.first;

  /// The edition's identity for the on-device freshness marker: the
  /// feed's generation stamp, the brief's date and the newest item's
  /// identity together — any new edition changes it.
  String get editionKey => [generated, brief?.date ?? '', newest?.identityKey ?? ''].join('|');

  /// Parses the hosted feed body, or returns null when the body is not
  /// a usable feed — the Temples feed's rule: a malformed or empty
  /// download never replaces a good cache. An item without a temple or
  /// an English headline is a malformed feed, not a story.
  static NewsFeed? tryParse(String body) {
    try {
      final j = jsonDecode(body);
      if (j is! Map) return null;
      final list = j['news'];
      if (list is! List || list.isEmpty) return null;
      final items = [
        for (final e in list)
          if (e is Map) TempleNewsItem.fromJson(e.cast<String, dynamic>()),
      ];
      if (items.length != list.length) return null;
      if (items.any((n) => n.temple.isEmpty || n.headlineEn.isEmpty)) return null;
      return NewsFeed(
        items: sortNewsNewestFirst(items),
        generated: (j['generated'] as String?) ?? '',
        brief: NewsBrief.tryParse(j['brief']),
      );
    } catch (_) {
      return null;
    }
  }
}

/// Newest first by the item's date; items sharing a date keep their
/// feed order (Dart's sort is not stable, so the index rides along).
/// An unparseable date sorts as the oldest.
List<TempleNewsItem> sortNewsNewestFirst(List<TempleNewsItem> items) {
  final decorated = [
    for (final (i, n) in items.indexed) (i, n),
  ];
  decorated.sort((a, b) {
    final da = a.$2.dateValue, db = b.$2.dateValue;
    if (da != null && db != null) {
      final c = db.compareTo(da);
      if (c != 0) return c;
    } else if (da == null && db != null) {
      return 1;
    } else if (da != null && db == null) {
      return -1;
    }
    return a.$1.compareTo(b.$1);
  });
  return [for (final d in decorated) d.$2];
}

/// The items belonging to one temple (by its Temples-feed id), in the
/// feed's newest-first order.
List<TempleNewsItem> newsForTemple(List<TempleNewsItem> items, String templeId) =>
    [for (final n in items) if (n.matchesTemple(templeId)) n];
