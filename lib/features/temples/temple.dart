/// One temple in the hosted Temples feed (build 1.2.0).
///
/// The feed (https://kalpamapp.com/temples-feed.json) is the source of
/// truth: every fact was verified against the temple's official sources
/// and carries `lastVerified`; wait times are the one labelled estimate
/// (multi-source typical ranges). Price semantics, per the feed schema:
/// `priceINR` null means free — UNLESS `priceUnverified` is set, when the
/// price could not be verified and the app must say "See official site",
/// never "Free".
library;

import '../../core/content/localized.dart';

typedef Json = Map<String, dynamic>;

LocalizedText _lt(Object? v) => v == null ? const LocalizedText.bi('', '') : LocalizedText.fromJson(v);
LocalizedText _pair(Object? en, Object? te) => LocalizedText.bi(en?.toString() ?? '', te?.toString() ?? en?.toString() ?? '');

class WaitTime {
  const WaitTime({required this.weekday, required this.weekend, required this.basis, required this.lastChecked});
  final LocalizedText weekday, weekend, basis;
  final String lastChecked;
  factory WaitTime.fromJson(Json j) => WaitTime(
        weekday: _pair(j['typicalWeekday'], j['typicalWeekdayTe']),
        weekend: _pair(j['typicalWeekendFestival'], j['typicalWeekendFestivalTe']),
        basis: _pair(j['basis'], j['basisTe']),
        lastChecked: (j['lastChecked'] as String?) ?? '',
      );
}

class DarshanType {
  const DarshanType({required this.name, required this.mode, required this.priceINR, required this.priceUnverified, required this.reportingPoint, required this.notes, required this.waitTime, this.priceLocal, this.currency});
  final LocalizedText name;
  final String mode;
  final int? priceINR;
  final bool priceUnverified;
  final LocalizedText? reportingPoint;
  final LocalizedText? notes;
  final WaitTime? waitTime;

  /// The verified price in the temple's own currency (build 1.2.0 feed
  /// extension): diaspora temples price in USD/GBP/…, carried as
  /// `priceLocal` + ISO `currency` because `priceINR` cannot hold them.
  /// Optional — feeds published before the extension simply lack them.
  final double? priceLocal;
  final String? currency;
  factory DarshanType.fromJson(Json j) => DarshanType(
        name: _lt(j['name']),
        mode: (j['mode'] as String?) ?? '',
        priceINR: (j['priceINR'] as num?)?.toInt(),
        priceUnverified: j['priceUnverified'] == true,
        reportingPoint: j['reportingPoint'] == null ? null : _pair(j['reportingPoint'], j['reportingPointTe']),
        notes: j['notes'] == null ? null : _lt(j['notes']),
        waitTime: j['waitTime'] == null ? null : WaitTime.fromJson((j['waitTime'] as Map).cast<String, dynamic>()),
        priceLocal: (j['priceLocal'] as num?)?.toDouble(),
        currency: j['currency'] as String?,
      );
}

class HoursBlock {
  const HoursBlock({required this.days, required this.windows, required this.breaks, required this.note});
  final LocalizedText days;
  final List<String> windows;
  final List<({String window, LocalizedText? note})> breaks;
  final LocalizedText? note;
  factory HoursBlock.fromJson(Json j) => HoursBlock(
        days: _pair(j['days'], j['daysTe']),
        windows: [for (final w in (j['windows'] as List?) ?? const []) w.toString()],
        breaks: [
          for (final b in ((j['breaks'] as List?) ?? const []).cast<Map>())
            (window: (b['window'] as String?) ?? '', note: b['note'] == null ? null : _lt(b['note'])),
        ],
        note: j['note'] == null ? null : _lt(j['note']),
      );
}

class Seva {
  const Seva({required this.name, required this.priceINR, required this.priceUnverified, required this.priceAsOf, required this.per, required this.time, required this.booking, required this.notes, this.priceLocal, this.currency});
  final LocalizedText name;
  final int? priceINR;
  final bool priceUnverified;
  final String? priceAsOf;
  final String? per;
  final LocalizedText? time;
  final String? booking;
  final LocalizedText? notes;

  /// Verified local-currency price (see [DarshanType.priceLocal]).
  final double? priceLocal;
  final String? currency;
  factory Seva.fromJson(Json j) => Seva(
        name: _lt(j['name']),
        priceINR: (j['priceINR'] as num?)?.toInt(),
        priceUnverified: j['priceUnverified'] == true,
        priceAsOf: j['priceAsOf'] as String?,
        per: j['per'] as String?,
        time: j['time'] == null ? null : _pair(j['time'], j['timeTe']),
        booking: j['booking'] as String?,
        notes: j['notes'] == null ? null : _lt(j['notes']),
        priceLocal: (j['priceLocal'] as num?)?.toDouble(),
        currency: j['currency'] as String?,
      );
}

