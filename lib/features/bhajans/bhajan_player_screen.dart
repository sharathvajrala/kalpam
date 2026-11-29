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

/// Bhajan player: big karaoke lyrics, playlist with auto-advance, loop
/// (all) and repeat-one. Runs in the audio service, so the queue keeps
/// advancing with the phone locked. Every bhajan shipped has a recording
/// (bhajans reset, 29 Nov 2026); it starts playing as the screen opens.
class BhajanPlayerScreen extends StatefulWidget {
  const BhajanPlayerScreen({super.key, required this.bhajanId, this.playlistIds});
  final String bhajanId;

  /// The queue (e.g. the season playlist); defaults to just this bhajan.
  final List<String>? playlistIds;

  @override
  State<BhajanPlayerScreen> createState() => _BhajanPlayerScreenState();
}

class _BhajanPlayerScreenState extends State<BhajanPlayerScreen> {
  late final List<BhajanItem> _items;
  late final PlaylistProgram _list;

  @override
  void initState() {
    super.initState();
    final app = AppScope.read(context);
    final repo = app.repo;
    final ids = (widget.playlistIds ?? [widget.bhajanId]).where(repo.bhajans.containsKey).toList();
    if (!ids.contains(widget.bhajanId)) ids.insert(0, widget.bhajanId);
    _items = ids.map((id) => repo.bhajans[id]!).toList();
    _list = PlaylistProgram(
      id: 'bhajans:${ids.join(',')}',
      titles: [for (final b in _items) b.title.of(app.lang)],
      artists: [for (final b in _items) godLabel(repo, b.deityIds, app.lang)],
      start: ids.indexOf(widget.bhajanId),
      build: (i) {
        final b = _items[i];
        final rec = Recitation.recordingFor(b.audio);
        // A recording whose lyrics are still being verified plays in full.
        if (rec != null && b.lyrics.isEmpty) {
          return recordingProgram(
            id: 'bhajan:${b.id}',
            title: b.title.of(app.lang),
            artist: godLabel(repo, b.deityIds, app.lang),
            lang: app.lang,
            asset: rec,
            player: recordingPlayer,
          );
        }
        return ChantProgram(
          id: 'bhajan:${b.id}',
          engine: ChantEngine(lines: b.lyrics.isNotEmpty ? b.lyrics : [TextLine(id: 'title', script: b.title.of(app.lang), translit: '', meaning: const LocalizedText({}))]),
          title: b.title.of(app.lang),
          artist: godLabel(repo, b.deityIds, app.lang),
          lang: app.lang,
          recordingAsset: rec,
          player: recordingPlayer,
        );
      },
    )..addListener(_onChange);
    // One tap: the player opens already playing (founder decision, 29 Nov 2026).
    KalpamAudio.instance.attach(_list).then((_) {
      if (mounted && _list.current.usesRecording) KalpamAudio.instance.play();
    });
  }

  void _onChange() {
    if (mounted) setState(() {});
  }

  void _toggle() => _list.playing ? KalpamAudio.instance.pause() : KalpamAudio.instance.play();

  /// Off → loop the playlist → repeat this bhajan → off.
  void _cycleRepeat() => _list.repeat = switch (_list.repeat) {
        Repeat.none => Repeat.all,
        Repeat.all => Repeat.one,
        Repeat.one => Repeat.none,
      };

