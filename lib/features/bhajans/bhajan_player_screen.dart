import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/theme.dart';
import '../../core/audio/audio_program.dart';
import '../../core/audio/god_label.dart';
import '../../core/audio/kalpam_audio.dart';
import '../../core/chant/chant_engine.dart';
import '../../core/content/localized.dart';
import '../../core/content/models.dart';
import '../../core/voice/recitation.dart';

/// One song in the Bhajans tab: a bhajan or a recorded stotra / keertana.
class _Song {
  _Song({required this.id, required this.title, required this.deityIds, required this.audio, this.lyrics, this.isChant = false});
  final String id;
  final LocalizedText title;
  final List<String> deityIds;
  final MediaRef audio;

  /// Only text supplied in `content/lyrics/<id>.md`; never sample lyrics.
  final SongLyrics? lyrics;

  /// A nama-japa chant: the one name, shown once per sung block.
  final bool isChant;
}

/// Bhajan player (founder's brief, 29 Nov 2026): the recording plays from
/// one tap. With no count chosen it loops seamlessly until the devotee
/// pauses or stops it; ×11 / ×21 / ×108 plays the song exactly that many
/// times and then stops, showing the current play ("3 / 11"). A song whose
/// text was supplied (content/lyrics, e.g. Harivarasanam) shows its exact
/// letters with the current verse following the audio, paced evenly by
/// verse; every other song shows title and god only. Runs in the audio
/// service, so it keeps playing with the phone locked.
class BhajanPlayerScreen extends StatefulWidget {
  const BhajanPlayerScreen({super.key, this.bhajanId, this.playlistIds, this.stotraId}) : assert(bhajanId != null || stotraId != null);
  final String? bhajanId;

  /// A recorded song from a god's stotras (Bhajans tab), played alone.
  final String? stotraId;

  /// The queue (e.g. the season playlist); defaults to just this bhajan.
  final List<String>? playlistIds;

  static const counts = [11, 21, 108];

  @override
  State<BhajanPlayerScreen> createState() => _BhajanPlayerScreenState();
}

class _BhajanPlayerScreenState extends State<BhajanPlayerScreen> {
  late final List<_Song> _items;
  late final PlaylistProgram _list;
  final _scroll = ScrollController();
  final _verseKeys = <GlobalKey>[];
  int _shownVerse = -1;
  int _shownSong = -1;
  bool _stopped = false;

  @override
  void initState() {
    super.initState();
    final app = AppScope.read(context);
    final repo = app.repo;
    var start = 0;
    if (widget.stotraId case final sid?) {
      final st = repo.stotras[sid]!;
      _items = [_Song(id: st.id, title: st.title, deityIds: st.deityIds, audio: st.sung, lyrics: st.songLyrics)];
    } else {
      final first = widget.bhajanId!;
      final ids = (widget.playlistIds ?? [first]).where(repo.bhajans.containsKey).toList();
      if (!ids.contains(first)) ids.insert(0, first);
      _items = [
        for (final id in ids)
          if (repo.bhajans[id] case final b?) _Song(id: b.id, title: b.title, deityIds: b.deityIds, audio: b.audio, lyrics: b.songLyrics, isChant: b.isChant),
      ];
      start = ids.indexOf(first);
    }
    String god(_Song s) => godLabel(repo, s.deityIds, app.lang);
    _list =
        PlaylistProgram(
            id: 'bhajans:${_items.map((s) => s.id).join(',')}',
            titles: [for (final s in _items) s.title.of(app.lang)],
            artists: [for (final s in _items) god(s)],
            start: start,
            build: (i) {
              final s = _items[i];
              final rec = Recitation.recordingFor(s.audio);
              if (rec != null) {
                return recordingProgram(
                  id: 'bhajan:${s.id}',
                  title: s.title.of(app.lang),
                  artist: god(s),
                  lang: app.lang,
                  asset: rec,
                  player: recordingPlayer,
                );
              }
              // Only recorded songs are listed; this stays silent if one ever lacks it.
              return ChantProgram(
                id: 'bhajan:${s.id}',
                engine: ChantEngine(
                  lines: [TextLine(id: 'title', script: s.title.of(app.lang), translit: '', meaning: const LocalizedText({}))],
                ),
                title: s.title.of(app.lang),
                artist: god(s),
                lang: app.lang,
              );
            },
          )
          // No count chosen: loops until the devotee stops it (founder decision, 29 Nov 2026).
          ..repeat = _items.length > 1 ? Repeat.all : Repeat.one
          ..addListener(_onChange);
    for (final _ in _items.expand((s) => s.lyrics?.verses ?? const <List<String>>[])) {
      _verseKeys.add(GlobalKey());
    }
    // One tap: the player opens already playing (founder decision, 29 Nov 2026).
    KalpamAudio.instance.attach(_list).then((_) {
      if (mounted && _list.current.usesRecording) KalpamAudio.instance.play();
    });
  }

