import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/app_scope.dart';
import '../../app/theme.dart';
import '../../core/content/localized.dart';
import 'news_freshness.dart';
import 'news_repository.dart';
import 'temple_news_item.dart';

/// The News sub-tab inside Events (build 1.2.4): temple news from the
/// hosted feed. Every item is Dwarapalak-gathered from the temple's
/// official channels and summarised in our own words, in English and
/// Telugu; tapping an item opens the original source — Kalpam
/// summarises and links out, it never republishes. Opening this list
/// is the "read" that clears the sub-tab's freshness marker.
class NewsListView extends StatefulWidget {
  const NewsListView({super.key, this.repository, this.freshness, this.onRead});

  /// Injectable for tests; the app uses the hosted feed.
  final NewsRepository? repository;
  final NewsFreshnessStore? freshness;

  /// Called once this list has a feed on screen (the parent clears
  /// its "New" dot).
  final void Function()? onRead;

  @override
  State<NewsListView> createState() => _NewsListViewState();
}

class _NewsListViewState extends State<NewsListView> {
  late final NewsRepository _repo = widget.repository ?? NewsRepository();
  late final NewsFreshnessStore _fresh = widget.freshness ?? NewsFreshnessStore();
  NewsFeed? _feed;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final cached = await _repo.loadCached();
    if (!mounted) return;
    if (cached != null) {
      setState(() => _feed = cached);
      await _acknowledge(cached);
    }
    final fresh = await _repo.refresh();
    if (!mounted) return;
    if (fresh != null) {
      setState(() {
        _feed = fresh;
        _failed = false;
      });
      await _acknowledge(fresh);
    } else if (cached == null) {
      setState(() => _failed = true);
    }
  }

  /// Reading clears the marker: this edition is no longer new here.
  Future<void> _acknowledge(NewsFeed feed) async {
    await _fresh.establishIfFirstOpen(feed.editionKey);
    await _fresh.markRead(feed.editionKey);
    widget.onRead?.call();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final tt = Theme.of(context).textTheme;
    final feed = _feed;

    final header = <Widget>[
      Text(l.newsDisclaimer, style: tt.bodyMedium?.copyWith(color: K.inkSoft)),
      const SizedBox(height: 12),
    ];

    if (feed == null) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          ...header,
          const SizedBox(height: 36),
          Center(
            child: _failed
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(l.newsLoadFailed, style: tt.bodyLarge, textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: () {
                          setState(() => _failed = false);
                          _load();
                        },
                        child: Text(l.newsRetry),
                      ),
                    ],
                  )
                : const CircularProgressIndicator(),
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        ...header,
        if (feed.items.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Text(l.newsEmpty, textAlign: TextAlign.center, style: tt.bodyLarge),
          ),
        for (final (i, n) in feed.items.indexed) _NewsCard(key: ValueKey('news-item-$i'), item: n),
      ],
    );
  }
}

/// One news item: the temple it belongs to, the bilingual headline and
/// summary exactly as the feed carries them, and the source line. The
/// whole card opens the original source.
class _NewsCard extends StatelessWidget {
  const _NewsCard({super.key, required this.item});
  final TempleNewsItem item;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final tt = Theme.of(context).textTheme;
    final n = item;
    final date = n.dateValue;
    final meta = [
      if (date != null) fmtDate(context, date) else n.date,
      if (n.sourceName.isNotEmpty) n.sourceName,
    ].where((s) => s.isNotEmpty).join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GoldCard(
        padding: EdgeInsets.zero,
        child: InkWell(
          borderRadius: BorderRadius.circular(K.radius),
          onTap: n.sourceUrl.isEmpty ? null : () => launchUrl(Uri.parse(n.sourceUrl), mode: LaunchMode.externalApplication),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.temple_hindu_outlined, size: 16, color: K.saffron),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        n.temple,
                        style: tt.labelLarge?.copyWith(color: K.maroon, fontWeight: FontWeight.w700),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (meta.isNotEmpty)
                      Flexible(
                        child: Text(
                          meta,
                          style: tt.bodySmall?.copyWith(color: K.inkSoft),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                BiL(LocalizedText.bi(n.headlineEn, n.headlineTe), style: tt.titleMedium?.copyWith(color: K.maroonDeep, fontWeight: FontWeight.w700)),
                if (n.summaryEn.isNotEmpty || n.summaryTe.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  BiL(LocalizedText.bi(n.summaryEn, n.summaryTe), style: tt.bodyMedium),
                ],
                if (n.sourceUrl.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(l.newsSource, style: tt.labelLarge?.copyWith(color: K.saffron, fontWeight: FontWeight.w700)),
                      const SizedBox(width: 4),
                      const Icon(Icons.open_in_new_outlined, size: 15, color: K.saffron),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