  @override
  void dispose() {
    _list.removeListener(_onChange);
    KalpamAudio.instance.detach(_list).whenComplete(_list.dispose);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final b = _items[_list.queueIndex];
    return Scaffold(
      appBar: AppBar(title: BiL(b.title, style: tt.titleLarge)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          Wrap(spacing: 8, runSpacing: 6, children: [
            if (_items.length > 1)
              Text(context.l.bhajanOf(_list.queueIndex + 1, _items.length), style: tt.labelMedium?.copyWith(color: K.gold)),
            Text(context.l.aboutMin((b.durationSec / 60).round()), style: tt.bodySmall?.copyWith(color: K.inkSoft)),
            if (!b.lyricsVerified && b.lyrics.isNotEmpty) PlaceholderChip(context.l.lyricsSample),
            if (!_list.current.usesRecording) PlaceholderChip(context.l.placeholderVoice),
          ]),
          const SizedBox(height: 12),
          Bi((l) => l.lyrics, style: tt.titleMedium?.copyWith(color: K.maroon)),
          const SizedBox(height: 8),
          if (b.lyrics.isEmpty)
            Text(context.l.lyricsToFollow, key: const ValueKey('lyrics-to-follow'), style: tt.bodyMedium?.copyWith(color: K.inkSoft)),
          for (final (i, line) in b.lyrics.indexed) _lyric(context, i, line),
          const SizedBox(height: 8),
          Text(b.source, style: tt.bodySmall?.copyWith(color: K.inkSoft)),
          if (_items.length > 1) ...[
            const SizedBox(height: 16),
            GoldCard(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Bi((l) => l.upNext, style: tt.titleSmall?.copyWith(color: K.maroon)),
                for (final (i, item) in _items.indexed)
                  ListTile(
                    key: ValueKey('queue-${item.id}'),
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    leading: Icon(i == _list.queueIndex ? Icons.graphic_eq : Icons.music_note_outlined,
                        color: i == _list.queueIndex ? K.maroon : K.gold),
                    title: Text(context.t(item.title),
                        style: tt.bodyMedium?.copyWith(fontWeight: i == _list.queueIndex ? FontWeight.w700 : null)),
                    onTap: () => _list.skipTo(i),
                  ),
              ]),
            ),
          ],
          if (_list.finished) ...[
            const SizedBox(height: 12),
            Center(child: Bi((l) => l.chantComplete, style: tt.titleMedium, align: CrossAxisAlignment.center)),
          ],
        ],
      ),
      bottomNavigationBar: _controls(context),
    );
  }

  Widget _lyric(BuildContext context, int i, TextLine line) {
    final tt = Theme.of(context).textTheme;
    final e = _list.current.engine;
    final current = i == e.lineIndex && !e.finished;
    final base = tt.titleLarge?.copyWith(fontFamily: K.teluguSerif, height: 1.5, fontSize: 22);
    Widget script = Text(line.script, style: base?.copyWith(color: current ? K.ink : K.ink.withValues(alpha: 0.75)));
    if (current) {
      final p = e.lineProgress;
      script = ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (r) => LinearGradient(colors: const [K.maroon, K.maroon, K.inkSoft, K.inkSoft], stops: [0, p, p, 1]).createShader(r),
        child: Text(line.script, key: const ValueKey('current-lyric'), style: base?.copyWith(fontWeight: FontWeight.w700)),
      );
    }
    return GestureDetector(
      onTap: () => _list.current.skipTo(i),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        decoration: BoxDecoration(
          color: current ? K.goldSoft.withValues(alpha: 0.35) : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: current ? K.gold : Colors.transparent),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          script,
          Text(line.translit, style: tt.bodyMedium?.copyWith(color: K.inkSoft, fontStyle: FontStyle.italic)),
        ]),
      ),
    );
  }

  Widget _controls(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final e = _list.current.engine;
    return Container(
      decoration: const BoxDecoration(color: K.maroonDeep, borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(
              value: e.finished ? 1 : (e.lineIndex + e.lineProgress) / e.lines.length,
              minHeight: 3,
              backgroundColor: Colors.white12,
              valueColor: const AlwaysStoppedAnimation(K.goldBright),
            ),
          ),
          const SizedBox(height: 8),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            IconButton(
              key: const ValueKey('bhajan-loop'),
              tooltip: context.l.loopPlaylist,
              onPressed: _cycleRepeat,
              icon: Icon(_list.repeat == Repeat.one ? Icons.repeat_one : Icons.repeat,
                  color: _list.repeat == Repeat.none ? Colors.white38 : K.goldBright),
            ),
            const Spacer(),
            IconButton(onPressed: _items.length > 1 ? _list.previous : null, icon: const Icon(Icons.skip_previous, color: K.goldSoft, size: 32)),
            const SizedBox(width: 8),
            IconButton.filled(
              key: const ValueKey('bhajan-play'),
              tooltip: _list.playing ? context.l.pause : context.l.listen,
              onPressed: _toggle,
              style: IconButton.styleFrom(backgroundColor: K.goldBright, foregroundColor: K.maroonDeep, minimumSize: const Size(64, 64)),
              icon: Icon(_list.playing ? Icons.pause : Icons.play_arrow, size: 36),
            ),
            const SizedBox(width: 8),
            IconButton(onPressed: _items.length > 1 ? _list.next : null, icon: const Icon(Icons.skip_next, color: K.goldSoft, size: 32)),
            const Spacer(),
            const SizedBox(width: 48),
          ]),
          Text(context.l.offlineLyrics, style: tt.labelSmall?.copyWith(color: Colors.white54)),
        ]),
      ),
    );
  }
}