  _Song get _song => _items[_list.queueIndex];

  int get _verse => _song.lyrics?.verseAt(_list.position, _list.duration) ?? -1;

  void _onChange() {
    if (!mounted) return;
    final v = _verse;
    if (v >= 0 && (v != _shownVerse || _list.queueIndex != _shownSong)) {
      _shownVerse = v;
      _shownSong = _list.queueIndex;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _verseKeys.isEmpty ? null : _verseKeys[_keyIndex(v)].currentContext;
        if (ctx != null && ctx.mounted) Scrollable.ensureVisible(ctx, alignment: 0.25, duration: const Duration(milliseconds: 450));
      });
      debugPrint('KALPAM_LYRICS ${_song.id} verse ${v + 1}/${_song.lyrics!.verses.length} at ${_list.position.inMilliseconds}ms');
    }
    setState(() {});
  }

  /// Index into [_verseKeys] of verse [v] of the current song.
  int _keyIndex(int v) {
    var k = 0;
    for (var i = 0; i < _list.queueIndex; i++) {
      k += _items[i].lyrics?.verses.length ?? 0;
    }
    return k + v;
  }

  void _toggle() {
    _stopped = false;
    _list.playing ? KalpamAudio.instance.pause() : KalpamAudio.instance.play();
  }

  /// Stop: the sound ends at once and the bhajan goes back to its start.
  Future<void> _stop() async {
    await KalpamAudio.instance.pause();
    await _list.seek(Duration.zero);
    debugPrint('KALPAM_STOP bhajan ${_list.current.id} stopped');
    if (mounted) setState(() => _stopped = true);
  }

  /// Loop (null) or exactly ×N plays; counting starts again from 1.
  void _setCount(int? n) {
    _list.passes = n;
    debugPrint('KALPAM_REPEAT ${_song.id} plays=${n ?? 'loop'}');
  }

  @override
  void dispose() {
    _list.removeListener(_onChange);
    _scroll.dispose();
    KalpamAudio.instance.detach(_list).whenComplete(_list.dispose);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final s = _song;
    final app = AppScope.of(context);
    final header = [
      const Icon(Icons.music_note, size: 72, color: K.gold),
      const SizedBox(height: 16),
      Text(
        s.title.of(app.lang),
        key: const ValueKey('bhajan-title'),
        textAlign: TextAlign.center,
        style: tt.headlineSmall?.copyWith(color: K.maroon, fontFamily: K.teluguSerif),
      ),
      const SizedBox(height: 8),
      Text(
        godLabel(app.repo, s.deityIds, app.lang),
        key: const ValueKey('bhajan-god'),
        textAlign: TextAlign.center,
        style: tt.titleMedium?.copyWith(color: K.inkSoft),
      ),
      if (s.isChant) ...[
        const SizedBox(height: 6),
        Text(
          app.lang == 'te'
              ? 'నామ జపం: ఒకే నామం, ${s.lyrics?.verses.length ?? 1} భాగాలుగా'
              : 'Chant: one name, sung in ${s.lyrics?.verses.length ?? 1} blocks',
          key: const ValueKey('bhajan-chant'),
          textAlign: TextAlign.center,
          style: tt.bodyMedium?.copyWith(color: K.inkSoft),
        ),
      ],
    ];
    final lyrics = s.lyrics;
    return Scaffold(
      appBar: AppBar(title: BiL(s.title, style: tt.titleLarge)),
      body: lyrics == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(mainAxisSize: MainAxisSize.min, children: header),
              ),
            )
          : ListView(
              key: const Key('bhajan-lyrics'),
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              children: [
                ...header,
                const SizedBox(height: 20),
                // Telugu script in the Telugu app when supplied (build-21 N9).
                for (final (v, lines) in lyrics.versesFor(app.lang).indexed) _verseCard(context, v, lines),
              ],
            ),
      bottomNavigationBar: _controls(context),
    );
  }

  Widget _verseCard(BuildContext context, int v, List<String> lines) {
    final tt = Theme.of(context).textTheme;
    final current = v == _verse;
    return AnimatedContainer(
      key: _verseKeys[_keyIndex(v)],
      duration: const Duration(milliseconds: 300),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: current ? K.goldSoft.withValues(alpha: 0.35) : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: current ? K.gold : Colors.transparent),
      ),
      child: Column(
        key: current ? const ValueKey('bhajan-current-verse') : null,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final l in lines)
            Text(
              l,
              style: tt.titleMedium?.copyWith(
                height: 1.5,
                color: current ? K.maroon : K.ink.withValues(alpha: 0.7),
                fontWeight: current ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
        ],
      ),
    );
  }

  Widget _controls(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final d = _list.duration.inMilliseconds;
    final n = _list.passes;
    return Container(
      decoration: const BoxDecoration(
        color: K.maroonDeep,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: d <= 0 ? 0 : (_list.position.inMilliseconds / d).clamp(0.0, 1.0),
                minHeight: 3,
                backgroundColor: Colors.white12,
                valueColor: const AlwaysStoppedAnimation(K.goldBright),
              ),
            ),
            if (n != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  '${_list.pass.clamp(1, n)} / $n',
                  key: const ValueKey('bhajan-pass'),
                  style: tt.titleMedium?.copyWith(color: K.goldBright, fontWeight: FontWeight.w700),
                ),
              ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  onPressed: _items.length > 1 ? _list.previous : null,
                  icon: const Icon(Icons.skip_previous, color: K.goldSoft, size: 32),
                ),
                const SizedBox(width: 4),
                IconButton.filled(
                  key: const ValueKey('bhajan-play'),
                  tooltip: _list.playing ? context.l.pause : context.l.listen,
                  onPressed: _toggle,
                  style: IconButton.styleFrom(
                    backgroundColor: K.goldBright,
                    foregroundColor: K.maroonDeep,
                    minimumSize: const Size(64, 64),
                  ),
                  icon: Icon(_list.playing ? Icons.pause : Icons.play_arrow, size: 36),
                ),
                const SizedBox(width: 4),
                IconButton(
                  key: const ValueKey('bhajan-stop'),
                  tooltip: context.l.stop,
                  onPressed: _list.playing || !_stopped ? _stop : null,
                  icon: const Icon(Icons.stop, color: K.goldSoft, size: 32),
                ),
                const SizedBox(width: 4),
                IconButton(
                  onPressed: _items.length > 1 ? _list.next : null,
                  icon: const Icon(Icons.skip_next, color: K.goldSoft, size: 32),
                ),
              ],
            ),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              children: [
                Text(context.l.playsLabel, style: tt.labelMedium?.copyWith(color: Colors.white70)),
                ChoiceChip(
                  key: const ValueKey('bhajan-count-loop'),
                  selected: n == null,
                  onSelected: (_) => _setCount(null),
                  avatar: const Icon(Icons.repeat, size: 16),
                  label: Text(context.l.loopForever),
                  visualDensity: VisualDensity.compact,
                ),
                for (final c in BhajanPlayerScreen.counts)
                  ChoiceChip(
                    key: ValueKey('bhajan-count-$c'),
                    selected: n == c,
                    onSelected: (_) => _setCount(c),
                    label: Text('×$c'),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
