/// The latest-news strip on a temple's page (build 1.2.4): this
/// temple's recent items from the hosted News feed, newest first.
/// Renders nothing when the feed carries no news for the temple —
/// including temples the news feed names but the Temples feed has no
/// page for, whose items live only in the News sub-tab.
library;

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/app_scope.dart';
import '../../app/theme.dart';
import '../../core/content/localized.dart';
import 'news_repository.dart';
import 'temple_news_item.dart';

class TempleNewsStrip extends StatefulWidget {
  const TempleNewsStrip({super.key, required this.templeId, this.repository});

  /// The temple's Temples-feed id — the key news items match against.
  final String templeId;

  /// Injectable for tests; the app uses the hosted feed.
  final NewsRepository? repository;

  @override
  State<TempleNewsStrip> createState() => _TempleNewsStripState();
}

class _TempleNewsStripState extends State<TempleNewsStrip> {
  late final NewsRepository _repo = widget.repository ?? NewsRepository();
  List<TempleNewsItem> _items = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final cached = await _repo.loadCached();
    if (!mounted) return;
    if (cached != null) setState(() => _items = newsForTemple(cached.items, widget.templeId));
    final fresh = await _repo.refresh();
    if (!mounted) return;
    if (fresh != null) setState(() => _items = newsForTemple(fresh.items, widget.templeId));
  }

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty) return const SizedBox.shrink();
    final l = context.l;
    final tt = Theme.of(context).textTheme;
    final shown = _items.take(3).toList();
    return Padding(
      key: const Key('temple-news-strip'),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.newspaper_outlined, size: 18, color: K.maroon),
            const SizedBox(width: 8),
            Text(l.newsLatest, style: tt.titleMedium?.copyWith(color: K.maroon, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 8),
          for (final n in shown)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: K.ivoryDeep.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: n.sourceUrl.isEmpty ? null : () => launchUrl(Uri.parse(n.sourceUrl), mode: LaunchMode.externalApplication),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            BiL(LocalizedText.bi(n.headlineEn, n.headlineTe), style: tt.bodyMedium?.copyWith(color: K.maroonDeep, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 3),
                            Text(
                              [if (n.dateValue != null) fmtDate(context, n.dateValue!) else n.date, if (n.sourceName.isNotEmpty) n.sourceName].where((s) => s.isNotEmpty).join(' · '),
                              style: tt.bodySmall?.copyWith(color: K.inkSoft),
                            ),
                          ]),
                        ),
                        const SizedBox(width: 6),
                        const Icon(Icons.open_in_new_outlined, size: 15, color: K.saffron),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
