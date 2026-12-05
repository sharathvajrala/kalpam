import 'dart:convert';

/// One curated listing from the hosted Events feed (build 28).
///
/// The feed is a static JSON file published with the Kalpam website
/// (events-feed.json); every entry passed the Dwarapalak source gate
/// before it was added. The app never accepts user submissions.
class KalpamEvent {
  const KalpamEvent({
    required this.title,
    required this.category,
    required this.city,
    required this.area,
    required this.venue,
    required this.address,
    required this.dates,
    required this.recurrence,
    required this.time,
    required this.cost,
    required this.organizer,
    required this.contact,
    required this.description,
    required this.sourceUrl,
    required this.verifiedOn,
    required this.country,
    required this.state,
  });

  final String title;
  final String category;
  final String city;
  final String area;
  final String venue;
  final String address;

  /// Free-text date line as published ("20 December 2026 – 29 December
  /// 2026", "Every Pournami day", "2026-12-16", ...).
  final String dates;
  final String recurrence;
  final String time;
  final String cost;
  final String organizer;

  /// Free-text contact line: phone numbers, emails and landlines mixed.
  final String contact;
  final String description;
  final String sourceUrl;
  final String verifiedOn;
  final String country;
  final String state;

  factory KalpamEvent.fromJson(Map<String, dynamic> j) {
    String s(String k) => (j[k] ?? '').toString().trim();
    return KalpamEvent(
      title: s('title'),
      category: s('category'),
      city: s('city'),
      area: s('area'),
      venue: s('venue'),
      address: s('address'),
      dates: s('dates'),
      recurrence: s('recurrence'),
      time: s('time'),
      cost: s('cost'),
      organizer: s('organizer'),
      contact: s('contact'),
      description: s('description'),
      sourceUrl: s('source_url'),
      verifiedOn: s('verified_on'),
      country: s('country'),
      state: s('state'),
    );
  }

  /// Phone numbers found in the contact line, in order, display form.
  List<String> get phones {
    final out = <String>[];
    for (final part in contact.split(';')) {
      if (part.contains('@')) continue; // an email part, not a phone part
      for (final m in RegExp(r'\+?\d[\d\s().-]{6,}\d').allMatches(part)) {
        final raw = m.group(0)!.trim();
        if (raw.replaceAll(RegExp(r'\D'), '').length >= 7 && !out.contains(raw)) {
          out.add(raw);
        }
      }
    }
    return out;
  }

  String? get firstPhone => phones.isEmpty ? null : phones.first;

  /// Digits-only form for tel: and wa.me links.
  static String digitsOf(String phone) => phone.replaceAll(RegExp(r'\D'), '');

  Uri? get callUri {
    final p = firstPhone;
    return p == null ? null : Uri.parse('tel:+${digitsOf(p)}');
  }

  Uri? get whatsappUri {
    final p = firstPhone;
    if (p == null) return null;
    return Uri.parse('https://wa.me/${digitsOf(p)}?text=${Uri.encodeComponent('Namaste, I found "$title" on Kalpam and would like to know more.')}');
  }

  static const _months = {
    'january': 1, 'jan': 1, 'february': 2, 'feb': 2, 'march': 3, 'mar': 3,
    'april': 4, 'apr': 4, 'may': 5, 'june': 6, 'jun': 6, 'july': 7, 'jul': 7,
    'august': 8, 'aug': 8, 'september': 9, 'sep': 9, 'sept': 9,
    'october': 10, 'oct': 10, 'november': 11, 'nov': 11, 'december': 12, 'dec': 12,
  };

