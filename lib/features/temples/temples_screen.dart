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
            child: Bi((l) => l.templesDisclaimer, style: tt.bodySmall?.copyWith(color: K.saffron)),
          ),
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
            for (final t in feed.temples) ...[
              _TempleCard(temple: t, now: templeLocalNow()),
              const SizedBox(height: 14),
            ],
        ],
      ),
    );
  }
}

/// Plate fallbacks for temples whose feed entry has no licensed photo
/// yet (Tirumala): the god's own sanctum plate from the app.
const _plateFallback = {'tirumala': 'assets/plates/venkateswara.jpg'};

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
    final from = temple.darshanFromINR;
    final season = temple.seasonNote;
    return Card(
      key: ValueKey('temple-card-${temple.id}'),
      clipBehavior: Clip.antiAlias,
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: InkWell(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => TempleDetailScreen(temple: temple))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(height: 170, width: double.infinity, child: _hero(context)),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              BiL(temple.name, style: tt.titleMedium?.copyWith(color: K.maroon, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text('${context.t(temple.city)} · ${context.t(temple.state)}', style: tt.bodySmall?.copyWith(color: K.saffron)),
              if (season != null) ...[
                const SizedBox(height: 10),
                Container(
                  key: ValueKey('temple-season-${temple.id}'),
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: K.gold.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(12), border: Border.all(color: K.gold)),
                  child: Text(context.t(season), style: tt.bodySmall?.copyWith(color: K.maroonDeep, fontWeight: FontWeight.w600), maxLines: 3, overflow: TextOverflow.ellipsis),
                ),
              ],
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: [
                if (open != null)
                  _chip(
                    context,
                    open ? Icons.check_circle_outline : Icons.schedule_outlined,
                    open ? l.templesOpenNow : l.templesClosedNow,
                    highlight: open,
                  ),
                if (wait != null) _chip(context, Icons.hourglass_bottom_outlined, '${l.templesWaitLabel}: ${context.t(wait.weekday)}'),
                if (from != null)
                  _chip(context, Icons.confirmation_number_outlined, from == 0 ? l.templesFree : l.templesDarshanFrom('₹$from')),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _hero(BuildContext context) {
    final url = temple.heroImage;
    if (url != null) {
      return Image.network(
        url,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _heroFallback(context),
        loadingBuilder: (c, child, p) => p == null ? child : _heroFallback(context),
      );
    }
    return _heroFallback(context);
  }

  Widget _heroFallback(BuildContext context) {
    final plate = _plateFallback[temple.id];
    if (plate != null) {
      return Image.asset(plate, fit: BoxFit.cover, errorBuilder: (_, _, _) => _gradientHero(context));
    }
    return _gradientHero(context);
  }

  Widget _gradientHero(BuildContext context) => Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [K.maroonDeep, K.maroon, K.saffron]),
        ),
        child: Center(child: Icon(Icons.temple_hindu_outlined, color: K.goldSoft.withValues(alpha: 0.8), size: 64)),
      );

  Widget _chip(BuildContext context, IconData icon, String label, {bool highlight = false}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: highlight ? K.gold.withValues(alpha: 0.22) : K.card,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: K.gold.withValues(alpha: 0.7)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: K.maroon),
          const SizedBox(width: 5),
          Flexible(
            child: Text(label,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: K.maroonDeep),
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
          ),
        ]),
      );
}
