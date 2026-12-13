/// One temple, in full (build 1.2.0): darshanam hours and types with
/// their typical waits, sevas with prices, prasadam, and the practical
/// notes — every figure from the temple's official sources, stamped
/// with the date it was verified. Booking happens only on the temple's
/// official site, via the button at the bottom.
library;

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/app_scope.dart';
import '../../app/theme.dart';
import '../news/temple_news_strip.dart';
import 'temple.dart';

class TempleDetailScreen extends StatelessWidget {
  const TempleDetailScreen({super.key, required this.temple});
  final Temple temple;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final l = context.l;
    final keys = {for (final s in ['darshanam', 'sevas', 'prasadam', 'good']) s: GlobalKey()};
    final sections = <(String, String, Widget)>[
      ('darshanam', l.templesDarshanam, _darshanam(context)),
      if (temple.sevas.isNotEmpty) ('sevas', l.templesSevas, _sevas(context)),
      if (temple.prasadam.isNotEmpty) ('prasadam', l.templesPrasadam, _prasadam(context)),
      ('good', l.templesGoodToKnow, _goodToKnow(context)),
    ];
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 250,
            pinned: true,
            backgroundColor: K.maroonDeep,
            foregroundColor: K.goldSoft,
            flexibleSpace: FlexibleSpaceBar(background: _heroStack(context)),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Wrap(spacing: 8, children: [
                for (final (id, label, _) in sections)
                  ActionChip(
                    key: ValueKey('temple-pill-$id'),
                    label: Text(label),
                    onPressed: () {
                      final c = keys[id]?.currentContext;
                      if (c != null) Scrollable.ensureVisible(c, duration: const Duration(milliseconds: 350), alignment: 0.05);
                    },
                  ),
              ]),
            ),
          ),
          if (temple.nextSeva(templeLocalNow()) case final next?) SliverToBoxAdapter(child: _nextSevaStrip(context, next)),
          // This temple's latest news from the hosted News feed
          // (build 1.2.4); renders nothing when the feed holds no
          // item for this temple.
          SliverToBoxAdapter(child: TempleNewsStrip(templeId: temple.id)),
          for (final (id, label, body) in sections)
            SliverToBoxAdapter(
              child: Padding(
                key: keys[id],
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, style: tt.titleLarge?.copyWith(color: K.maroon, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  body,
                ]),
              ),
            ),
          SliverToBoxAdapter(child: _cta(context)),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              child: Text(_stamp(context), key: const Key('temple-verified-stamp'), textAlign: TextAlign.center, style: tt.bodySmall?.copyWith(color: K.saffron)),
            ),
          ),
        ],
      ),
    );
  }

  /// The gold Next Seva strip (mockup v2): the next seva to begin by
  /// the temple's own published start times, with its time as published.
  Widget _nextSevaStrip(BuildContext context, ({Seva seva, bool tomorrow}) next) {
    final tt = Theme.of(context).textTheme;
    final seva = next.seva;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: Container(
        key: const Key('temple-next-seva'),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [K.goldBright, K.gold]),
          borderRadius: BorderRadius.circular(14),
          boxShadow: [BoxShadow(color: K.gold.withValues(alpha: 0.35), blurRadius: 10, offset: const Offset(0, 3))],
        ),
        child: Row(children: [
          const Icon(Icons.notifications_active_outlined, color: K.maroonDeep, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.l.templesNextSeva, style: tt.labelLarge?.copyWith(color: K.maroonDeep, fontWeight: FontWeight.w800, letterSpacing: 0.4)),
              Text(
                '${context.t(seva.name)}${seva.time != null ? ' · ${context.t(seva.time!)}' : ''}',
                style: tt.bodyMedium?.copyWith(color: K.maroonDeep, fontWeight: FontWeight.w700),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  String _stamp(BuildContext context) {
    final l = context.l;
    final date = temple.lastVerified;
    final host = temple.sources.isNotEmpty ? Uri.tryParse(temple.sources.first.url)?.host ?? '' : (Uri.tryParse(temple.officialUrl ?? '')?.host ?? '');
    return host.isEmpty ? l.templesVerifiedOn(date) : '${l.templesVerifiedOn(date)} · $host';
  }

  Widget _heroStack(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final open = temple.openNow(templeLocalNow());
    final wait = temple.firstWait;
    return Stack(fit: StackFit.expand, children: [
      _heroImage(context),
      Container(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, K.maroonDeep.withValues(alpha: 0.88)], stops: const [0.45, 1]))),
      Positioned(
        left: 16,
        right: 16,
        bottom: 14,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          BiL(temple.name, style: tt.headlineSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w800), secondaryColor: K.goldSoft),
          const SizedBox(height: 4),
          Text('${context.t(temple.deity)} · ${context.t(temple.city)}, ${context.t(temple.state)}', style: tt.bodyMedium?.copyWith(color: K.goldSoft)),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (open != null) _glassChip(open ? Icons.check_circle_outline : Icons.schedule_outlined, open ? context.l.templesOpenNow : context.l.templesClosedNow),
            if (wait != null) _glassChip(Icons.hourglass_bottom_outlined, '${context.l.templesWaitLabel}: ${context.t(wait.weekday)}'),
            if (temple.darshanFromLocal case final from?)
              _glassChip(Icons.confirmation_number_outlined, from.amount == 0 ? context.l.templesFree : context.l.templesDarshanFrom(formatTemplePrice(from.amount, from.currency))),
            if (temple.imageCredit != null) _glassChip(Icons.photo_camera_outlined, temple.imageCredit!),
          ]),
        ]),
      ),
    ]);
  }

  Widget _glassChip(IconData icon, String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(999), border: Border.all(color: Colors.white.withValues(alpha: 0.35))),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 15, color: Colors.white),
          const SizedBox(width: 5),
          Flexible(child: Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.white), overflow: TextOverflow.ellipsis)),
        ]),
      );

  Widget _heroImage(BuildContext context) {
    final url = temple.heroImage;
    if (url != null) {
      return Image.network(url, fit: BoxFit.cover, errorBuilder: (_, _, _) => _gradientHero());
    }
    return _gradientHero();
  }

  /// The designed fallback hero: temple gradient + gopuram glyph. A
  /// missing photo never falls back to a deity plate (founder ruling,
  /// 7 Dec 2026: the display picture is the temple, not the god).
  Widget _gradientHero() => Container(
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [K.maroonDeep, K.maroon, K.saffron])),
        child: Stack(children: [
          Positioned(
            right: -18,
            bottom: -22,
            child: Icon(Icons.temple_hindu_outlined, color: K.goldSoft.withValues(alpha: 0.18), size: 190),
          ),
          const Center(child: Icon(Icons.temple_hindu_outlined, color: K.goldSoft, size: 76)),
        ]),
      );

  // ---------------------------------------------------------- darshanam

  Widget _darshanam(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final l = context.l;
    final season = temple.seasonNote;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (season != null)
        Container(
          key: const Key('temple-season-note'),
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(color: K.gold.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(12), border: Border.all(color: K.gold)),
          child: Text(context.t(season), style: tt.bodyMedium?.copyWith(color: K.maroonDeep, fontWeight: FontWeight.w600)),
        ),
      if (temple.hours.isNotEmpty) ...[
        Text(l.templesDarshanHours, style: tt.titleMedium?.copyWith(color: K.maroon)),
        const SizedBox(height: 6),
        for (final b in temple.hours)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${context.t(b.days)}: ${b.windows.join(',  ')}', style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
              for (final br in b.breaks)
                Text('${br.window}${br.note != null ? ' — ${context.t(br.note!)}' : ''}', style: tt.bodyMedium?.copyWith(color: K.saffron)),
              if (b.note != null) Text(context.t(b.note!), style: tt.bodyMedium?.copyWith(color: Colors.black54)),
            ]),
          ),
        const SizedBox(height: 8),
      ],
      for (final t in temple.types) ...[
        Card(
          key: ValueKey('darshan-type-${t.name.en}'),
          margin: const EdgeInsets.only(bottom: 10),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(context.t(t.name), style: tt.titleMedium?.copyWith(color: K.maroon, fontWeight: FontWeight.w700))),
                Text(
                  templeItemPrice(priceINR: t.priceINR, priceUnverified: t.priceUnverified, priceLocal: t.priceLocal, currency: t.currency, freeLabel: l.templesFree, seeOfficialLabel: l.templesSeeOfficial),
                  style: tt.titleMedium?.copyWith(color: K.maroonDeep, fontWeight: FontWeight.w800),
                ),
              ]),
              if (t.waitTime != null) ...[
                const SizedBox(height: 10),
                _waitMeter(context, l.templesWeekday, context.t(t.waitTime!.weekday)),
                const SizedBox(height: 6),
                _waitMeter(context, l.templesWeekendFestival, context.t(t.waitTime!.weekend)),
                const SizedBox(height: 4),
                Text('${l.templesWaitLabel} · ${t.waitTime!.lastChecked}', style: tt.bodyMedium?.copyWith(color: Colors.black54)),
              ],
              if (t.reportingPoint != null) ...[
                const SizedBox(height: 8),
                Text(context.t(t.reportingPoint!), style: tt.bodyMedium),
              ],
              if (t.notes != null) ...[
                const SizedBox(height: 6),
                Text(context.t(t.notes!), style: tt.bodyMedium?.copyWith(color: Colors.black87)),
              ],
            ]),
          ),
        ),
      ],
    ]);
  }

  /// A wait range as a meter: the range's upper end against a 24 h day.
  Widget _waitMeter(BuildContext context, String label, String range) {
    final nums = RegExp(r'\d+').allMatches(range).map((m) => int.parse(m.group(0)!)).toList();
    final hi = nums.isEmpty ? 0 : nums.reduce((a, b) => a > b ? a : b);
    final frac = (hi / 24).clamp(0.0, 1.0);
    return Row(children: [
      SizedBox(width: 118, child: Text(label, style: Theme.of(context).textTheme.bodySmall)),
      Expanded(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(value: frac, minHeight: 8, backgroundColor: K.gold.withValues(alpha: 0.2), color: K.saffron),
        ),
      ),
      const SizedBox(width: 10),
      Text(range, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700)),
    ]);
  }

  // -------------------------------------------------------------- sevas

  Widget _sevas(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final l = context.l;
    return Card(
      margin: EdgeInsets.zero,
      child: Column(children: [
        for (final (i, s) in temple.sevas.indexed) ...[
          if (i > 0) const Divider(height: 1),
          ListTile(
            title: Text(context.t(s.name), style: tt.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
            subtitle: Text([
              if (s.time != null) context.t(s.time!),
              if (s.priceAsOf != null) 'price as of ${s.priceAsOf}',
              if (s.notes != null) context.t(s.notes!),
            ].join(' · ')),
            trailing: Text(
              '${templeItemPrice(priceINR: s.priceINR, priceUnverified: s.priceUnverified, priceLocal: s.priceLocal, currency: s.currency, freeLabel: l.templesFree, seeOfficialLabel: l.templesSeeOfficial)}${s.per == 'person' ? '\n${l.templesPerPerson}' : s.per == 'couple' ? '\n${l.templesPerCouple}' : ''}',
              textAlign: TextAlign.right,
              style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.w800, color: K.maroonDeep),
            ),
          ),
        ],
      ]),
    );
  }

  // ----------------------------------------------------------- prasadam

  Widget _prasadam(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final l = context.l;
    return Column(children: [
      for (final p in temple.prasadam)
        Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            leading: const Icon(Icons.cookie_outlined, color: K.maroon),
            title: Text(context.t(p.name), style: tt.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
            subtitle: p.where == null ? null : Text(context.t(p.where!)),
            trailing: Text(
              templeItemPrice(priceINR: p.priceINR, priceUnverified: p.priceUnverified, priceLocal: p.priceLocal, currency: p.currency, freeLabel: l.templesFree, seeOfficialLabel: l.templesSeeOfficial),
              style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.w800, color: K.maroonDeep),
            ),
          ),
        ),
    ]);
  }

  // --------------------------------------------------------- good to know

  Widget _goodToKnow(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final l = context.l;
    Widget tile(IconData icon, String title, String body) => Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            leading: Icon(icon, color: K.maroon),
            title: Text(title, style: tt.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
            subtitle: Text(body),
          ),
        );
    return Column(children: [
      if (temple.dressCode != null) tile(Icons.checkroom_outlined, l.templesDressCode, context.t(temple.dressCode!)),
      if (temple.bestTime != null) tile(Icons.wb_sunny_outlined, l.templesBestTime, context.t(temple.bestTime!)),
      if (temple.crowdNote != null) tile(Icons.groups_outlined, l.templesCrowdNote, context.t(temple.crowdNote!)),
      if (temple.phonesLockers != null) tile(Icons.phone_android_outlined, l.templesGoodToKnow, context.t(temple.phonesLockers!)),
      if (temple.specialQuotas.isNotEmpty) ...[
        Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 8),
          child: Align(alignment: Alignment.centerLeft, child: Text(l.templesSpecialQuotas, style: tt.titleMedium?.copyWith(color: K.maroon))),
        ),
        for (final q in temple.specialQuotas) tile(Icons.verified_outlined, context.t(q.name), context.t(q.details)),
      ],
      if (temple.releaseNote != null) tile(Icons.campaign_outlined, l.templesBookOfficial, context.t(temple.releaseNote!)),
      if (temple.phone != null) tile(Icons.call_outlined, l.eventsCall, temple.phone!),
    ]);
  }

  // ---------------------------------------------------------------- CTA

  Widget _cta(BuildContext context) {
    final url = temple.officialUrl;
    if (url == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [K.maroon, K.saffron]),
          borderRadius: BorderRadius.circular(16),
        ),
        child: FilledButton(
          key: const Key('temple-book-cta'),
          style: FilledButton.styleFrom(backgroundColor: Colors.transparent, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(54), shadowColor: Colors.transparent),
          onPressed: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
          child: Text(context.l.templesBookOfficial, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        ),
      ),
    );
  }
}