class PrasadamItem {
  const PrasadamItem({required this.name, required this.priceINR, required this.priceUnverified, required this.where, this.priceLocal, this.currency});
  final LocalizedText name;
  final int? priceINR;
  final bool priceUnverified;
  final LocalizedText? where;

  /// Verified local-currency price (see [DarshanType.priceLocal]).
  final double? priceLocal;
  final String? currency;
  factory PrasadamItem.fromJson(Json j) => PrasadamItem(
        name: _pair(j['name'], j['nameTe']),
        priceINR: (j['priceINR'] as num?)?.toInt(),
        priceUnverified: j['priceUnverified'] == true,
        where: j['where'] == null ? null : _pair(j['where'], j['whereTe']),
        priceLocal: (j['priceLocal'] as num?)?.toDouble(),
        currency: j['currency'] as String?,
      );
}

class Temple {
  const Temple({
    required this.id,
    required this.name,
    required this.deity,
    required this.city,
    required this.district,
    required this.state,
    required this.famousFor,
    required this.heroImage,
    required this.imageCredit,
    required this.imageLicense,
    required this.lastVerified,
    required this.phone,
    required this.mapsUrl,
    required this.hours,
    required this.types,
    required this.sevas,
    required this.prasadam,
    required this.dressCode,
    required this.bestTime,
    required this.crowdNote,
    required this.phonesLockers,
    required this.specialQuotas,
    required this.officialUrl,
    required this.releaseNote,
    required this.sources,
    required this.country,
  });

  final String id;

  /// The temple's country, Events-style ("United States", "India", …),
  /// carried by the feed for the tab's country filter. Empty when a
  /// cached feed predates the field.
  final String country;
  final LocalizedText name, deity, city, district, state, famousFor;
  final String? heroImage, imageCredit, imageLicense, phone, mapsUrl;
  final String lastVerified;
  final List<HoursBlock> hours;
  final List<DarshanType> types;
  final List<Seva> sevas;
  final List<PrasadamItem> prasadam;
  final LocalizedText? dressCode, bestTime, crowdNote, phonesLockers;
  final List<({LocalizedText name, LocalizedText details})> specialQuotas;
  final String? officialUrl;
  final LocalizedText? releaseNote;
  final List<({String section, String url})> sources;

  factory Temple.fromJson(Json j) {
    final d = (j['darshanam'] as Map?)?.cast<String, dynamic>() ?? const {};
    final p = (j['practical'] as Map?)?.cast<String, dynamic>() ?? const {};
    final b = (j['booking'] as Map?)?.cast<String, dynamic>() ?? const {};
    return Temple(
      id: j['id'] as String,
      country: (j['country'] as String?) ?? '',
      name: _lt(j['name']),
      deity: _pair(j['deity'], j['deityTe']),
      city: _pair(j['city'], j['cityTe']),
      district: _pair(j['district'], j['districtTe']),
      state: _pair(j['state'], j['stateTe']),
      famousFor: _lt(j['famousFor']),
      heroImage: j['heroImage'] as String?,
      imageCredit: j['imageCredit'] as String?,
      imageLicense: j['imageLicense'] as String?,
      lastVerified: (j['lastVerified'] as String?) ?? '',
      phone: j['phone'] as String?,
      mapsUrl: j['mapsUrl'] as String?,
      hours: [for (final h in ((d['generalHours'] as List?) ?? const []).cast<Map>()) HoursBlock.fromJson(h.cast<String, dynamic>())],
      types: [for (final t in ((d['types'] as List?) ?? const []).cast<Map>()) DarshanType.fromJson(t.cast<String, dynamic>())],
      sevas: [for (final s in ((j['sevas'] as List?) ?? const []).cast<Map>()) Seva.fromJson(s.cast<String, dynamic>())],
      prasadam: [for (final s in ((j['prasadam'] as List?) ?? const []).cast<Map>()) PrasadamItem.fromJson(s.cast<String, dynamic>())],
      dressCode: p['dressCode'] == null ? null : _lt(p['dressCode']),
      bestTime: p['bestTime'] == null ? null : _lt(p['bestTime']),
      crowdNote: p['crowdNote'] == null ? null : _lt(p['crowdNote']),
      phonesLockers: p['phonesLockers'] == null ? null : _lt(p['phonesLockers']),
      specialQuotas: [
        for (final q in ((j['specialQuotas'] as List?) ?? const []).cast<Map>())
          (name: _lt(q['name']), details: _lt(q['details'])),
      ],
      officialUrl: b['officialUrl'] as String?,
      releaseNote: b['releaseNote'] == null ? null : _lt(b['releaseNote']),
      sources: [
        for (final s in ((j['sources'] as List?) ?? const []).cast<Map>())
          (section: (s['section'] as String?) ?? '', url: (s['url'] as String?) ?? ''),
      ],
    );
  }

