import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../core/audio/audio_program.dart';
import '../../core/audio/kalpam_audio.dart';
import '../../core/audio/sequence_program.dart';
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

  /// With no recording, a text-only step stays [silentStepDwell] and each
  /// Archana name [silentNameDwell] on screen, then the ritual moves on by
  /// itself (founder contract: no tap anywhere once started).
  static Duration silentStepDwell = const Duration(seconds: 8);
  static Duration silentNameDwell = const Duration(seconds: 3);

  /// The god's recorded Sankalpam, split around the devotee's own name and
  /// gotram (Ayyappa: Guruswamy 05a, his prompt, the pause, 05b). Null when
  /// the god has no recorded Sankalpam yet.
  static PoojaStep? recordedSankalpam(DeityPack d) {
    PoojaStep? whole;
    for (final v in d.poojas) {
      for (final st in v.steps) {
        if (st.upachara != 'sankalpam') continue;
        // 05a and the prompt are god-neutral; 05b is the god's own half.
        if (Recitation.recordingFor(st.voiceBeforeName) != null) return st;
        if (whole == null && Recitation.recordingFor(st.voice) != null) whole = st;
      }
    }
    return whole;
  }

  /// The morning ritual as ONE queue (founder's sequence contract, 29 Nov
  /// 2026): 05a, Guruswamy's prompt, the exact 5.0 s name pause, 05b, the
  /// 16-name Archana, the closing slot, then the day god's song. Nothing
  /// else enters it. Null when the god has no split recorded Sankalpam.
  static List<Segment>? morningQueue(RitualPlan plan, AppLocalizations l) {
    if (plan.slot != RitualSlot.morning) return null;
    final st = recordedSankalpam(plan.deity);
    final a = st == null ? null : Recitation.recordingFor(st.voiceBeforeName);
    final b = st == null ? null : Recitation.recordingFor(st.voiceAfterName);
    if (a == null) return null;
    final prompt = Recitation.recordingFor(st!.voiceNamePrompt);
    final archana = plan.archana;
    // The short (16-name) recording when there is one, else the god's full
    // Archana recording: the queue never stops at the Archana to wait for a
    // tap (build 20: Shiva's flow went quiet after the name pause).
    final archanaRec = archana == null
        ? null
        : Recitation.recordingFor(archana.stotra?.shortSung ?? MediaRef.none) ??
            Recitation.recordingFor(archana.stotra?.sung ?? MediaRef.none);
    // The moola mantram opens the Archana (founder, 29 Nov 2026); it enters
    // the queue once its recording is bundled.
    final mantram = stepRecording(plan.steps.where((s) => s.kind == RitualStepKind.mantram).firstOrNull);
    final closing = Recitation.recordingFor(closingRef(plan.deity));
    // An Archana with no recording yet stays the devotee's own (names on
    // screen, one flower each): the queue then covers the Sankalpam and the
    // mantram, and the ritual goes on step by step from the Archana.
    final upToArchana = archana != null && archanaRec == null;
    // Ayyappa only: his saranam x3 opens the Sankalpam (founder, 29 Nov 2026).
    final opening = Recitation.recordingFor(st.voiceOpening);
    return [
      if (opening != null) Segment(id: 'opening', title: l.sankalpam, asset: opening),
      Segment(id: 'sankalpam-05a', title: l.sankalpam, asset: a),
      if (prompt != null) Segment(id: 'sankalpam-prompt', title: l.sankalpam, asset: prompt),
      Segment(id: 'name-pause', title: l.sankalpam, asset: pauseAsset),
      // The god's own 05b; until its Guruswamy render lands the queue goes
      // on from the pause and the rest of the Sankalpam stays on screen.
      if (b != null) Segment(id: 'sankalpam-05b', title: l.sankalpam, asset: b),
      if (mantram != null) Segment(id: 'mantram', title: l.moolaMantram, asset: Recitation.recordingFor(mantram.audio)!),
      if (archanaRec != null) Segment(id: 'archana-16', title: l.archana, asset: archanaRec),
      if (closing != null && !upToArchana) Segment(id: 'archana-closing', title: l.archana, asset: closing),
      for (final st in plan.steps)
        if (st.kind == RitualStepKind.song && !upToArchana)
          for (final x in _bundled(st.songs)) Segment(id: 'song:${x.id}', title: x.title.of(l.localeName), asset: Recitation.recordingFor(x.audio)!),
    ];
  }

  /// The bundled recording that IS this step (Suprabhatam, chant or moola
  /// mantram), or null: then the text is shown silently (founder decision
  /// G, 29 Nov 2026: no device voice in these flows).
  static RitualSong? stepRecording(RitualStep? s) {
    final st = s?.stotra;
    if (s == null || st == null) return null;
    if (s.kind != RitualStepKind.suprabhatam && s.kind != RitualStepKind.chant && s.kind != RitualStepKind.mantram) return null;
    if (Recitation.recordingFor(st.sung) == null) return null;
    return RitualSong(id: st.id, title: st.title, audio: st.sung);
  }

  /// What each step of [plan] plays, in order: the asset of every recording,
  /// `silent` where the text is shown with no audio. Logged as KALPAM_QUEUE
  /// when the ritual opens (playback proof per weekday god).
  static List<String> audioPlan(RitualPlan plan, AppLocalizations l) {
    final queue = morningQueue(plan, l);
    final at = plan.steps.indexWhere((s) => s.kind == RitualStepKind.archana);
    if (queue != null && at >= 0 && !queue.any((s) => s.id == 'archana-16')) {
      // The queue covers the Sankalpam (and mantram); the ritual goes on step
      // by step from the Archana, which has no recording yet.
      final rest = _stepPlan(plan, plan.steps.skip(at).toList());
      final m = plan.steps.where((s) => s.kind == RitualStepKind.mantram).firstOrNull;
      return [
        for (final s in queue) '${s.id}=${s.asset}',
        // No recording: its line is shown at the top of the Archana.
        if (m != null && !queue.any((s) => s.id == 'mantram')) 'mantram:${m.stotra!.id}=silent-text',
        ...rest,
      ];
    }
    if (queue != null) {
      final out = [for (final s in queue) '${s.id}=${s.asset}'];
      // A moola mantram with no recording is not queued (no dead air): its
      // line is shown at the top of the Archana instead.
      final m = plan.steps.where((s) => s.kind == RitualStepKind.mantram).firstOrNull;
      final at = out.indexWhere((x) => x.startsWith('archana-16'));
      if (m != null && !out.any((x) => x.startsWith('mantram')) && at >= 0) out.insert(at, 'mantram:${m.stotra!.id}=silent-text');
      return out;
    }
    return _stepPlan(plan, plan.steps);
  }

  static List<String> _stepPlan(RitualPlan plan, List<RitualStep> steps) {
    String? rec(MediaRef r) => Recitation.recordingFor(r);
    final d = plan.deity;
    final out = <String>[];
    for (final st in steps) {
      final k = st.kind.name;
      switch (st.kind) {
        case RitualStepKind.suprabhatam || RitualStepKind.chant || RitualStepKind.mantram:
          final r = stepRecording(st);
          out.add(r == null ? '$k:${st.stotra!.id}=silent' : '$k:${st.stotra!.id}=${rec(r.audio)}');
        case RitualStepKind.archana:
          final r = rec(st.stotra?.shortSung ?? MediaRef.none) ?? rec(st.stotra?.sung ?? MediaRef.none);
          out.add('$k:${st.names.length}=${r ?? 'silent'}');
        case RitualStepKind.song:
          final ready = _bundled(st.songs);
          out.add(ready.isEmpty ? '$k=none-bundled' : [for (final x in ready) 'song:${x.id}=${rec(x.audio)}'].join(' '));
        case RitualStepKind.aarti:
          final played = {for (final s in plan.steps) for (final x in s.songs) x.audio.uri};
          final r = d.closingType == 'aarti' && !played.contains(d.closingAudio.uri) ? rec(d.closingAudio) : null;
          out.add('$k=${r ?? 'silent'}');
        default:
          out.add('$k=silent');
      }
    }
    return out;
  }

  /// Guruswamy's Archana closing (Sarve Jana Sukhino Bhavantu and the
  /// completion announcement), once it is bundled.
  static MediaRef closingRef(DeityPack d) => MediaRef('manifest://audio.gs.${d.id}.archana_closing');

  /// Recordings of [songs] that are in this build.
  static List<RitualSong> _bundled(List<RitualSong> songs) =>
      [for (final x in songs) if (Recitation.recordingFor(x.audio) != null) x];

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

  /// The whole morning ritual as one gapless queue ([RitualScreen.morningQueue]).
  SequenceProgram? _seq;
  Timer? _seqTicker;

  /// A step with no recording shows its text, then the ritual moves on by
  /// itself (founder contract, 29 Nov 2026: no tap anywhere once started).
  Timer? _autoNext;

  /// The completion line on screen (Sankalpam / Archana finished).
  String? _banner;

  /// The day's song after the Archana (or the god's aarti): real
  /// recordings, played in order through the audio service.
  PlaylistProgram? _songs;
  List<RitualSong> _songItems = const [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_spokeFirst) {
      _spokeFirst = true;
      final app = AppScope.read(context);
      final plan = app.ritualPlan(widget.slot);
      final steps = RitualScreen.audioPlan(plan, lookupAppLocalizations(Locale(app.lang)));
      debugPrint('KALPAM_QUEUE ritual-steps:${plan.deity.id}:${widget.slot.name} ${steps.length} parts: '
          '${[for (final (i, x) in steps.indexed) '${i + 1}.$x'].join(' ')}');
      WidgetsBinding.instance.addPostFrameCallback((_) => _guide());
    }
  }

  @override
  void dispose() {
    _autoNext?.cancel();
    _endSequence();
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

  static List<RitualSong> _bundled(List<RitualSong> songs) => RitualScreen._bundled(songs);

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

  /// Plays the whole morning ritual by itself: no tap at any point once it
  /// has started (founder's sequence contract, 29 Nov 2026).
  Future<void> _startSequence(RitualPlan plan, List<Segment> queue) async {
    final make = sequencePlayer;
    if (make == null) return;
    final app = AppScope.read(context);
    _endVoice();
    _endSongs();
    _endSequence();
    final p = SequenceProgram(
      id: 'ritual:${plan.deity.id}',
      segments: queue,
      title: lookupAppLocalizations(Locale(app.lang)).morningRitual,
      artist: plan.deity.name.of(app.lang),
      player: make,
    );
    p.onSegment = (i) => _onSegment(plan, p, i);
    p.onFinished = () {
      if (!mounted || !identical(_seq, p)) return;
      _seqTicker?.cancel();
      // The queue stopped before an Archana that has no recording yet: the
      // ritual goes on from the Archana, step by step.
      final at = plan.steps.indexWhere((s) => s.kind == RitualStepKind.archana);
      if (at >= 0 && !p.segments.any((s) => s.id == 'archana-16') && _step <= at) {
        _endSequence();
        setState(() {
          _step = at;
          _offered = 0;
          _namePause = false;
          _sankalpamOn = false;
        });
        _guide();
        return;
      }
      setState(() {
        _complete = true;
        _namePause = false;
        _sankalpamOn = false;
      });
      AppScope.read(context).setRitualDone(widget.slot, true);
    };
    p.addListener(_onSeq);
    _seq = p;
    setState(() => _sankalpamOn = true);
    _seqTicker = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (mounted && (_seq?.playing ?? false) && _seq!.segment.id == 'archana-16') _syncArchanaName(plan);
    });
    await KalpamAudio.instance.attach(p);
    await KalpamAudio.instance.play();
  }

  void _onSeq() {
    if (mounted) setState(() {});
  }

  void _endSequence() {
    _seqTicker?.cancel();
    _seqTicker = null;
    final p = _seq;
    _seq = null;
    if (p == null) return;
    p.onFinished = null;
    p.onSegment = null;
    p.removeListener(_onSeq);
    KalpamAudio.instance.detach(p).whenComplete(p.dispose);
  }

  int _stepOf(RitualPlan plan, RitualStepKind k) {
    final i = plan.steps.indexWhere((s) => s.kind == k);
    return i < 0 ? _step : i;
  }

  /// Follows the queue on screen: the Sankalpam card, the name line during
  /// the pause, the Archana name by name, the completion lines, the song.
  void _onSegment(RitualPlan plan, SequenceProgram p, int i) {
    if (!mounted || !identical(_seq, p)) return;
    final app = AppScope.read(context);
    final l = lookupAppLocalizations(Locale(app.lang));
    final id = p.segments[i].id;
    final prev = i > 0 ? p.segments[i - 1].id : '';
    setState(() {
      _namePause = id == 'name-pause';
      if (id.startsWith('sankalpam') || id == 'name-pause') {
        _step = _stepOf(plan, RitualStepKind.sankalpam);
      } else if (id == 'mantram') {
        _step = _stepOf(plan, RitualStepKind.mantram);
      } else if (id == 'archana-16') {
        _step = _stepOf(plan, RitualStepKind.archana);
        _offered = 0;
      } else if (id == 'archana-closing') {
        _step = _stepOf(plan, RitualStepKind.archana);
      } else if (id.startsWith('song:')) {
        _step = _stepOf(plan, RitualStepKind.song);
      }
      if (prev == 'sankalpam-05b' || (prev == 'name-pause' && id != 'sankalpam-05b')) _banner = l.sankalpamCompleted;
      // The closing slot: Guruswamy's file when bundled, else the line on
      // screen as the Archana's last name ends.
      if (id == 'archana-closing') _banner = l.archanaCompletedClosing;
      if (prev == 'archana-16' && id != 'archana-closing') _banner = l.archanaCompletedClosing;
    });
    if (id == 'name-pause') {
      debugPrint('KALPAM_SANKALPAM name pause: ${_nameLine(app)} (5.0 s)');
      if (_hasName(app)) unawaited(VoiceGuide.instance.speakSankalpamName(_nameLine(app)));
    }
  }

  /// The Archana recording's name on screen, from its position (its ~1 s
  /// tanpura lead-in first).
  void _syncArchanaName(RitualPlan plan) {
    final p = _seq;
    final a = plan.archana;
    if (p == null || a == null || a.names.isEmpty) return;
    final total = p.segmentDuration?.inMilliseconds ?? 0;
    if (total <= 0) return;
    const lead = 1000;
    final t = (p.segmentPosition.inMilliseconds - lead).clamp(0, total);
    final n = ((t / (total - lead)) * a.names.length).floor().clamp(0, a.names.length - 1);
    if (n != _offered) setState(() => _offered = n);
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
    if (a == null) {
      debugPrint('KALPAM_SANKALPAM whole step 05');
      await _playPart('sankalpam:${plan.deity.id}', l.sankalpam, god, Recitation.recordingFor(st.voice)!);
    } else {
      final opening = Recitation.recordingFor(st.voiceOpening);
      if (opening != null) {
        debugPrint('KALPAM_SANKALPAM opening start');
        await _playPart('sankalpam:${plan.deity.id}:opening', l.sankalpam, god, opening);
        if (stale()) return;
      }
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
      if (b != null) {
        debugPrint('KALPAM_SANKALPAM 05b start');
        await _playPart('sankalpam:${plan.deity.id}:b', l.sankalpam, god, b);
      } else {
        debugPrint('KALPAM_SANKALPAM 05b for ${plan.deity.id} not rendered yet: text on screen');
      }
    }
    if (stale()) return;
    debugPrint('KALPAM_SANKALPAM done');
    setState(() => _sankalpamOn = false);
  }

  /// How long the name pause waits before Guruswamy goes on (tests shorten it).
  /// Founder decision (29 Nov 2026): exactly 5 seconds, no tap.
  static double namePauseSeconds = 5;

  bool _hasName(AppState app) => app.devoteeName.trim().isNotEmpty && app.gotra.trim().isNotEmpty;
  String _nameLine(AppState app) => _hasName(app)
      ? '${app.gotra.trim()} గోత్రోద్భవస్య ${app.devoteeName.trim()} నామధేయస్య'
      : 'మీ గోత్రం, మీ పేరు చెప్పండి';
  String _nameTranslit(AppState app) => _hasName(app)
      ? '${app.gotra.trim()} gotrodbhavasya ${app.devoteeName.trim()} namadheyasya'
      : 'Mee gotram, mee peru cheppandi';

  void _stopSankalpam() {
    _endSequence();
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
    // Suprabhatam, chants and the moola mantram: the recording that is the
    // chant plays when its step opens, then the ritual moves on. With no
    // recording the text is shown silently.
    final chantRec = RitualScreen.stepRecording(current);
    if (chantRec != null) {
      _startRecordings(plan, [chantRec], current!.kind.name);
      return;
    }
    // The Archana starts by itself: Guruswamy's recording, or with none yet
    // the names one by one on screen; then the ritual goes on.
    if (current?.kind == RitualStepKind.archana) {
      final st = current!.stotra;
      final rec = Recitation.recordingFor(st?.shortSung ?? MediaRef.none) ?? Recitation.recordingFor(st?.sung ?? MediaRef.none);
      if (rec != null) {
        debugPrint('KALPAM_RITUAL ${plan.deity.id} archana recording starts by itself');
        unawaited(_startRecite(plan, current));
        return;
      }
      // No recording yet: the names go by on screen, one every
      // [RitualScreen.silentNameDwell], silently (no device voice), then the ritual
      // moves on. A flower tap still offers the name at the devotee's pace.
      final at = _step;
      debugPrint('KALPAM_RITUAL ${plan.deity.id} archana has no recording: names on screen, moving on by itself');
      _autoNext?.cancel();
      _autoNext = Timer.periodic(RitualScreen.silentNameDwell, (tm) {
        if (!mounted || _complete || _step != at || _voice != null) {
          tm.cancel();
          return;
        }
        if (_offered < current.names.length - 1) {
          setState(() => _offered++);
        } else {
          tm.cancel();
          _next(plan);
        }
      });
      return;
    }
    if (current != null) {
      final at = _step;
      _autoNext?.cancel();
      _autoNext = Timer(RitualScreen.silentStepDwell, () {
        if (!mounted || _complete || _step != at || _voice != null || _songs != null) return;
        debugPrint('KALPAM_RITUAL ${plan.deity.id} step ${at + 1} ${current.kind.name}: text only, moving on by itself');
        _next(plan);
      });
    }
    if (!app.elderMode) return;
    if (_complete) {
      _speak('${l.ritualComplete}. ${l.poojaCompleteMsg(plan.deity.name.of(app.lang))}');
      return;
    }
    final st = plan.steps[_step];
    final text = switch (st.kind) {
      RitualStepKind.sankalpam => app.sankalpam(deity: plan.deity, vratam: null).full,
      RitualStepKind.suprabhatam || RitualStepKind.chant || RitualStepKind.mantram => '${_title(l, st)}. ${st.stotra!.lines.map((x) => x.script).join(' ')}',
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
    _autoNext?.cancel();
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
        RitualStepKind.mantram => l.moolaMantram,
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
        RitualStepKind.mantram => Icons.self_improvement_outlined,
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
    final sanctumOpen = PoojaSetupBodyGate.ritualSanctums.contains(plan.deity.id) && !_complete && _step == 0;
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
          if (_banner != null) ...[
            const SizedBox(height: 12),
            GoldCard(
              key: const Key('ritual-banner'),
              color: K.card,
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                const Icon(Icons.check_circle, color: K.success),
                const SizedBox(width: 10),
                Expanded(child: Text(_banner!, style: tt.titleMedium?.copyWith(color: K.maroon, fontFamily: K.teluguSerif))),
              ]),
            ),
          ],
          if (_seq != null && !_complete) ...[
            const SizedBox(height: 12),
            // ±10 s beside Play/Pause (founder addendum 2): inside the step
            // that is playing, never into the next one; not on the pause.
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              IconButton(
                key: const Key('ritual-seek-back'),
                tooltip: context.l.seekBack10,
                iconSize: 36,
                constraints: const BoxConstraints(minWidth: 60, minHeight: 60),
                onPressed: _seq!.canSeek ? () => _seq!.seekBy(const Duration(seconds: -10)) : null,
                icon: const Icon(Icons.replay_10_rounded, color: K.maroon),
              ),
              const SizedBox(width: 12),
              IconButton.filled(
                key: const Key('ritual-play-pause'),
                tooltip: _seq!.playing ? context.l.pause : context.l.resume,
                iconSize: 36,
                style: IconButton.styleFrom(backgroundColor: K.saffron, minimumSize: const Size(64, 64)),
                onPressed: () => _seq!.playing ? KalpamAudio.instance.pause() : KalpamAudio.instance.play(),
                icon: Icon(_seq!.playing ? Icons.pause : Icons.play_arrow, color: Colors.white),
              ),
              const SizedBox(width: 12),
              IconButton(
                key: const Key('ritual-seek-forward'),
                tooltip: context.l.seekForward10,
                iconSize: 36,
                constraints: const BoxConstraints(minWidth: 60, minHeight: 60),
                onPressed: _seq!.canSeek ? () => _seq!.seekBy(const Duration(seconds: 10)) : null,
                icon: const Icon(Icons.forward_10_rounded, color: K.maroon),
              ),
            ]),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('ritual-stop'),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              onPressed: _stopSankalpam,
              icon: const Icon(Icons.stop),
              label: Text(context.l.stop),
            ),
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
                  // Founder rule (6 Dec 2026): a pooja starts in Darshan
                  // mode; Hands-on is chosen inside the pooja, not before.
                  mode: PoojaMode.watch,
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
            Builder(builder: (context) {
              final queue = RitualScreen.morningQueue(plan, context.l);
              return FilledButton.icon(
                key: const Key('speak-sankalpam'),
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52), backgroundColor: K.saffron),
                onPressed: () => queue != null ? _startSequence(plan, queue) : _speakSankalpam(plan),
                icon: Icon(queue != null ? Icons.play_arrow : Icons.record_voice_over),
                label: Text(queue != null ? context.l.playRitual : context.l.speakSankalpam),
              );
            }),
          _actions(context, plan),
        ]);
      case RitualStepKind.suprabhatam || RitualStepKind.chant || RitualStepKind.mantram:
        final st = s.stotra!;
        final rec = RitualScreen.stepRecording(s);
        final mantram = s.kind == RitualStepKind.mantram;
        body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // The recording plays (title and controls only: no sample lines
          // under a real recording). With no recording the text is shown
          // and nothing is spoken.
          if (rec != null && !mantram) ...[_songTile(context, rec, true), _songControls(context)]
          else ...[
            for (final line in st.lines) ...[
              Text(line.script,
                  key: mantram ? const Key('ritual-mantram') : null,
                  style: (mantram ? tt.headlineSmall : tt.titleMedium)?.copyWith(fontFamily: K.teluguSerif, color: K.maroon)),
              Text(line.translit, style: tt.bodySmall?.copyWith(color: K.inkSoft)),
              const SizedBox(height: 6),
            ],
            if (rec != null) _songControls(context)
            else ...[
              if (!st.complete) PlaceholderChip(context.l.sampleText),
              const SizedBox(height: 4),
              PlaceholderChip(context.l.placeholderVoice),
            ],
          ],
          _actions(context, plan),
        ]);
      case RitualStepKind.archana:
        final n = s.names.length;
        final cur = s.names[_offered.clamp(0, n - 1)];
        final opening = plan.steps.where((x) => x.kind == RitualStepKind.mantram).firstOrNull?.stotra;
        body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // The Archana opens with the god's moola mantram (founder, 29 Nov).
          if (opening != null) ...[
            Text('${opening.lines.first.script} · ${opening.lines.first.translit}',
                key: const Key('ritual-archana-opening'),
                style: tt.titleSmall?.copyWith(color: K.maroon, fontFamily: K.teluguSerif)),
            const SizedBox(height: 6),
          ],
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
          if (_seq != null)
            const SizedBox.shrink()
          // D-A: "Recite" only when a recording exists; never a silent read.
          else if (Recitation.recordingFor(s.stotra?.shortSung ?? MediaRef.none) == null && Recitation.usesPlaceholder(s.stotra?.sung ?? MediaRef.none))
            const SizedBox.shrink()
          else if (!_reciting || !(_voice?.playing ?? false))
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
          if (Recitation.recordingFor(s.stotra?.shortSung ?? MediaRef.none) == null && Recitation.usesPlaceholder(s.stotra?.sung ?? MediaRef.none))
            PlaceholderChip(context.l.placeholderVoice),
          const SizedBox(height: 10),
          if (_seq == null) FilledButton.icon(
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
              // D-A: nothing goes to a device voice (the name is on screen).
              if (VoiceGuide.deviceTts) VoiceGuide.instance.speakLine(cur, lang: app.lang);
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

  Widget _actions(BuildContext context, RitualPlan plan) {
    // The ritual plays by itself once started: no "mark done" taps.
    if (_seq != null) return const SizedBox.shrink();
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
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [done]),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(children: [const Spacer(), done]),
    );
  }
}

