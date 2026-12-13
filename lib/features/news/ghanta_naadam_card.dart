/// The Ghanta Naadam card at the top of the Today dashboard
/// (build 1.2.4): the week's temple-news brief, one tap to hear, in
/// Telugu (the default) or English. It reads the `brief` block of
/// the hosted News feed; editions published before the block existed
/// — and any offline first run — simply show no card. A "New" marker
/// rides the card until the edition is heard.
library;

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/theme.dart';
import '../../core/audio/audio_program.dart';
import '../../core/audio/kalpam_audio.dart';
import 'brief_program.dart';
import 'news_freshness.dart';
import 'news_repository.dart';
import 'temple_news_item.dart';

class GhantaNaadamCard extends StatefulWidget {
  const GhantaNaadamCard({super.key, this.repository, this.freshness, this.playerFactory});

  /// Injectable for tests; the app uses the hosted feed.
  final NewsRepository? repository;
  final NewsFreshnessStore? freshness;

  /// Test seam for the brief's audio backend.
  final TrackPlayer Function()? playerFactory;

  @override
  State<GhantaNaadamCard> createState() => _GhantaNaadamCardState();
}

class _GhantaNaadamCardState extends State<GhantaNaadamCard> {
  late final NewsRepository _repo = widget.repository ?? NewsRepository();
  late final NewsFreshnessStore _fresh = widget.freshness ?? NewsFreshnessStore();

  NewsFeed? _feed;

  /// The devotee's language for the brief: Telugu by default
  /// (founder decision, Dec 13, 2026).
  String _lang = 'te';

  BriefProgram? _program;
  String? _programLang;
  bool _isNew = false;
  bool _playFailed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final cached = await _repo.loadCached();
    if (!mounted) return;
    if (cached != null) await _apply(cached);
    final fresh = await _repo.refresh();
    if (!mounted) return;
    if (fresh != null) await _apply(fresh);
  }

  Future<void> _apply(NewsFeed feed) async {
    if (mounted) setState(() => _feed = feed);
    await _fresh.establishIfFirstOpen(feed.editionKey);
    final isNew = await _fresh.briefIsNew(feed.editionKey);
    if (mounted) setState(() => _isNew = isNew);
  }

  NewsBrief? get _brief => _feed?.brief;

  Future<void> _dropProgram() async {
    final p = _program;
    if (p == null) return;
    _program = null;
    _programLang = null;
    p.removeListener(_onProgram);
    if (identical(KalpamAudio.instance.program, p)) {
      await KalpamAudio.instance.detach(p);
    } else {
      await p.stop();
    }
    p.dispose();
  }

  void _onProgram() {
    if (mounted) setState(() {});
  }

  Future<void> _setLang(String lang) async {
    if (lang == _lang) return;
    final wasPlaying = _program?.playing ?? false;
    setState(() {
      _lang = lang;
      _playFailed = false;
    });
    if (_program != null) {
      await _dropProgram();
      if (wasPlaying) await _togglePlay();
    }
  }

  Future<void> _togglePlay() async {
    final brief = _brief;
    if (brief == null) return;
    if (_program != null && _programLang != _lang) await _dropProgram();
    var p = _program;
    if (p == null) {
      final url = brief.urlFor(_lang);
      if (url.isEmpty) return;
      p = BriefProgram(url: url, title: 'Ghanta Naadam', artist: 'Kalpam — Temple News', player: widget.playerFactory);
      _program = p;
      _programLang = _lang;
      p.addListener(_onProgram);
      await KalpamAudio.instance.attach(p);
    }
    if (p.playing) {
      await p.pause();
    } else {
      if (mounted) setState(() => _playFailed = false);
      await p.play();
      if (p.failed) {
        if (mounted) setState(() => _playFailed = true);
      } else {
        // Heard: this surface's freshness marker clears.
        final feed = _feed;
        if (feed != null) await _fresh.markHeard(feed.editionKey);
        if (mounted) setState(() => _isNew = false);
      }
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    final p = _program;
    if (p != null) {
      p.removeListener(_onProgram);
      // The program is disposed only once the service's stop has
      // landed (detach stops it; an unattached program stops itself).
      if (identical(KalpamAudio.instance.program, p)) {
        KalpamAudio.instance.detach(p).whenComplete(p.dispose);
      } else {
        p.stop().whenComplete(p.dispose);
      }
    }
    super.dispose();
  }

  static String _fmt(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final brief = _brief;
    if (brief == null) return const SizedBox.shrink();
    final l = context.l;
    final tt = Theme.of(context).textTheme;
    final p = _program;
    final playing = p?.playing ?? false;
    final loading = p?.loading ?? false;
    final feedDuration = brief.durationFor(_lang);
    final progress = p != null && p.duration > Duration.zero ? '${_fmt(p.position)} / ${_fmt(p.duration)}' : null;
    final dateLabel = brief.dateValue != null ? fmtDate(context, brief.dateValue!) : brief.date;
    return GoldCard(
      key: const Key('ghanta-naadam-card'),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: K.goldSoft.withValues(alpha: 0.6), shape: BoxShape.circle),
                child: const Icon(Icons.notifications_active_outlined, color: K.maroon, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(l.briefTitle, style: tt.titleMedium?.copyWith(color: K.maroon, fontWeight: FontWeight.w700)),
                        ),
                        if (_isNew)
                          Container(
                            key: const Key('brief-new-badge'),
                            margin: const EdgeInsets.only(left: 8),
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(color: K.saffron, borderRadius: BorderRadius.circular(20)),
                            child: Text(l.newsNew, style: tt.labelSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [dateLabel, if (feedDuration.isNotEmpty) feedDuration].where((s) => s.isNotEmpty).join(' · '),
                      style: tt.bodyMedium?.copyWith(color: K.inkSoft),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: K.maroon,
                shape: const CircleBorder(),
                child: InkWell(
                  key: const Key('brief-play-toggle'),
                  customBorder: const CircleBorder(),
                  onTap: _togglePlay,
                  child: SizedBox(
                    width: 52,
                    height: 52,
                    child: loading
                        ? const Padding(
                            padding: EdgeInsets.all(14),
                            child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                          )
                        : Icon(playing ? Icons.pause : Icons.play_arrow, color: Colors.white, size: 28),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              ChoiceChip(
                key: const Key('brief-lang-te'),
                label: const Text('తెలుగు'),
                selected: _lang == 'te',
                onSelected: (_) => _setLang('te'),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                key: const Key('brief-lang-en'),
                label: const Text('English'),
                selected: _lang == 'en',
                onSelected: (_) => _setLang('en'),
              ),
              if (progress != null)
                Expanded(
                  child: Text(
                    progress,
                    textAlign: TextAlign.right,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tt.bodySmall?.copyWith(color: K.inkSoft),
                  ),
                ),
            ],
          ),
          if (_playFailed) ...[
            const SizedBox(height: 8),
            Text(l.briefOffline, style: tt.bodySmall?.copyWith(color: K.saffron, fontWeight: FontWeight.w600)),
          ],
        ],
      ),
    );
  }
}
