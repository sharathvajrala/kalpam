import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../core/audio/audio_program.dart';
import '../../core/audio/kalpam_audio.dart';
import '../../core/audio/voice_select.dart';
import '../../core/chant/chant_engine.dart';
import '../../core/rituals/daily_rituals.dart';
import '../../core/content/models.dart';
import '../../core/voice/recitation.dart';
import '../../core/voice/voice_guide.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../pooja_engine/pooja_session.dart';
import '../sannidhanam/pooja_screen.dart';
import '../sannidhanam/pooja_setup_screen.dart';

/// Guided Nitya Archana for any god: step by step with the voice guide.
/// The archana offers one flower per name; for gods whose sanctum is open
/// (Ayyappa today) the same plan can be performed in the Sannidhanam.
///
/// The spoken Sankalpam and the Archana run in the audio service: they keep
/// going with the phone locked (lock-screen controls, name by name), and
/// nothing plays until the devotee taps play (founder decision, 29 Nov 2026:
/// no music bed, no audio before the devotee starts something).
class RitualScreen extends StatefulWidget {
  const RitualScreen({super.key, required this.slot});
  final RitualSlot slot;

  /// The god's recorded Sankalpam, split around the devotee's own name and
  /// gotram (Ayyappa: Guruswamy 05a, his prompt, the pause, 05b). Null when
  /// the god has no recorded Sankalpam yet.
  static PoojaStep? recordedSankalpam(DeityPack d) {
    PoojaStep? whole;
    for (final v in d.poojas) {
      for (final st in v.steps) {
        if (st.upachara != 'sankalpam') continue;
        if (Recitation.recordingFor(st.voiceBeforeName) != null && Recitation.recordingFor(st.voiceAfterName) != null) return st;
        if (whole == null && Recitation.recordingFor(st.voice) != null) whole = st;
      }
    }
    return whole;
  }

  @override
  State<RitualScreen> createState() => _RitualScreenState();
}

class _RitualScreenState extends State<RitualScreen> {
  int _step = 0;
  int _offered = 0;
  bool _complete = false;

  bool _spokeFirst = false;

  /// What the voice is reading now: the Sankalpam phrase by phrase, or the
  /// Archana name by name (Full 108 / Short 16).
  ChantProgram? _voice;
  bool _reciting = false;

  /// Guruswamy's Sankalpam (05a, his prompt, the devotee's name and gotram,
  /// 05b) is playing; [_namePause] while the devotee says their own line.
  bool _sankalpamOn = false;
  bool _namePause = false;
  Completer<void>? _resumeName;
  int _sankalpamRun = 0;