  /// The cheapest darshan ticket (free counts as 0), for the card's
  /// price-from chip; null when no type carries a usable price.
  int? get darshanFromINR {
    int? best;
    for (final t in types) {
      final p = t.priceINR ?? (t.priceUnverified ? null : 0);
      if (p != null && (best == null || p < best)) best = p;
    }
    return best;
  }

  /// The same from-price in the temple's own currency: a type's
  /// verified `priceLocal` when the feed carries one, else its
  /// `priceINR` (currency INR), else free (0) unless unverified.
  /// All of a temple's types price in its country's currency, so the
  /// minimum is meaningful. Null when nothing is usable.
  ({double amount, String currency})? get darshanFromLocal {
    ({double amount, String currency})? best;
    for (final t in types) {
      final p = t.priceLocal != null
          ? (amount: t.priceLocal!, currency: t.currency ?? 'INR')
          : t.priceINR != null
              ? (amount: t.priceINR!.toDouble(), currency: 'INR')
              : t.priceUnverified
                  ? null
                  : (amount: 0.0, currency: t.currency ?? 'INR');
      if (p != null && (best == null || p.amount < best.amount)) best = p;
    }
    return best;
  }

  /// The first type's typical weekday wait (the card's wait chip).
  WaitTime? get firstWait {
    for (final t in types) {
      if (t.waitTime != null) return t.waitTime;
    }
    return null;
  }

  /// Start-of-window times (minutes past midnight) published in a
  /// seva's time text: the first clock time of each comma/and-separated
  /// segment ("05:30–06:00, 09:00–10:00" gives 05:30 and 09:00).
  static List<int> _sevaStarts(String timeEn) {
    final out = <int>[];
    for (final seg in timeEn.split(RegExp(r',|\band\b'))) {
      final m = RegExp(r'(\d{1,2}):(\d{2})\s*([AaPp][Mm])?').firstMatch(seg);
      if (m == null) continue;
      var h = int.parse(m.group(1)!);
      final min = int.parse(m.group(2)!);
      final mer = m.group(3)?.toUpperCase();
      if (mer != null) {
        if (h == 12) h = 0;
        if (mer == 'PM') h += 12;
      }
      if (h > 23 || min > 59) continue;
      out.add(h * 60 + min);
    }
    return out;
  }

  /// The next seva to begin, from the start times the temple itself
  /// publishes: the earliest start still ahead today at temple-local
  /// [now]; when today's sevas are all done, the earliest tomorrow
  /// (flagged). Null when no seva publishes a parseable start time —
  /// the app shows no strip rather than guessing.
  ({Seva seva, bool tomorrow})? nextSeva(DateTime now) {
    final at = now.hour * 60 + now.minute;
    ({Seva seva, int start})? later, earliest;
    for (final s in sevas) {
      final time = s.time;
      if (time == null) continue;
      for (final start in _sevaStarts(time.en)) {
        if (earliest == null || start < earliest.start) earliest = (seva: s, start: start);
        if (start > at && (later == null || start < later.start)) later = (seva: s, start: start);
      }
    }
    if (later != null) return (seva: later.seva, tomorrow: false);
    if (earliest != null) return (seva: earliest.seva, tomorrow: true);
    return null;
  }

  static const _weekdayNames = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

