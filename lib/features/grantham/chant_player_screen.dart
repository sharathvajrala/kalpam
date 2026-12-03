import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../core/audio/audio_manifest.dart';
import '../../core/audio/audio_program.dart';
import '../../core/audio/god_label.dart';
import '../../core/audio/kalpam_audio.dart';
import '../../core/chant/chant_engine.dart';
import '../../core/content/models.dart';
import '../../core/voice/recitation.dart';
import '../common/deity_avatar.dart';
import '../sannidhanam/pooja_setup_screen.dart' show DeityPlate;
import 'stotra_tile.dart';

/// Chant-along player (sample 4): the current line fills karaoke-style,
/// Sung or slow Learn mode, repeat-line ×11/21/108, meaning toggle and the
/// japa mala counter with bead progress.
///
/// Playback runs in the audio service ([ChantProgram]): it keeps chanting,
/// counting and syncing lines with the phone locked; this screen renders
/// whatever line and count the program is on.
class ChantPlayerScreen extends StatefulWidget {
  const ChantPlayerScreen({super.key, required this.stotraId});
  final String stotraId;

  @override
  State<ChantPlayerScreen> createState() => _ChantPlayerScreenState();
}

class _ChantPlayerScreenState extends State<ChantPlayerScreen> {
  late final StotraItem _stotra;
  late final ChantEngine _engine;
  late ChantProgram _program;

  /// Bundled recordings of this stotra: the primary first, then alternate
  /// renditions (e.g. Vishnu Sahasranamam by Tangirala, then Shubhakrith).
  late final List<String> _recordings;

  /// The media refs behind [_recordings], same order: a rendition with
  /// its own measured cues in the pack (the Saranam song version) is
  /// looked up by its ref when its program is built.
  late final List<MediaRef> _recordingRefs;
  int _rendition = 0;
  bool _meaning = true;
  late final AppState _app;
  final _lineKeys = <GlobalKey>[];
  int _shownLine = -1;

  @override
  void initState() {
    super.initState();
    final app = _app = AppScope.read(context);
    _stotra = app.repo.stotras[widget.stotraId]!;
    _lineKeys.addAll(List.generate(_stotra.lines.length, (_) => GlobalKey()));
    _engine = ChantEngine(
      lines: _stotra.lines,
      // Build-21 N7: Learn is offered only when the pack has a Learn
      // recording (none does yet); Learn never stretches a sung recording.
      mode: app.elderMode && _hasLearn ? ChantMode.learn : ChantMode.sung,
      japa: JapaCounter(target: app.japaTarget(_stotra.id), initial: app.japaCount(_stotra.id)),
    );
    _recordingRefs = [
      for (final r in [_stotra.granthamSung, _stotra.sung, ..._stotra.alternates])
        if (Recitation.recordingFor(r) != null) r,
    ];
    _recordings = [for (final r in _recordingRefs) Recitation.recordingFor(r)!];
    // The bundled recording when there is one; otherwise the placeholder
    // voice reads each line (flagged on screen).
    _program = _make()..addListener(_onEngine);
    _engine.japa.addListener(_saveJapa);
    // One tap: opening a recorded chant starts it (founder decision, 29 Nov
    // 2026). Without a recording the text is shown and nothing is read:
    // no program is attached, no play control is shown (D-A, 30 Nov 2026).
    final p = _program;
    if (_recordings.isNotEmpty) {
      KalpamAudio.instance.attach(p).then((_) {
        if (mounted && identical(_program, p)) KalpamAudio.instance.play();
      });
    }
    // 108 Saranams: no recording of its own text, but Guruswamy's 16-name
    // Archana is its real short recording (build-21 R4c).
    final short = Recitation.recordingFor(_stotra.shortSung);
    if (_recordings.isEmpty && short != null) {
      _short = recordingProgram(
        id: 'stotra:${_stotra.id}#short',
        title: _app.lang == 'te' ? 'గురుస్వామి అర్చన (16 నామాలు)' : 'Guruswamy Archana (16 names)',
        artist: godLabel(_app.repo, _stotra.deityIds, _app.lang),
        lang: _app.lang,
        asset: short,
        player: recordingPlayer,
      )..addListener(_onShort);
    }
  }