  /// The day's song after the Archana (or the god's aarti): real
  /// recordings, played in order through the audio service.
  PlaylistProgram? _songs;
  List<RitualSong> _songItems = const [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_spokeFirst) {
      _spokeFirst = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _guide());
    }
  }

  @override
  void dispose() {
    _sankalpamRun++;
    if (!(_resumeName?.isCompleted ?? true)) _resumeName!.complete();
    _endVoice();
    _endSongs();
    Recitation.stop();
    super.dispose();
  }

  void _endVoice() {
    final v = _voice;
    _voice = null;
    _reciting = false;
    if (v == null) return;
    v.onFinished = null;
    v.removeListener(_onVoice);
    KalpamAudio.instance.detach(v).whenComplete(() {
      v.dispose();
      v.engine.dispose();
    });
  }

  void _endSongs() {
    final p = _songs;
    _songs = null;
    if (p == null) return;
    p.onFinished = null;
    p.removeListener(_onSongs);
    KalpamAudio.instance.detach(p).whenComplete(p.dispose);
  }

  void _onSongs() {
    if (mounted) setState(() {});
  }

  /// Recordings of [songs] that are in this build.
  static List<RitualSong> _bundled(List<RitualSong> songs) =>
      [for (final x in songs) if (Recitation.recordingFor(x.audio) != null) x];

  /// The god's own aarti recording for the aarti step (not when the day's
  /// song already played it, e.g. Friday's Lakshmi Aarti).
  RitualSong? _aartiRecording(RitualPlan plan) {
    final d = plan.deity;
    if (d.closingType != 'aarti' || Recitation.recordingFor(d.closingAudio) == null) return null;
    final played = {for (final st in plan.steps) for (final x in st.songs) x.audio.uri};
    if (played.contains(d.closingAudio.uri)) return null;
    return RitualSong(id: 'aarti_${d.id}', title: d.closingName, audio: d.closingAudio);
  }

  /// Plays [items] (bundled recordings) one after another, then moves on.
  Future<void> _startRecordings(RitualPlan plan, List<RitualSong> items, String id) async {
    if (items.isEmpty) return;
    final app = AppScope.read(context);
    _endVoice();
    _endSongs();
    final god = plan.deity.name.of(app.lang);
    final list = PlaylistProgram(
      id: '$id:${plan.deity.id}',
      titles: [for (final x in items) x.title.of(app.lang)],
      artists: [for (final _ in items) god],
      build: (i) => recordingProgram(
        id: 'song:${items[i].id}',
        title: items[i].title.of(app.lang),
        artist: god,
        lang: app.lang,
        asset: Recitation.recordingFor(items[i].audio)!,
        player: recordingPlayer,
      ),
    )..addListener(_onSongs);
    list.onFinished = () {
      if (!mounted || !identical(_songs, list)) return;
      _next(plan);
    };
    _songs = list;
    _songItems = items;
    debugPrint('KALPAM_RITUAL recording ${items.map((x) => x.id).join(', ')} for ${plan.deity.id}');
    await KalpamAudio.instance.attach(list);
    await KalpamAudio.instance.play();
    if (mounted) setState(() {});
  }

  void _onVoice() {
    final v = _voice;
    if (v == null || !mounted) return;
    setState(() {
      if (_reciting && !v.usesRecording) _offered = v.engine.lineIndex;
    });
  }

  Future<void> _startVoice(ChantProgram p, {VoidCallback? onDone}) async {
    _endVoice();
    _voice = p..addListener(_onVoice);
    p.onFinished = () {
      if (!mounted || !identical(_voice, p)) return;
      onDone?.call();
    };
    await KalpamAudio.instance.attach(p);
    await KalpamAudio.instance.play();
  }

  /// Plays one recording through the audio service (lock-screen controls)
  /// and completes when it ends, is stopped or the screen closes.
  Future<void> _playPart(String id, String title, String artist, String asset) {
    final app = AppScope.read(context);
    final done = Completer<void>();
    final p = recordingProgram(id: id, title: title, artist: artist, lang: app.lang, asset: asset, player: recordingPlayer);
    unawaited(_startVoice(p, onDone: () {
      if (!done.isCompleted) done.complete();
    }));
    p.addListener(() {
      if (!identical(_voice, p) && !done.isCompleted) done.complete();
    });
    return done.future;
  }

  /// The Sankalpam play button: Guruswamy end to end, 05a, his prompt, the
  /// pause for the devotee's gotram and name (shown in Telugu with its
  /// transliteration; on Android a male Telugu device voice says it, on iOS
  /// the devotee says it), then 05b. The whole step 05 plays when the
  /// halves are not bundled.
  Future<void> _speakSankalpam(RitualPlan plan) async {
    final app = AppScope.read(context);
    final l = lookupAppLocalizations(Locale(app.lang));
    final st = RitualScreen.recordedSankalpam(plan.deity);
    final run = ++_sankalpamRun;
    bool stale() => !mounted || run != _sankalpamRun;
    if (st == null) {
      debugPrint('KALPAM_SANKALPAM no recorded Sankalpam for ${plan.deity.id}');
      setState(() {});
      return;
    }
    final god = plan.deity.name.of(app.lang);
    setState(() => _sankalpamOn = true);
    final a = Recitation.recordingFor(st.voiceBeforeName), b = Recitation.recordingFor(st.voiceAfterName);
    if (a == null || b == null) {
      debugPrint('KALPAM_SANKALPAM whole step 05');
      await _playPart('sankalpam:${plan.deity.id}', l.sankalpam, god, Recitation.recordingFor(st.voice)!);
    } else {
      debugPrint('KALPAM_SANKALPAM 05a start');
      await _playPart('sankalpam:${plan.deity.id}:a', l.sankalpam, god, a);
      if (stale()) return;
      final prompt = Recitation.recordingFor(st.voiceNamePrompt);
      if (prompt != null) {
        debugPrint('KALPAM_SANKALPAM prompt start');
        await _playPart('sankalpam:${plan.deity.id}:prompt', l.sankalpam, god, prompt);
        if (stale()) return;
      }
      debugPrint('KALPAM_SANKALPAM name pause: ${_nameLine(app)}');
      final r = _resumeName = Completer<void>();
      setState(() => _namePause = true);
      if (_hasName(app)) unawaited(VoiceGuide.instance.speakSankalpamName(_nameLine(app)));
      final timer = Timer(Duration(milliseconds: (namePauseSeconds * 1000).round()), () {
        if (!r.isCompleted) r.complete();
      });
      await r.future;
      timer.cancel();
      _resumeName = null;
      if (stale()) return;
      setState(() => _namePause = false);
      debugPrint('KALPAM_SANKALPAM 05b start');
      await _playPart('sankalpam:${plan.deity.id}:b', l.sankalpam, god, b);
    }
    if (stale()) return;
    debugPrint('KALPAM_SANKALPAM done');
    setState(() => _sankalpamOn = false);
  }

  /// How long the name pause waits before Guruswamy goes on (tests shorten it).
  static double namePauseSeconds = 6;

  bool _hasName(AppState app) => app.devoteeName.trim().isNotEmpty && app.gotra.trim().isNotEmpty;
  String _nameLine(AppState app) => _hasName(app)
      ? '${app.gotra.trim()} గోత్రోద్భవస్య ${app.devoteeName.trim()} నామధేయస్య'
      : 'మీ గోత్రం, మీ పేరు చెప్పండి';
  String _nameTranslit(AppState app) => _hasName(app)
      ? '${app.gotra.trim()} gotrodbhavasya ${app.devoteeName.trim()} namadheyasya'
      : 'Mee gotram, mee peru cheppandi';

  void _stopSankalpam() {
    _sankalpamRun++;
    if (!(_resumeName?.isCompleted ?? true)) _resumeName!.complete();
    _endVoice();
    KalpamAudio.instance.pause();
    setState(() {
      _sankalpamOn = false;
      _namePause = false;
    });
  }

  /// The Sankalpam is always spoken when its step opens (it names the day's
  /// god and the devotee). In Elder Mode every other step is read too.
  void _guide() {
    if (!mounted) return;
    final app = AppScope.read(context);
    final l = lookupAppLocalizations(Locale(app.lang));
    final plan = app.ritualPlan(widget.slot);
    final current = _complete ? null : plan.steps[_step];
    // The Sankalpam plays only when the devotee taps play.
    if (current?.kind == RitualStepKind.sankalpam) return;
    // The day's song flows straight on from the Archana; the god's aarti
    // plays during the aarti step. Both are real recordings, never TTS.
    if (current?.kind == RitualStepKind.song && _bundled(current!.songs).isNotEmpty) {
      _startRecordings(plan, _bundled(current.songs), 'daysong');
      return;
    }
    if (current?.kind == RitualStepKind.aarti && _aartiRecording(plan) != null) {
      _startRecordings(plan, [_aartiRecording(plan)!], 'aarti');
      return;
    }
    if (!app.elderMode) return;
    if (_complete) {
      _speak('${l.ritualComplete}. ${l.poojaCompleteMsg(plan.deity.name.of(app.lang))}');
      return;
    }
    final st = plan.steps[_step];
    final text = switch (st.kind) {
      RitualStepKind.sankalpam => app.sankalpam(deity: plan.deity, vratam: null).full,
      RitualStepKind.suprabhatam || RitualStepKind.chant => '${_title(l, st)}. ${st.stotra!.lines.map((x) => x.script).join(' ')}',
      RitualStepKind.archana => '${l.archana}. ${l.offerFlower}.',
      RitualStepKind.song => '${l.daySong}. ${l.recordingPending}',
      RitualStepKind.offering => '${l.arghyam}. ${l.arghyamDesc}',
      RitualStepKind.deepam => '${l.deepam}. ${l.deepamDesc}',
      RitualStepKind.aarti => '${l.aarti}. ${l.aartiDesc}',
      RitualStepKind.closing => '${l.closingPrayer}. ${l.closingDesc}',
    };
    _speak(text);
  }

  void _speak(String text) {
    _endVoice();
    VoiceGuide.instance.speak(text, lang: AppScope.read(context).lang);
  }

  /// Reads the archana aloud from the current name to the last, one flower
  /// per name, a breath after each, then moves on. The namavali's bundled
  /// recording plays instead of the TTS placeholder once it lands.
  Future<void> _startRecite(RitualPlan plan, RitualStep s) async {
    final app = AppScope.read(context);
    final l = lookupAppLocalizations(Locale(app.lang));
    // Short form (fewer names than the full namavali): the short recording
    // when there is one (Guruswamy Archana 16), else the full one.
    final short = app.archanaFormFor(app.today) == ArchanaForm.short;
    final rec = (short ? Recitation.recordingFor(s.stotra?.shortSung ?? MediaRef.none) : null) ??
        Recitation.recordingFor(s.stotra?.sung ?? MediaRef.none);
    // A Guruswamy Archana recording is the whole archana (its own lead-in
    // and every name): it plays from the start while the devotee offers
    // flowers at their own pace.
    final ChantProgram p = rec != null
        ? recordingProgram(
            id: 'archana:${plan.deity.id}:recording',
            title: s.stotra!.title.of(app.lang),
            artist: plan.deity.name.of(app.lang),
            lang: app.lang,
            asset: rec,
            player: recordingPlayer,
          )
        : ChantProgram(
            id: 'archana:${plan.deity.id}:${s.names.length}',
            engine: ChantEngine(lines: s.names)..seekLine(_offered),
            title: '${l.archana} · ${s.names.length}',
            artist: plan.deity.name.of(app.lang),
            lang: app.lang,
            pauseAfterLine: Delivery.namePause,
          );
    await _startVoice(p, onDone: () => _next(plan));
    if (mounted) setState(() => _reciting = true);
  }

  void _stopRecite() {
    KalpamAudio.instance.pause();
    setState(() {});
  }

  void _next(RitualPlan plan) {
    if (_sankalpamOn) _stopSankalpam();
    _endVoice();
    if (_songs != null) _endSongs();
    if (_step < plan.steps.length - 1) {
      setState(() {
        _step++;
        _offered = 0;
      });
    } else {
      setState(() => _complete = true);
      AppScope.read(context).setRitualDone(widget.slot, true);
    }
    _guide();
  }

  String _title(AppLocalizations l, RitualStep s) => switch (s.kind) {
        RitualStepKind.sankalpam => l.sankalpam,
        RitualStepKind.suprabhatam => l.suprabhatam,
        RitualStepKind.chant => s.stotra!.title.of(l.localeName),
        RitualStepKind.offering => l.arghyam,
        RitualStepKind.deepam => l.deepam,
        RitualStepKind.archana => l.archana,
        RitualStepKind.song => l.daySong,
        RitualStepKind.aarti => l.aarti,
        RitualStepKind.closing => l.closingPrayer,
      };

  IconData _icon(RitualStepKind k) => switch (k) {
        RitualStepKind.sankalpam => Icons.front_hand_outlined,
        RitualStepKind.suprabhatam => Icons.wb_twilight,
        RitualStepKind.chant => Icons.graphic_eq,
        RitualStepKind.offering => Icons.water_drop_outlined,
        RitualStepKind.deepam => Icons.local_fire_department_outlined,
        RitualStepKind.archana => Icons.local_florist_outlined,
        RitualStepKind.song => Icons.music_note_outlined,
        RitualStepKind.aarti => Icons.brightness_7_outlined,
        RitualStepKind.closing => Icons.self_improvement,
      };

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final tt = Theme.of(context).textTheme;
    final plan = app.ritualPlan(widget.slot);
    final sanctumOpen = PoojaSetupBodyGate.openSanctums.contains(plan.deity.id) && !_complete && _step == 0;
    final title = widget.slot == RitualSlot.morning ? (AppLocalizations l) => l.morningRitual : (AppLocalizations l) => l.eveningRitual;

    return Scaffold(
      appBar: AppBar(title: Bi(title, style: tt.titleLarge)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Row(children: [
            Expanded(child: BiL(plan.deity.name, style: tt.titleMedium?.copyWith(color: K.maroon))),
            if (app.dayGodMode) Bi((l) => l.godByDay, style: tt.labelSmall?.copyWith(color: K.gold), align: CrossAxisAlignment.end),
          ]),
          if (widget.slot == RitualSlot.morning && plan.archana != null && _step == 0 && !_complete) ...[
            const SizedBox(height: 12),
            ArchanaFormChips(slot: widget.slot),
          ],
          if (sanctumOpen) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              key: const Key('ritual-sannidhanam'),
              icon: const Icon(Icons.temple_hindu_outlined),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                fullscreenDialog: true,
                builder: (_) => PoojaScreen(
                  deity: plan.deity,
                  vidhanam: app.ritualPlanner.toVidhanam(plan),
                  mode: app.elderMode ? PoojaMode.watch : PoojaMode.handsOn,
                  sankalpamText: app.sankalpam(deity: plan.deity, vratam: null).full,
                  onCompleted: () => AppScope.read(context).setRitualDone(widget.slot, true),
                ),
              )),
              label: Bi((l) => l.performInSannidhanam, style: tt.labelLarge),
            ),
          ],
          const SizedBox(height: 12),
          if (_complete)
            GoldCard(
              key: const Key('ritual-complete'),
              child: Column(children: [
                const Icon(Icons.local_florist, color: K.gold, size: 32),
                const SizedBox(height: 8),
                Bi((l) => l.ritualComplete, style: tt.titleLarge, align: CrossAxisAlignment.center),
                const SizedBox(height: 6),
                Text(context.l.poojaCompleteMsg(context.t(plan.deity.name)), textAlign: TextAlign.center, style: tt.bodyMedium),
                const SizedBox(height: 14),
                FilledButton(onPressed: () => Navigator.of(context).pop(), child: Text(context.l.backToToday)),
              ]),
            ),
          for (final (i, s) in plan.steps.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _stepCard(context, plan, i, s),
            ),
        ],
      ),
    );
  }

  Widget _stepCard(BuildContext context, RitualPlan plan, int i, RitualStep s) {
    final tt = Theme.of(context).textTheme;
    final active = i == _step && !_complete;
    final done = i < _step || _complete;
    final header = Row(children: [
      CircleAvatar(
        radius: 16,
        backgroundColor: done ? K.success : (active ? K.maroon : K.ivoryDeep),
        child: Icon(done ? Icons.check : _icon(s.kind), size: 18, color: done || active ? Colors.white : K.inkSoft),
      ),
      const SizedBox(width: 12),
      Expanded(child: BiPair(_title(context.l, s), _title(context.l2, s), style: tt.titleMedium)),
      if (s.kind == RitualStepKind.archana) Text('${s.names.length}', style: tt.labelLarge?.copyWith(color: K.gold)),
    ]);
    if (!active) return GoldCard(padding: const EdgeInsets.all(12), child: header);

    final app = context.app;
    Widget body;
    switch (s.kind) {
      case RitualStepKind.sankalpam:
        final text = app.sankalpam(deity: plan.deity, vratam: null).full;
        body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.l.sankalpamForGod(context.t(plan.deity.name)),
              key: const Key('sankalpam-for-god'), style: tt.titleSmall?.copyWith(color: K.maroon)),
          const SizedBox(height: 4),
          Text(context.l.sankalpamDesc, style: tt.bodySmall?.copyWith(color: K.inkSoft)),
          const SizedBox(height: 8),
          Text(text, key: const Key('sankalpam-text'), style: tt.bodyMedium?.copyWith(height: 1.6)),
          const SizedBox(height: 10),
          if (_namePause) ...[
            // Guruswamy pauses here for the devotee's own gotram and name.
            Text(_nameLine(app),
                key: const Key('ritual-sankalpam-name-line'),
                style: tt.titleLarge?.copyWith(color: K.maroon, fontFamily: K.teluguSerif, height: 1.4)),
            Text(_nameTranslit(app), style: tt.bodyMedium?.copyWith(color: K.inkSoft)),
            const SizedBox(height: 8),
            OutlinedButton(
              key: const Key('ritual-sankalpam-resume'),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              onPressed: () {
                final r = _resumeName;
                if (r != null && !r.isCompleted) r.complete();
              },
              child: Text(context.l.next),
            ),
            const SizedBox(height: 8),
          ],
          if (RitualScreen.recordedSankalpam(plan.deity) == null)
            PlaceholderChip(context.l.placeholderVoice)
          else if (_sankalpamOn)
            OutlinedButton.icon(
              key: const Key('stop-sankalpam'),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              onPressed: _stopSankalpam,
              icon: const Icon(Icons.stop),
              label: Text(context.l.stop),
            )
          else
            FilledButton.icon(
              key: const Key('speak-sankalpam'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52), backgroundColor: K.saffron),
              onPressed: () => _speakSankalpam(plan),
              icon: const Icon(Icons.record_voice_over),
              label: Text(context.l.speakSankalpam),
            ),
          _actions(context, plan),
        ]);
      case RitualStepKind.suprabhatam || RitualStepKind.chant:
        final st = s.stotra!;
        body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final line in st.lines) ...[
            Text(line.script, style: tt.titleMedium?.copyWith(fontFamily: K.teluguSerif, color: K.maroon)),
            Text(line.translit, style: tt.bodySmall?.copyWith(color: K.inkSoft)),
            const SizedBox(height: 6),
          ],
          if (!st.complete) PlaceholderChip(context.l.sampleText),
          if (Recitation.usesPlaceholder(st.sung)) ...[const SizedBox(height: 4), PlaceholderChip(context.l.placeholderVoice)],
          _actions(context, plan, listen: st.lines.map((l) => l.script).join(' ')),
        ]);
      case RitualStepKind.archana:
        final n = s.names.length;
        final cur = s.names[_offered.clamp(0, n - 1)];
        body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.l.nameOf(_offered + 1, n), style: tt.labelLarge?.copyWith(color: K.gold)),
          const SizedBox(height: 6),
          Text(cur.script, key: const Key('ritual-name'), style: tt.headlineSmall?.copyWith(fontFamily: K.teluguSerif, color: K.maroon)),
          Text(cur.translit, style: tt.bodyMedium),
          Text(context.t(cur.meaning), style: tt.bodySmall?.copyWith(color: K.inkSoft)),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(value: _offered / n, minHeight: 6, backgroundColor: K.ivoryDeep,
                valueColor: const AlwaysStoppedAnimation(K.saffron)),
          ),
          const SizedBox(height: 12),
          if (!_reciting || !(_voice?.playing ?? false))
            FilledButton.icon(
              key: const Key('recite-archana'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52), backgroundColor: K.saffron),
              icon: const Icon(Icons.record_voice_over),
              label: Text(context.l.reciteArchana(n)),
              onPressed: () => _reciting && _voice != null ? KalpamAudio.instance.play() : _startRecite(plan, s),
            )
          else
            OutlinedButton.icon(
              key: const Key('recite-stop'),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              icon: const Icon(Icons.pause),
              label: Text(context.l.pause),
              onPressed: _stopRecite,
            ),
          const SizedBox(height: 6),
          if (Recitation.usesPlaceholder(s.stotra?.sung ?? MediaRef.none)) PlaceholderChip(context.l.placeholderVoice),
          const SizedBox(height: 10),
          FilledButton.icon(
            key: const Key('offer-flower'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
            icon: const Icon(Icons.local_florist),
            label: Text(context.l.offerFlower),
            onPressed: () {
              if (_reciting && _voice != null) {
                // Reciting: the flower moves the voice to the next name.
                _offered + 1 >= n ? _next(plan) : _voice!.next();
                return;
              }
              VoiceGuide.instance.speakLine(cur, lang: app.lang);
              if (_offered + 1 >= n) {
                _next(plan);
              } else {
                setState(() => _offered++);
              }
            },
          ),
        ]);
      case RitualStepKind.offering:
        body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.l.arghyamDesc, style: tt.bodyMedium),
          _actions(context, plan),
        ]);
      case RitualStepKind.deepam:
        body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(context.l.deepamDesc, style: tt.bodyMedium), _actions(context, plan)]);
      case RitualStepKind.song:
        final ready = _bundled(s.songs);
        body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.l.daySongDesc, style: tt.bodySmall?.copyWith(color: K.inkSoft)),
          for (final x in s.songs) _songTile(context, x, ready.contains(x)),
          if (ready.isEmpty) PlaceholderChip(context.l.recordingPending) else _songControls(context),
          _actions(context, plan),
        ]);
      case RitualStepKind.aarti:
        final rec = _aartiRecording(plan);
        body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.l.aartiDesc, style: tt.bodyMedium),
          if (rec != null) ...[_songTile(context, rec, true), _songControls(context)],
          _actions(context, plan),
        ]);
      case RitualStepKind.closing:
        body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.l.closingDesc, style: tt.bodyMedium),
          Text(context.t(plan.deity.closingName), style: tt.bodySmall?.copyWith(color: K.inkSoft)),
          _actions(context, plan),
        ]);
    }
    return GoldCard(
      key: Key('ritual-step-$i'),
      color: K.card,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [header, const SizedBox(height: 12), body]),
    );
  }

  Widget _songTile(BuildContext context, RitualSong x, bool bundled) {
    final tt = Theme.of(context).textTheme;
    final list = _songs;
    final now = list != null && _songItems.indexOf(x) == list.queueIndex && !list.finished;
    return ListTile(
      key: ValueKey('song-${x.id}'),
      contentPadding: EdgeInsets.zero,
      dense: true,
      leading: Icon(now ? Icons.graphic_eq : Icons.music_note_outlined, color: now ? K.maroon : K.gold),
      title: Text(context.t(x.title), style: tt.titleSmall?.copyWith(fontWeight: now ? FontWeight.w700 : null)),
      subtitle: bundled ? null : Text(context.l.recordingPending, style: tt.bodySmall?.copyWith(color: K.inkSoft)),
    );
  }

  Widget _songControls(BuildContext context) {
    final list = _songs;
    final playing = list?.playing ?? false;
    return Row(children: [
      FilledButton.icon(
        key: const Key('song-play'),
        style: FilledButton.styleFrom(minimumSize: const Size(140, 48), backgroundColor: K.saffron),
        onPressed: list == null ? () => _guide() : () => playing ? KalpamAudio.instance.pause() : KalpamAudio.instance.play(),
        icon: Icon(playing ? Icons.pause : Icons.play_arrow),
        label: Text(playing ? context.l.pause : context.l.listen),
      ),
      const SizedBox(width: 8),
      if (list != null && list.queueIndex + 1 < list.queueTitles.length)
        TextButton(key: const Key('song-next'), onPressed: list.next, child: Text(context.l.nextSong)),
    ]);
  }

  Widget _actions(BuildContext context, RitualPlan plan, {String? listen}) {
    final listenButton = listen == null
        ? null
        : OutlinedButton.icon(
            onPressed: () => _speak(listen),
            icon: const Icon(Icons.volume_up_outlined),
            label: Text(context.l.listen),
          );
    final done = FilledButton(
      key: const Key('ritual-next'),
      style: FilledButton.styleFrom(minimumSize: const Size(120, 48)),
      onPressed: () => _next(plan),
      child: Text(context.l.markDone),
    );
    // Elder Mode: full-width buttons, one above the other.
    if (context.app.elderMode) {
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (listenButton != null) ...[listenButton, const SizedBox(height: 10)],
          done,
        ]),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(children: [?listenButton, const Spacer(), done]),
    );
  }
}

/// Full / short archana for today (remembered as the next day's default).
class ArchanaFormChips extends StatelessWidget {
  const ArchanaFormChips({super.key, required this.slot});
  final RitualSlot slot;
  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final planner = app.ritualPlanner;
    final form = app.archanaFormFor(app.today);
    final tt = Theme.of(context).textTheme;
    return Wrap(spacing: 8, children: [
      for (final f in ArchanaForm.values)
        ChoiceChip(
          key: Key('archana-form-${f.name}'),
          selected: form == f,
          onSelected: (_) => app.setArchanaForm(f),
          label: Bi(
            (l) => f == ArchanaForm.full
                ? l.archanaFullN(planner.archanaNames(app.deity, f).length)
                : l.archanaShortN(planner.archanaNames(app.deity, f).length),
            style: tt.labelLarge,
          ),
        ),
    ]);
  }
}
