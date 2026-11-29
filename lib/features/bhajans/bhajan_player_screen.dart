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

/// Bhajan player (founder's brief, 29 Nov 2026): the recording plays from
/// one tap and loops until the devotee stops it (a single bhajan loops
/// itself, a playlist loops the playlist; the loop button overrides). It
/// shows the title, the god and play/pause/stop/previous/next, nothing
/// else: no lyrics, transliteration or line sync, because the words did
/// not match the recordings. Runs in the audio service, so it keeps playing
/// with the phone locked.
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
  bool _stopped = false;

  @override
  void initState() {
    super.initState();
    final app = AppScope.read(context);
    final repo = app.repo;
    final ids = (widget.playlistIds ?? [widget.bhajanId]).where(repo.bhajans.containsKey).toList();
    if (!ids.contains(widget.bhajanId)) ids.insert(0, widget.bhajanId);
    _items = ids.map((id) => repo.bhajans[id]!).toList();
    _list =
        PlaylistProgram(
            id: 'bhajans:${ids.join(',')}',
            titles: [for (final b in _items) b.title.of(app.lang)],
            artists: [for (final b in _items) godLabel(repo, b.deityIds, app.lang)],
            start: ids.indexOf(widget.bhajanId),
            build: (i) {
              final b = _items[i];
              final rec = Recitation.recordingFor(b.audio);
              if (rec != null) {
                return recordingProgram(
                  id: 'bhajan:${b.id}',
                  title: b.title.of(app.lang),
                  artist: godLabel(repo, b.deityIds, app.lang),
                  lang: app.lang,
                  asset: rec,
                  player: recordingPlayer,
                );
              }
              // Only recorded bhajans ship; this stays silent if one ever lacks it.
              return ChantProgram(
                id: 'bhajan:${b.id}',
                engine: ChantEngine(
                  lines: [TextLine(id: 'title', script: b.title.of(app.lang), translit: '', meaning: const LocalizedText({}))],
                ),
                title: b.title.of(app.lang),
                artist: godLabel(repo, b.deityIds, app.lang),
                lang: app.lang,
              );
            },
          )
          // Loops until the devotee stops it (founder decision, 29 Nov 2026).
          ..repeat = ids.length > 1 ? Repeat.all : Repeat.one
          ..addListener(_onChange);
    // One tap: the player opens already playing (founder decision, 29 Nov 2026).
    KalpamAudio.instance.attach(_list).then((_) {
      if (mounted && _list.current.usesRecording) KalpamAudio.instance.play();
    });
  }

  void _onChange() {
    if (mounted) setState(() {});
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

  /// Loop this bhajan → loop the playlist → off → loop this bhajan.
  void _cycleRepeat() => _list.repeat = switch (_list.repeat) {
    Repeat.one => _items.length > 1 ? Repeat.all : Repeat.none,
    Repeat.all => Repeat.none,
    Repeat.none => Repeat.one,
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
    final app = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: BiL(b.title, style: tt.titleLarge)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.music_note, size: 72, color: K.gold),
              const SizedBox(height: 16),
              Text(
                b.title.of(app.lang),
                key: const ValueKey('bhajan-title'),
                textAlign: TextAlign.center,
                style: tt.headlineSmall?.copyWith(color: K.maroon, fontFamily: K.teluguSerif),
              ),
              const SizedBox(height: 8),
              Text(
                godLabel(app.repo, b.deityIds, app.lang),
                key: const ValueKey('bhajan-god'),
                textAlign: TextAlign.center,
                style: tt.titleMedium?.copyWith(color: K.inkSoft),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: _controls(context),
    );
  }

  Widget _controls(BuildContext context) {
    final d = _list.duration.inMilliseconds;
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
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  key: const ValueKey('bhajan-loop'),
                  tooltip: context.l.loopPlaylist,
                  onPressed: _cycleRepeat,
                  icon: Icon(
                    _list.repeat == Repeat.one ? Icons.repeat_one : Icons.repeat,
                    color: _list.repeat == Repeat.none ? Colors.white38 : K.goldBright,
                  ),
                ),
                const Spacer(),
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
                const Spacer(),
                const SizedBox(width: 48),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