  /// The short-form recording's own program (null when there is none or
  /// the stotra has its own recording).
  ChantProgram? _short;
  bool get _heard => _recordings.isNotEmpty;

  void _onShort() {
    if (mounted) setState(() {});
  }

  Future<void> _toggleShort() async {
    final p = _short!;
    if (p.playing) return KalpamAudio.instance.pause();
    await KalpamAudio.instance.attach(p);
    await KalpamAudio.instance.play();
  }

  /// The stotra's god (its first deity), for the plate at the top.
  DeityPack? get _deity => _stotra.deityIds.isEmpty ? null : _app.repo.deities[_stotra.deityIds.first];

  bool get _hasLearn => Recitation.recordingFor(_stotra.learn) != null;

  /// Past the last measured line of an incomplete text (the recording
  /// carries more than the screen shows).
  bool get _beyondText {
    if (_stotra.complete || !_program.usesRecording || _stotra.lines.isEmpty) return false;
    final end = _stotra.lines.last.tSung?.$2;
    return end != null && _program.position.inMilliseconds >= end;
  }

  ChantProgram _make() => ChantProgram(
    id: 'stotra:${_stotra.id}#$_rendition',
    engine: _engine,
    title: _stotra.title.of(_app.lang),
    artist: godLabel(_app.repo, _stotra.deityIds, _app.lang),
    lang: _app.lang,
    recordingAsset: _recordings.isEmpty ? null : _recordings[_rendition],
    // An alternate rendition timed from itself (the Saranam song version)
    // highlights from its own cues, never the primary chant's.
    lineCues: _recordings.isEmpty ? null : _stotra.alternateCues[_recordingRefs[_rendition].uri],
    player: recordingPlayer,
  );

  /// The artist of a bundled recording (from the audio manifest).
  static String? _artist(String asset) {
    for (final t in AudioManifest.instance.tracks.values) {
      if (t.file == asset) return t.artist.split(' (').first.split(' - ').first;
    }
    return null;
  }

  /// Switches to another recorded rendition, from the start.
  Future<void> _useRendition(int i) async {
    if (i == _rendition) return;
    final old = _program;
    final wasPlaying = old.playing;
    old.removeListener(_onEngine);
    await KalpamAudio.instance.detach(old);
    old.dispose();
    _engine.seekLine(0);
    setState(() {
      _rendition = i;
      _program = _make()..addListener(_onEngine);
    });
    await KalpamAudio.instance.attach(_program);
    if (wasPlaying) await KalpamAudio.instance.play();
  }

  void _toggle() => _program.playing ? KalpamAudio.instance.pause() : KalpamAudio.instance.play();

  /// The ×N selector (build-21 R5). With a recording it plays the WHOLE
  /// recording N times, then stops, showing "k / N" (the same rule as
  /// Bhajans: the selector works exactly as labelled). ×1 plays it once
  /// (or loops when the loop button is on). Without a recording it repeats
  /// each line N times, as before.
  void _setRepeat(int n) {
    if (_program.usesRecording) {
      _program
        ..maxPasses = n == 1 ? null : n
        ..pass = 1;
      debugPrint('KALPAM_REPEAT stotra:${_stotra.id} plays=$n');
      setState(() {});
      return;
    }
    _engine.setRepeat(n);
  }

  int get _repeatChoice => _program.usesRecording ? (_program.maxPasses ?? 1) : _engine.repeat;

  void _cycleLoop() => _program.repeat = _program.repeat == Repeat.none ? Repeat.all : Repeat.none;

  void _onEngine() {
    if (!mounted) return;
    if (_engine.lineIndex != _shownLine) {
      _shownLine = _engine.lineIndex;
      final ctx = _lineKeys[_shownLine].currentContext;
      if (ctx != null) Scrollable.ensureVisible(ctx, alignment: 0.3, duration: const Duration(milliseconds: 350));
    }
    setState(() {});
  }

  void _saveJapa() => _app.saveJapa(_stotra.id, _engine.japa.count, _engine.japa.target);