  /// Parses a plain weekday spec ("Daily", "All days", "Monday, Tuesday",
  /// "Monday–Saturday") into ISO weekdays; null for anything else
  /// (seasonal or festival blocks, whose state the app cannot compute).
  static Set<int>? _plainDays(String spec) {
    final s = spec.trim();
    if (s == 'Daily' || s == 'All days') return {1, 2, 3, 4, 5, 6, 7};
    int? dayOf(String token) {
      var t = token.trim();
      if (t.endsWith('s')) t = t.substring(0, t.length - 1);
      final i = _weekdayNames.indexOf(t);
      return i < 0 ? null : i + 1;
    }

    if (s.contains('–') || s.contains('-')) {
      final parts = s.split(RegExp('[–-]'));
      if (parts.length != 2) return null;
      final a = dayOf(parts[0]), b = dayOf(parts[1]);
      if (a == null || b == null) return null;
      final out = <int>{};
      var d = a;
      while (true) {
        out.add(d);
        if (d == b) break;
        d = d % 7 + 1;
      }
      return out;
    }
    final out = <int>{};
    for (final token in s.split(',')) {
      final d = dayOf(token);
      if (d == null) return null;
      out.add(d);
    }
    return out.isEmpty ? null : out;
  }

  static ({int start, int end})? _window(String w) {
    final parts = w.split('–');
    if (parts.length != 2) return null;
    int? mins(String t) {
      final p = t.trim().split(':');
      if (p.length != 2) return null;
      final h = int.tryParse(p[0]), m = int.tryParse(p[1]);
      return (h == null || m == null) ? null : h * 60 + m;
    }

    final s = mins(parts[0]), e = mins(parts[1]);
    if (s == null || e == null) return null;
    return (start: s, end: e <= s ? e + 1440 : e);
  }

  /// Whether darshanam is open at [now] (temple-local civil time),
  /// computed on-device from the plain weekday blocks: inside one of
  /// today's windows and outside every break. Null when the temple's
  /// hours are seasonal/festival-based or unpublished — the app shows
  /// no indicator rather than guessing.
  bool? openNow(DateTime now) {
    final matched = <HoursBlock>[];
    for (final b in hours) {
      final days = _plainDays(b.days.en);
      if (days != null && days.contains(now.weekday)) matched.add(b);
    }
    if (matched.isEmpty) return null;
    final m = now.hour * 60 + now.minute;
    bool inside(String w, int at) {
      final win = _window(w);
      if (win == null) return false;
      return (at >= win.start && at < win.end) || (at + 1440 >= win.start && at + 1440 < win.end);
    }

    var open = false;
    for (final b in matched) {
      if (b.windows.any((w) => inside(w, m))) {
        open = true;
        if (b.breaks.any((br) => inside(br.window, m))) open = false;
      }
    }
    return open;
  }

  /// The season note to surface prominently (Sabarimala): the note of the
  /// first hours block whose days are seasonal rather than plain
  /// weekdays, when the temple has no plain block at all.
  LocalizedText? get seasonNote {
    if (hours.any((b) => _plainDays(b.days.en) != null)) return null;
    for (final b in hours) {
      if (b.note != null) return b.note;
    }
    return null;
  }
}

/// Temple-local "now": every temple in the feed stands in India, so
/// open-now indicators are computed in IST regardless of where the
/// phone is. (A future non-India entry needs a feed timezone field.)
DateTime templeLocalNow() => DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));

/// The price line for a darshan type / seva / prasadam item, honouring
/// the feed's price semantics. [freeLabel] and [seeOfficialLabel] are the
/// caller's localized strings.
String templePriceLabel(int? priceINR, bool priceUnverified, {required String freeLabel, required String seeOfficialLabel}) {
  if (priceINR != null) return '₹$priceINR';
  return priceUnverified ? seeOfficialLabel : freeLabel;
}

/// A price in its own currency: the currency's symbol where one is in
/// everyday use, else the ISO code in front ("RM25"). Whole amounts
/// render without decimals, as the feed's ₹ prices always have.
String formatTemplePrice(num amount, String currency) {
  final a = amount == amount.roundToDouble() ? amount.toInt().toString() : amount.toStringAsFixed(2);
  const symbols = {'INR': '₹', 'USD': r'$', 'GBP': '£', 'EUR': '€', 'CAD': r'$', 'AUD': r'$', 'NZD': r'$', 'SGD': r'$'};
  final s = symbols[currency];
  return s != null ? '$s$a' : '$currency $a';
}

/// The price line for one priced item: its verified local-currency
/// price when the feed carries one, else the `priceINR` semantics of
/// [templePriceLabel] exactly as before.
String templeItemPrice({int? priceINR, bool priceUnverified = false, double? priceLocal, String? currency, required String freeLabel, required String seeOfficialLabel}) {
  if (priceLocal != null && currency != null) return formatTemplePrice(priceLocal, currency);
  return templePriceLabel(priceINR, priceUnverified, freeLabel: freeLabel, seeOfficialLabel: seeOfficialLabel);
}
