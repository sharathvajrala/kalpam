/// Temples tab (build 1.2.0): the great temples, from the hosted feed.
///
/// Facts come from the feed (official sources only, each entry stamped
/// with its verified date); the tab renders the freshest copy it has —
/// the live feed when reachable, the on-device cache offline. Kalpam
/// lists; it does not organize or book.
library;

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/theme.dart';
import 'temple.dart';
import 'temple_detail_screen.dart';
import 'temples_repository.dart';

class TemplesScreen extends StatefulWidget {
  const TemplesScreen({super.key, this.repository});

  /// Test seam.
  final TemplesRepository? repository;

  @override
  State<TemplesScreen> createState() => _TemplesScreenState();
}

class _TemplesScreenState extends State<TemplesScreen> {
  late final TemplesRepository _repo = widget.repository ?? TemplesRepository();
  TemplesFeed? _feed;
  bool _failed = false;

  /// The country filter (build 1.2.0): null shows every country — the
  /// "All" chip — mirroring the Events tab's chip row.
  String? _country;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final cached = await _repo.loadCached();
    if (!mounted) return;
    if (cached != null) setState(() => _feed = cached);
    final fresh = await _repo.refresh();
    if (!mounted) return;
    if (fresh != null) {
      setState(() {
        _feed = fresh;
        _failed = false;
      });
    } else if (cached == null) {
      setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final tt = Theme.of(context).textTheme;
    final feed = _feed;
    final countries = {for (final t in feed?.temples ?? const <Temple>[]) if (t.country.isNotEmpty) t.country}.toList();
    countries.sort();
    final shown = feed == null
        ? const <Temple>[]
        : [for (final t in feed.temples) if (_country == null || t.country == _country) t];
    return SafeArea(
      child: ListView(
        padding: EdgeInsets.fromLTRB(16, 8, 16, app.elderMode ? 120 : 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
            child: Bi((l) => l.tabTemples, style: tt.headlineMedium?.copyWith(color: K.maroon)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
            child: Bi((l) => l.templesDisclaimer, style: tt.bodyMedium?.copyWith(color: K.saffron)),
          ),
          if (feed != null && countries.length > 1) ...[
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      key: const ValueKey('temples-country-all'),
                      label: Text(context.l.templesAllCountries),
                      selected: _country == null,
                      onSelected: (_) => setState(() => _country = null),
                    ),
                  ),
                  for (final c in countries)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        key: ValueKey('temples-country-$c'),
                        label: Text(c),
                        selected: c == _country,
                        onSelected: (_) => setState(() => _country = c),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (feed == null && !_failed)
            const Padding(padding: EdgeInsets.only(top: 48), child: Center(child: CircularProgressIndicator(color: K.gold)))
          else if (feed == null)
            Padding(
              padding: const EdgeInsets.only(top: 32),
              child: Column(children: [
                Text(context.l.templesLoadFailed, textAlign: TextAlign.center, style: tt.bodyLarge),
                const SizedBox(height: 12),
                FilledButton(
                  key: const Key('temples-retry'),
                  onPressed: () {
                    setState(() => _failed = false);
                    _load();
                  },
                  child: Text(context.l.eventsRetry),
                ),
              ]),
            )
          else
            for (final t in shown) ...[
              _TempleCard(temple: t, now: templeLocalNow()),
              const SizedBox(height: 14),
            ],
        ],
      ),
    );
  }
}

class _TempleCard extends StatelessWidget {
  const _TempleCard({required this.temple, required this.now});
  final Temple temple;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final l = context.l;
    final open = temple.openNow(now);
    final wait = temple.firstWait;
    final from = temple.darshanFromLocal;
    final season = temple.seasonNote;
    return Card(
      key: ValueKey('temple-card-${temple.id}'),
      clipBehavior: Clip.antiAlias,
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: InkWell(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => TempleDetailScreen(temple: temple))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(height: 218, width: double.infinity, child: _hero(context, open: open, wait: wait)),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              BiL(temple.name, style: tt.titleLarge?.copyWith(color: K.maroon, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text('${context.t(temple.city)} · ${context.t(temple.state)}', style: tt.bodyMedium?.copyWith(color: K.saffron, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(context.t(temple.famousFor), style: tt.bodyMedium?.copyWith(color: K.inkSoft), maxLines: 2, overflow: TextOverflow.ellipsis),
              if (season != null) ...[
                const SizedBox(height: 10),
                Container(
                  key: ValueKey('temple-season-${temple.id}'),
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: K.gold.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(12), border: Border.all(color: K.gold)),
                  child: Text(context.t(season), style: tt.bodyMedium?.copyWith(color: K.maroonDeep, fontWeight: FontWeight.w600), maxLines: 3, overflow: TextOverflow.ellipsis),
                ),
              ],
              if (from != null) ...[
                const SizedBox(height: 10),
                _chip(context, Icons.confirmation_number_outlined, from.amount == 0 ? l.templesFree : l.templesDarshanFrom(formatTemplePrice(from.amount, from.currency))),
              ],
            ]),
          ),
        ]),
      ),
    );
  }

  /// The tall photo with a deepening scrim at its foot and the live
  /// status as frosted-glass chips over the photo (mockup v2). A temple
  /// whose photo is missing or fails to load gets the designed gradient
  /// hero with the gopuram glyph — never a deity plate (founder ruling,
  /// 7 Dec 2026: the display picture is the temple, not the god).
  Widget _hero(BuildContext context, {required bool? open, required WaitTime? wait}) {
    final l = context.l;
    return Stack(fit: StackFit.expand, children: [
      _heroPhoto(context),
      const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Color(0xB33E0A17)], stops: [0.55, 1]),
        ),
      ),
      Positioned(
        left: 12,
        right: 12,
        bottom: 12,
        child: Wrap(spacing: 8, runSpacing: 8, children: [
          if (open != null)
            _glassChip(open ? Icons.check_circle_outline : Icons.schedule_outlined, open ? l.templesOpenNow : l.templesClosedNow),
          if (wait != null) _glassChip(Icons.hourglass_bottom_outlined, '${l.templesWaitLabel}: ${context.t(wait.weekday)}'),
        ]),
      ),
    ]);
  }

  Widget _heroPhoto(BuildContext context) {
    final url = temple.heroImage;
    if (url != null) {
      return Image.network(
        url,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _gradientHero(),
        loadingBuilder: (c, child, p) => p == null ? child : _gradientHero(),
      );
    }
    return _gradientHero();
  }

  Widget _gradientHero() => Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [K.maroonDeep, K.maroon, K.saffron]),
        ),
        child: Stack(children: [
          Positioned(
            right: -18,
            bottom: -22,
            child: Icon(Icons.temple_hindu_outlined, color: K.goldSoft.withValues(alpha: 0.18), size: 170),
          ),
          Center(child: Icon(Icons.temple_hindu_outlined, color: K.goldSoft.withValues(alpha: 0.9), size: 68)),
        ]),
      );

  Widget _glassChip(IconData icon, String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Colors.white.withValues(alpha: 0.4)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 15, color: Colors.white),
          const SizedBox(width: 5),
          Flexible(
            child: Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ]),
      );

  Widget _chip(BuildContext context, IconData icon, String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: K.card,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: K.gold.withValues(alpha: 0.7)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 15, color: K.maroon),
          const SizedBox(width: 5),
          Flexible(
            child: Text(label,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: K.maroonDeep),
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
          ),
        ]),
      );
}