  @override
  void dispose() {
    _saveJapa();
    _engine.japa.removeListener(_saveJapa);
    _program.removeListener(_onEngine);
    final short = _short;
    if (short != null) {
      short.removeListener(_onShort);
      KalpamAudio.instance.detach(short).whenComplete(short.dispose);
    }
    KalpamAudio.instance.detach(_program).whenComplete(() {
      _program.dispose();
      _engine.dispose();
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final e = _engine;
    return Scaffold(
      appBar: AppBar(title: BiL(_stotra.title, style: tt.titleLarge)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          // D-B (founder, 30 Nov 2026): the stotra's god at the top, the
          // painted plate where it ships, else the god's avatar art.
          if (_deity case final d?) ...[
            ClipRRect(
              key: ValueKey('chant-plate-${d.id}'),
              borderRadius: BorderRadius.circular(K.radius),
              child: SizedBox(
                height: 200,
                child: DeityPlate(
                  deity: d,
                  fallback: ColoredBox(
                    color: K.ivoryDeep,
                    child: Center(child: DeityAvatar(deity: d, size: 150)),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              if (_hasLearn)
                Expanded(
                  child: SegmentedButton<ChantMode>(
                    key: const ValueKey('chant-mode'),
                    segments: [
                      ButtonSegment(
                        value: ChantMode.sung,
                        label: Bi((l) => l.sung, style: tt.labelLarge, align: CrossAxisAlignment.center),
                      ),
                      ButtonSegment(
                        value: ChantMode.learn,
                        label: Bi((l) => l.learnMode, style: tt.labelLarge, align: CrossAxisAlignment.center),
                      ),
                    ],
                    selected: {e.mode},
                    onSelectionChanged: (v) => e.setMode(v.first),
                  ),
                )
              else
                const Spacer(),
              const SizedBox(width: 8),
              IconButton(
                key: const ValueKey('meaning-toggle'),
                tooltip: context.l.meaning,
                isSelected: _meaning,
                onPressed: () => setState(() => _meaning = !_meaning),
                icon: const Icon(Icons.translate),
                color: _meaning ? K.maroon : K.inkSoft,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              Text(
                '${categoryLabel(context.l, _stotra.category)} · ${context.l.linesCount(_stotra.lines.length)}',
                style: tt.bodySmall?.copyWith(color: K.inkSoft),
              ),
              if (!_stotra.complete) PlaceholderChip(context.l.sampleText),
              if (!_program.usesRecording) PlaceholderChip(context.l.placeholderVoice, key: const ValueKey('voice-coming-chip')),
            ],
          ),
          // The recording goes on past the names on screen (Sai Ashtottaram:
          // 16 shown, 108 sung): say so instead of leaving a line lit.
          if (_beyondText) ...[
            const SizedBox(height: 10),
            Text(
              _app.lang == 'te'
                  ? 'ఇప్పుడు మిగిలిన నామాలు పఠిస్తున్నారు; వాటి పాఠం త్వరలో.'
                  : 'The remaining names are being chanted now; their text is coming.',
              key: const ValueKey('chant-beyond-text'),
              style: tt.bodyMedium?.copyWith(color: K.inkSoft, fontStyle: FontStyle.italic),
            ),
          ],
          if (_short != null) ...[const SizedBox(height: 12), _shortCard(context)],
          if (_recordings.length > 1) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(context.l.recordingLabel, style: tt.labelLarge),
                for (var i = 0; i < _recordings.length; i++)
                  ChoiceChip(
                    key: ValueKey('rendition-$i'),
                    selected: i == _rendition,
                    onSelected: (_) => _useRendition(i),
                    label: Text(_artist(_recordings[i]) ?? context.l.recordingN(i + 1)),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          for (final (i, line) in _stotra.lines.indexed) _line(context, i, line),
          const SizedBox(height: 8),
          Text('${context.l.sourceLabel}: ${_stotra.source}', style: tt.bodySmall?.copyWith(color: K.inkSoft)),
          const SizedBox(height: 16),
          _JapaCard(japa: e.japa, engine: e, onChanged: _saveJapa),
        ],
      ),
      // D-A: no play controls for a text with no recording of its own.
      bottomNavigationBar: _heard ? _controls(context) : null,
    );
  }

  /// The 108 Saranams' real recording: Guruswamy's 16-name Archana. Its
  /// words are the Archana names, not the saranam lines below, so it plays
  /// on its own card with no line highlighting (one text per recording).
  Widget _shortCard(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final p = _short!;
    return GoldCard(
      key: const ValueKey('short-recording'),
      child: Row(
        children: [
          IconButton.filled(
            key: const ValueKey('short-recording-play'),
            tooltip: p.playing ? context.l.pause : context.l.listen,
            onPressed: _toggleShort,
            style: IconButton.styleFrom(backgroundColor: K.maroon, foregroundColor: K.goldSoft, minimumSize: const Size(56, 56)),
            icon: Icon(p.playing ? Icons.pause : Icons.play_arrow, size: 32),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.title, style: tt.titleMedium?.copyWith(color: K.maroon)),
                const SizedBox(height: 2),
                Text(context.l.shortRecordingNote, style: tt.bodySmall?.copyWith(color: K.inkSoft)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _line(BuildContext context, int i, TextLine line) {
    final tt = Theme.of(context).textTheme;
    final e = _engine;
    final current = i == e.lineIndex && !_beyondText;
    final done = i < e.lineIndex || (e.finished);
    final base = tt.titleLarge?.copyWith(fontFamily: K.teluguSerif, height: 1.5, fontSize: 21);
    Widget script = Text(line.script, style: base?.copyWith(color: done ? K.maroon.withValues(alpha: 0.55) : K.ink));
    if (current && !e.finished) {
      // Karaoke fill: maroon up to the progress point, soft ink after it.
      final p = e.lineProgress;
      script = ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (r) => LinearGradient(colors: const [K.maroon, K.maroon, K.inkSoft, K.inkSoft], stops: [0, p, p, 1]).createShader(r),
        child: Text(
          line.script,
          key: const ValueKey('current-line'),
          style: base?.copyWith(fontWeight: FontWeight.w700),
        ),
      );
    }
    return GestureDetector(
      key: _lineKeys[i],
      onTap: _heard ? () => _program.skipTo(i) : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        decoration: BoxDecoration(
          color: current ? K.goldSoft.withValues(alpha: 0.35) : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: current ? K.gold : Colors.transparent),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            script,
            Text(
              line.translit,
              style: tt.bodyMedium?.copyWith(color: K.inkSoft, fontStyle: FontStyle.italic),
            ),
            if (_meaning && context.t(line.meaning).isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(context.t(line.meaning), style: tt.bodySmall?.copyWith(color: K.ink)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _controls(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final e = _engine;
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
                value: e.finished ? 1 : (e.lineIndex + e.lineProgress) / e.lines.length,
                minHeight: 3,
                backgroundColor: Colors.white12,
                valueColor: const AlwaysStoppedAnimation(K.goldBright),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Text(
                  e.finished ? context.l.chantComplete : context.l.lineOf(e.lineIndex + 1, e.lines.length),
                  style: tt.labelMedium?.copyWith(color: K.goldSoft),
                ),
                const Spacer(),
                if (_program.usesRecording && (_program.maxPasses ?? 1) > 1)
                  Text(
                    '${_program.pass} / ${_program.maxPasses}',
                    key: const ValueKey('repeat-count'),
                    style: tt.titleMedium?.copyWith(color: K.goldBright, fontWeight: FontWeight.w700),
                  )
                else if (!_program.usesRecording && e.repeat > 1)
                  Text(context.l.repeatOf(e.repeatIndex + 1, e.repeat), style: tt.labelMedium?.copyWith(color: K.goldSoft)),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  key: const ValueKey('chant-loop'),
                  tooltip: context.l.loopPlaylist,
                  onPressed: _cycleLoop,
                  icon: Icon(Icons.repeat, color: _program.repeat == Repeat.all ? K.goldBright : Colors.white38),
                ),
                const Spacer(),
                IconButton(
                  onPressed: _program.previous,
                  icon: const Icon(Icons.skip_previous, color: K.goldSoft, size: 32),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  key: const ValueKey('chant-play'),
                  tooltip: e.playing ? context.l.pause : context.l.listen,
                  onPressed: _toggle,
                  style: IconButton.styleFrom(backgroundColor: K.goldBright, foregroundColor: K.maroonDeep, minimumSize: const Size(64, 64)),
                  icon: Icon(e.playing ? Icons.pause : Icons.play_arrow, size: 36),
                ),
                const SizedBox(width: 8),
                IconButton(
                  onPressed: _program.next,
                  icon: const Icon(Icons.skip_next, color: K.goldSoft, size: 32),
                ),
                const Spacer(),
                const SizedBox(width: 48),
              ],
            ),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              children: [
                Text(context.l.repeatLine, style: tt.labelMedium?.copyWith(color: Colors.white70)),
                for (final n in ChantEngine.repeatChoices)
                  Padding(
                    padding: EdgeInsets.zero,
                    child: ChoiceChip(
                      key: ValueKey('repeat-$n'),
                      selected: _repeatChoice == n,
                      onSelected: (_) => _setRepeat(n),
                      label: Text('×$n'),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _JapaCard extends StatelessWidget {
  const _JapaCard({required this.japa, required this.engine, required this.onChanged});
  final JapaCounter japa;
  final ChantEngine engine;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: japa,
      builder: (context, _) => GoldCard(
        key: const ValueKey('japa-card'),
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Bi((l) => l.japaCounter, style: tt.titleMedium?.copyWith(color: K.maroon)),
            ),
            const SizedBox(height: 6),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('${context.l.japaTarget} ', style: tt.labelMedium),
                for (final t in const [108, 1008])
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: ChoiceChip(
                      key: ValueKey('japa-target-$t'),
                      selected: japa.target == t,
                      onSelected: (_) {
                        japa.setTarget(t);
                        onChanged();
                      },
                      label: Text(t == 1008 ? '1,008' : '108'),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            GestureDetector(
              key: const ValueKey('japa-tap'),
              onTap: () {
                final mala = japa.tap();
                mala ? HapticFeedback.heavyImpact() : HapticFeedback.selectionClick();
                onChanged();
              },
              child: SizedBox(
                width: 220,
                height: 220,
                child: CustomPaint(
                  painter: _BeadsPainter(japa.bead, japa.reachedTarget),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${japa.count}',
                          style: tt.displaySmall?.copyWith(color: K.maroon, fontWeight: FontWeight.w700),
                        ),
                        Text('/ ${japa.target == 1008 ? '1,008' : japa.target}', style: tt.bodyMedium?.copyWith(color: K.inkSoft)),
                        const SizedBox(height: 4),
                        Text(
                          japa.reachedTarget ? context.l.malaDone(japa.count) : context.l.tapToCount,
                          style: tt.labelMedium?.copyWith(color: japa.reachedTarget ? K.success : K.gold),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Text(context.l.malasCount(japa.malas), style: tt.bodySmall),
                const Spacer(),
                TextButton.icon(
                  onPressed: () {
                    japa.reset();
                    onChanged();
                  },
                  icon: const Icon(Icons.restart_alt, size: 18),
                  label: Text(context.l.reset),
                ),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: engine.countRepeatsOnMala,
              onChanged: (v) {
                engine.countRepeatsOnMala = v;
                (context as Element).markNeedsBuild();
              },
              title: Text(context.l.countRepeats, style: tt.bodyMedium),
            ),
          ],
        ),
      ),
    );
  }
}

/// 108 beads around a ring; beads chanted so far in this mala glow gold.
class _BeadsPainter extends CustomPainter {
  _BeadsPainter(this.bead, this.complete);
  final int bead;
  final bool complete;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 8;
    for (var i = 0; i < JapaCounter.beadsPerMala; i++) {
      final a = -math.pi / 2 + i * 2 * math.pi / JapaCounter.beadsPerMala;
      final p = c + Offset(math.cos(a), math.sin(a)) * r;
      final lit = complete || i < bead;
      canvas.drawCircle(p, i == 0 ? 5 : 3.2, Paint()..color = lit ? K.goldBright : K.goldSoft.withValues(alpha: 0.6));
    }
    // Meru bead at the top
    canvas.drawCircle(c + Offset(0, -r - 10), 6, Paint()..color = K.maroon);
  }

  @override
  bool shouldRepaint(_BeadsPainter old) => old.bead != bead || old.complete != complete;
}