  /// Every calendar date mentioned in [dates], in order of appearance.
  /// Conservative: recurring lines ("Every Pournami day") yield nothing,
  /// so a recurring listing is never mistaken for a past one-off.
  List<DateTime> get mentionedDates {
    final out = <DateTime>[];
    void add(int y, int m, int d) {
      if (m >= 1 && m <= 12 && d >= 1 && d <= 31) out.add(DateTime(y, m, d));
    }

    for (final m in RegExp(r'(\d{4})-(\d{2})-(\d{2})').allMatches(dates)) {
      add(int.parse(m.group(1)!), int.parse(m.group(2)!), int.parse(m.group(3)!));
    }
    // "20 December 2026", "December 20th, 2026", "16 December" (year from a
    // later mention in the same line, else the current year). The (?!\d)
    // guards stop the month-first pattern from eating the first two digits
    // of a bare year ("November 2026" is not "November 20").
    final yearMatch = RegExp(r'\b(20\d{2})\b').allMatches(dates).toList();
    for (final m in RegExp(r'(\d{1,2})(?!\d)(?:st|nd|rd|th)?\s+([A-Za-z]+)\.?(?:\s*,?\s*(20\d{2}))?').allMatches(dates)) {
      final mon = _months[m.group(2)!.toLowerCase()];
      if (mon == null) continue;
      final y = m.group(3) != null ? int.parse(m.group(3)!) : (yearMatch.isEmpty ? DateTime.now().year : int.parse(yearMatch.last.group(1)!));
      add(y, mon, int.parse(m.group(1)!));
    }
    for (final m in RegExp(r'([A-Za-z]+)\.?\s+(\d{1,2})(?!\d)(?:st|nd|rd|th)?(?:\s*,?\s*(20\d{2}))?').allMatches(dates)) {
      final mon = _months[m.group(1)!.toLowerCase()];
      if (mon == null) continue;
      final y = m.group(3) != null ? int.parse(m.group(3)!) : (yearMatch.isEmpty ? DateTime.now().year : int.parse(yearMatch.last.group(1)!));
      add(y, mon, int.parse(m.group(2)!));
    }
    final unique = out.toSet().toList()..sort();
    return unique;
  }

  DateTime? get startDate => mentionedDates.isEmpty ? null : mentionedDates.first;
  DateTime? get endDate => mentionedDates.isEmpty ? null : mentionedDates.last;

  /// A one-off listing whose last mentioned date has passed. Recurring
  /// listings (a recurrence line, or no parseable date) are never "past".
  bool isPast(DateTime now) {
    if (recurrence.isNotEmpty) return false;
    final end = endDate;
    if (end == null) return false;
    final today = DateTime(now.year, now.month, now.day);
    return end.isBefore(today);
  }

  /// Google Calendar "add event" link (all-day), or null when no date in
  /// the listing can be parsed.
  Uri? get calendarUri {
    final start = startDate;
    if (start == null) return null;
    String f(DateTime d) =>
        '${d.year.toString().padLeft(4, '0')}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';
    final endExclusive = (endDate ?? start).add(const Duration(days: 1));
    final details = [description, if (recurrence.isNotEmpty) recurrence, 'Listed on Kalpam — Kalpam lists, does not organize.']
        .where((s) => s.isNotEmpty)
        .join('\n');
    final location = [venue, address].where((s) => s.isNotEmpty).join(', ');
    return Uri.parse('https://calendar.google.com/calendar/render?action=TEMPLATE'
        '&text=${Uri.encodeComponent(title)}'
        '&dates=${f(start)}/${f(endExclusive)}'
        '&details=${Uri.encodeComponent(details)}'
        '&location=${Uri.encodeComponent(location)}');
  }

  String get shareText {
    final when = [dates, recurrence, time].where((s) => s.isNotEmpty).join(' · ');
    final where = [venue, area, city].where((s) => s.isNotEmpty).join(', ');
    return [
      title,
      if (when.isNotEmpty) when,
      if (where.isNotEmpty) where,
      if (sourceUrl.isNotEmpty) sourceUrl,
      'via Kalpam',
    ].join('\n');
  }
}

/// Parses the hosted feed body. Past one-off listings are dropped here so
/// every consumer sees the same list; [now] is injectable for tests.
List<KalpamEvent> parseEventsFeed(String body, {DateTime? now}) {
  final decoded = jsonDecodeEvents(body);
  final at = now ?? DateTime.now();
  return [
    for (final e in decoded)
      if (!e.isPast(at)) e,
  ];
}

List<KalpamEvent> jsonDecodeEvents(String body) {
  final root = jsonDecode(body) as Map<String, dynamic>;
  final list = (root['events'] as List? ?? const []);
  return [
    for (final e in list)
      if (e is Map<String, dynamic>) KalpamEvent.fromJson(e),
  ];
}
