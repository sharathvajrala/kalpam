/// Pooja state machine shared by Hands-on and Watch modes.
///
/// * Hands-on: the voice guide speaks the instruction, then WAITS. The step
///   completes only after the required number of actions, recognised either
///   by [recognizer] (raw input from the Flutter sanctum) or reported by the
///   3D engine as `actionDone`.
/// * Watch Mode: the step's [WatchChoreography] timeline is sent to the
///   sanctum cue by cue; the step completes when the timeline ends.
///
/// Every pooja opens with the spoken Sankalpam and ends with the god's
/// closing. No points or streaks exist in here (reverence rule).
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/audio/audio_program.dart' show QueueGuard;
import '../core/audio/kalpam_audio.dart' show KalpamAudio;
import '../core/audio/sequence_program.dart';
import '../core/content/models.dart';
import 'choreography.dart';
import 'gestures.dart';
import 'sanctum_bridge.dart';

enum PoojaMode { handsOn, watch }

/// The mode a flow actually runs in, given the mode that was requested.
///
/// Founder rule (5 Dec 2026): vratams — and the sankalpams spoken for
/// them — are Darshan (Watch) mode ONLY. A vratam flow is performed for
/// the devotee with Guruswamy guidance; it has no Hands-on variant and
/// no mode picker, whatever mode the caller asked for. Everyday Archana
/// and Daily Pooja flows keep the requested mode (both modes offered).
/// Every vratam entry point resolves through here (the session
/// constructor included), so a new vratam — Satyanarayana next —
/// inherits the rule by marking its vidhanam [PoojaFlowKind.vratam].
PoojaMode modeForFlow({required PoojaVidhanam vidhanam, required PoojaMode requested}) =>
    vidhanam.isVratam ? PoojaMode.watch : requested;

/// [stopped]: the devotee pressed Stop (or left); nothing is marked done
/// and Resume re-enters the current step.
enum PoojaStatus { notStarted, running, paused, stopped, closing, completed }

/// Global gate: while any pooja is active, no notifications may fire.
class NotificationGate {
  NotificationGate._();
  static final ValueNotifier<bool> poojaActive = ValueNotifier(false);
  static bool get allowNotifications => !poojaActive.value;
}

/// Where spoken guidance goes. Each step plays its pre-rendered Guruswamy
/// recording (decision of 28 Nov 2026: every male voice is a Guruswamy MP3,
/// the device TTS no longer speaks). [speak] remains for lines that have no
/// recording yet; the app's port keeps those silent.
/// A voice that can get the next recording ready while the current one
/// plays, so steps join with no dead air.
abstract class PreloadingVoice {
  void preload(MediaRef ref);
}

/// A voice whose current recording can move ±10 s (founder addendum 2).
abstract class SeekableVoice {
  bool get hasTrack;
  Future<void> seekBy(Duration d);
}

abstract class VoicePort {
  void speak(String text);

  /// Plays [ref]'s bundled recording and completes when it ends or is
  /// stopped. Null when no recording is bundled for [ref].
  Future<void>? play(MediaRef ref);

  /// The devotee's filled "{gotram} gotrodbhavasya {name} namadheyasya" line,
  /// the one founder-approved device-voice line: a male Telugu device voice
  /// on Android; never spoken on iOS (no male Telugu voice there), where it
  /// is only shown. Completes when spoken (at once when not spoken).
  Future<void> sayName(String te);
  void stop();
}

class SilentVoice implements VoicePort {
  final List<String> log = [];
  final List<String> played = [];
  @override
  void speak(String text) => log.add(text);
  @override
  Future<void>? play(MediaRef ref) {
    played.add(ref.uri);
    return null;
  }

  @override
  Future<void> sayName(String te) async => log.add(te);

  @override
  void stop() {}
}

class PoojaSession extends ChangeNotifier {
  /// The requested [mode] is resolved through the shared flow rule
  /// ([modeForFlow]): a vratam session runs Darshan-only however it was
  /// launched.
  PoojaSession({
    required this.deity,
    required this.vidhanam,
    required PoojaMode mode,
    required this.bridge,
    required this.lang,
    this.sankalpamText = '',
    this.devoteeName = '',
    this.gotra = '',
    this.namePauseSeconds = 5,
    this.sanctumExtra = const {},
    VoicePort? voice,
    this.timeScale = 1.0,
    this.choreography = const WatchChoreography(),
    this.sequencePlayer,
    this.resolve,
  }) : mode = modeForFlow(vidhanam: vidhanam, requested: mode),
       voice = voice ?? SilentVoice() {
    _sub = bridge.events.listen(_onEvent);
  }

  final DeityPack deity;
  final PoojaVidhanam vidhanam;

  /// The mode this session runs in — for a vratam flow always
  /// [PoojaMode.watch] (see [modeLocked]).
  PoojaMode mode;
  final SanctumBridge bridge;
  final String lang;

  /// Generated for the active family profile, city and day.
  final String sankalpamText;

  /// The active profile's name and gotram, for the Sankalpam pause and the
  /// 3D sanctum (optional, may be empty).
  final String devoteeName, gotra;

  /// How long the Sankalpam waits for the devotee before resuming.
  final double namePauseSeconds;

  /// Renderer hints added to loadSanctum (e.g. which sounds are recorded).
  final Map<String, Object?> sanctumExtra;
  final VoicePort voice;

  /// Watch Mode timing multiplier (tests use small values).
  final double timeScale;
  final WatchChoreography choreography;

  /// Daily Pooja: the gapless player of the morning ritual's engine, and
  /// the asset of each recording.
  final SequencePlayer Function()? sequencePlayer;
  final String? Function(MediaRef ref)? resolve;

  late final StreamSubscription<SanctumEvent> _sub;
  PoojaStatus status = PoojaStatus.notStarted;
  int stepIndex = 0;
  int actionsDone = 0;
  double stepProgress = 0;
  String? chosenOption;
  final List<Timer> _timers = [];
  Future<void>? _voiceDone;
  bool _pendingComplete = false;

  /// True while the step's recording plays; a finished step waits for it.
  bool get voicePlaying => _voiceDone != null;

  /// The devotee finished the step; Guruswamy is still speaking it.
  bool get waitingForVoice => _pendingComplete;

  /// Sankalpam pause: the devotee says their gotram and name now.
  bool namePause = false;
  Completer<void>? _resumeName;

  /// Guruswamy Nitya Pooja (founder's sequence contract, 29 Nov 2026): the
  /// 36 recorded steps play in order, each once, and the pooja runs to the
  /// end by itself. The icon bar stays live but never holds a step, every
  /// step keeps its voice, and nothing plays underneath the steps.
  ///
  /// Build-21 audit R3: that guided run is WATCH MODE. The mode decides the
  /// behaviour, never the pooja's id: in Hands-on the Nitya and Daily
  /// Poojas wait for the devotee at every action step exactly like every
  /// other pooja (action steps silent, advanced only by the glowing icon;
  /// recited steps play their recording and end on it).
  bool get guided => mode == PoojaMode.watch && hasGuidedQueue;

  /// True when this flow's mode can never change: a vratam runs in
  /// Darshan mode only (founder rule, 5 Dec 2026), so the screen shows
  /// no mode switch and [switchMode] refuses every change.
  bool get modeLocked => vidhanam.isVratam;

  /// The Nitya and Daily Poojas own a recorded queue (their Watch Mode).
  bool get hasGuidedQueue => vidhanam.id == guidedPoojaId || vidhanam.id == dailyPoojaId;
  static const guidedPoojaId = 'guruswamy_nitya';

  /// Daily Pooja (founder brief, 29 Nov 2026): the full vidhanam with
  /// step 24 replaced by the 16-name Archana, played as ONE gapless queue
  /// through the morning ritual's sequence engine (05a, prompt, the 5.0 s
  /// pause, 05b ...). The sanctum follows the queue step by step.
  static const dailyPoojaId = 'guruswamy_daily';
  ///
  /// The Guruswamy Nitya Pooja plays through the same queue (build 20
  /// defect: a stall or interruption restarted the whole step, so the
  /// founder heard steps repeat). In the queue a pause, a call or a stall
  /// resumes inside the step; nothing restarts a step from its beginning.
  bool get sequenced => guided && sequencePlayer != null && !_noQueue;

  /// No recording resolved (the manifest is missing): the pooja runs step
  /// by step instead of starting an empty queue.
  bool _noQueue = false;
  SequenceProgram? program;
  List<int> _segStep = const [];

  /// Timestamped playback log (`KALPAM_SEQ`): each step's start, the pause.
  final List<String> playLog = [];
  final _since = Stopwatch();

  /// Repetition guard (founder, 29 Nov 2026): each recording plays at
  /// most once in this pooja. A resumed or re-entered step may restart its
  /// own recording; any other second attempt is refused and logged.
  late final QueueGuard _guard = QueueGuard('pooja:${vidhanam.id}');

  /// The recordings step [st] would queue in this mode. Since the
  /// founder's 2 Dec 2026 rule, a Hands-on step with a recording speaks it
  /// too (the instruction first, then the step waits for the icon), so the
  /// queue log lists it in every mode.
  List<String> _filesOf(PoojaStep st) {
    if (st.upachara == 'sankalpam' && !st.voiceBeforeName.isPlaceholder) {
      return [
        if (!st.voiceOpening.isPlaceholder) st.voiceOpening.uri,
        st.voiceBeforeName.uri,
        if (!st.voiceNamePrompt.isPlaceholder) st.voiceNamePrompt.uri,
        if (!st.voiceAfterName.isPlaceholder) st.voiceAfterName.uri,
      ];
    }
    return st.voice.isPlaceholder ? const [] : [st.voice.uri];
  }

  Future<void>? _play(MediaRef ref) {
    if (!ref.isPlaceholder && !_guard.admit(ref.uri, slot: stepIndex)) {
      _logPlay('blocked repeat ${ref.uri}');
      return null;
    }
    return voice.play(ref);
  }

  void _logPlay(String line) {
    if (!_since.isRunning) _since.start();
    final s = 'KALPAM_SEQ pooja:${vidhanam.id} +${_since.elapsedMilliseconds}ms $line';
    playLog.add(s);
    debugPrint(s);
  }

  bool get hasNameAndGotra => devoteeName.trim().isNotEmpty && gotra.trim().isNotEmpty;

  /// The line shown in the pause: the saved gotram and name, or the prompt
  /// to say them.
  String get sankalpamNameLine =>
      hasNameAndGotra ? '${gotra.trim()} గోత్రోద్భవస్య ${devoteeName.trim()} నామధేయస్య' : 'మీ గోత్రం, మీ పేరు చెప్పండి';

  /// Its transliteration, shown under it. Names are shown as saved.
  String get sankalpamNameTranslit =>
      hasNameAndGotra ? '${gotra.trim()} gotrodbhavasya ${devoteeName.trim()} namadheyasya' : 'Mee gotram, mee peru cheppandi';

  /// Releases a running name pause (the step changed or the pooja ended).
  /// Founder decision (29 Nov 2026): no tap ends the pause; it always
  /// lasts [namePauseSeconds], then 05b plays by itself.
  void _releaseNamePause() {
    _namePauseTimer?.cancel();
    _namePauseTimer = null;
    final r = _resumeName;
    if (r != null && !r.isCompleted) r.complete();
  }

  Timer? _namePauseTimer;
  late UpacharaRecognizer recognizer = NoopRecognizer(GestureSink(onAction: () {}));

  PoojaStep get step => vidhanam.steps[stepIndex];
  int get stepCount => vidhanam.steps.length;
  bool get isLastStep => stepIndex == stepCount - 1;
  bool get isActive => status == PoojaStatus.running || status == PoojaStatus.closing;
  double get overallProgress => (stepIndex + (actionsDone / step.target).clamp(0, 1)) / stepCount;

  /// Archana: index of the name being offered now.
  int get nameIndex => step.names.isEmpty ? 0 : actionsDone.clamp(0, step.names.length - 1);

  Future<void> start() async {
    if (status != PoojaStatus.notStarted) return;
    status = PoojaStatus.running;
    NotificationGate.poojaActive.value = true;
    bridge.send(
      SanctumCommand.loadSanctum(
        deity.sceneId,
        alankaram: 'daily',
        extra: {
          ...sanctumStateFor(deity, vidhanam, devoteeName: devoteeName, gotram: gotra),
          ...sanctumExtra,
          if (hasGuidedQueue) 'guided': true,
        },
      ),
    );
    // The constructed queue, every pooja (repetition guard: any file listed
    // twice would show here before a build ships).
    if (sequenced && _segments().isEmpty) _noQueue = true;
    if (sequenced) {
      await _startSequence();
      notifyListeners();
      return;
    }
    final files = [
      for (final (i, st) in vidhanam.steps.indexed)
        for (final f in _filesOf(st)) '${i + 1}.${st.upachara}=${f.split('.').last}',
    ];
    final dupes = files.map((f) => f.split('=').last).toList();
    final repeated = {
      for (final f in dupes)
        if (dupes.where((x) => x == f).length > 1) f,
    };
    final q =
        'KALPAM_QUEUE pooja:${vidhanam.id} mode=${mode.name} repeat=off ${vidhanam.steps.length} steps, '
        '${files.length} recordings, repeated=${repeated.isEmpty ? 'none' : repeated.join(',')}: ${files.join(' ')}';
    playLog.add(q);
    debugPrint(q);
    _enterStep();
    notifyListeners();
  }

  /// The Daily Pooja's queue: every step's recording once, the Sankalpam
  /// split around the pause WAV.
  List<Segment> _segments() {
    final r = resolve;
    String? a(MediaRef m) => m.isPlaceholder || r == null ? null : r(m);
    final out = <Segment>[];
    final map = <int>[];
    void add(int i, String id, String title, String? asset) {
      if (asset == null) return;
      out.add(Segment(id: id, title: title, asset: asset));
      map.add(i);
    }

    for (final (i, st) in vidhanam.steps.indexed) {
      final t = st.title.of(lang);
      final a5 = a(st.voiceBeforeName), b5 = a(st.voiceAfterName);
      // 05b is the god's own half: until its render lands the queue goes
      // on from the pause (its text stays on screen).
      if (st.upachara == 'sankalpam' && a5 != null) {
        add(i, 'opening', t, a(st.voiceOpening));
        add(i, 'sankalpam-05a', t, a5);
        add(i, 'sankalpam-prompt', t, a(st.voiceNamePrompt));
        add(i, 'name-pause', t, pauseAsset);
        add(i, 'sankalpam-05b', t, b5);
      } else {
        add(i, '${i + 1}.${st.upachara}', t, a(st.voice));
      }
    }
    _segStep = map;
    return out;
  }

  Future<void> _startSequence({int from = 0}) async {
    var segs = _segments();
    var map = _segStep;
    if (from > 0) {
      final first = map.indexWhere((s) => s >= from);
      if (first > 0) {
        segs = segs.sublist(first);
        map = map.sublist(first);
        _segStep = map;
      }
    }
    _cancelTimers();
    _cancelRun();
    _pendingComplete = false;
    _voiceDone = null;
    voice.stop();
    final p = program = SequenceProgram(
      id: 'pooja:${vidhanam.id}',
      segments: segs,
      title: vidhanam.name.of(lang),
      artist: deity.name.of(lang),
      player: sequencePlayer!,
    );
    p.onSegment = (i) => _onSegment(p, i);
    p.onFinished = () {
      if (!identical(program, p) || status == PoojaStatus.completed) return;
      _logPlay('end of queue');
      stepIndex = stepCount - 1;
      _complete();
    };
    p.addListener(notifyListeners);
    _enterSequencedStep(map.isEmpty ? from : map.first);
    await KalpamAudio.instance.attach(p);
    await KalpamAudio.instance.play();
  }

  void _onSegment(SequenceProgram p, int i) {
    if (!identical(program, p) || i >= p.segments.length) return;
    final seg = p.segments[i];
    final wasPause = namePause;
    namePause = seg.isPause;
    if (namePause && !wasPause) {
      _logPlay('name pause start (5.0 s WAV)');
      if (hasNameAndGotra) unawaited(voice.sayName(sankalpamNameLine));
    } else if (wasPause && !namePause) {
      _logPlay('name pause end');
    }
    final st = i < _segStep.length ? _segStep[i] : stepIndex;
    if (st != stepIndex) _enterSequencedStep(st);
    notifyListeners();
  }

  /// The sanctum follows the queue: the step's Watch visual, its icon bar
  /// free; the recording itself is already playing in the queue.
  void _enterSequencedStep(int i) {
    _cancelTimers();
    _cancelRun();
    aartiArmed = false;
    _iconBusy = false;
    stepIndex = i;
    actionsDone = 0;
    stepProgress = 0;
    chosenOption = step.options.isNotEmpty ? step.options.first : null;
    if (step.upachara == 'closing') status = PoojaStatus.closing;
    recognizer = NoopRecognizer(GestureSink(onAction: () {}));
    _logPlay('start step ${stepIndex + 1}/$stepCount ${step.upachara} (queue)');
    bridge.send(SanctumCommand.autoPerform(step.upachara, option: chosenOption));
    final tl = choreography.forStep(step, closingType: deity.closingType, option: chosenOption);
    for (final c in tl.cues) {
      if (c.type == CueType.playClosingAudio || c.type == CueType.speak) continue;
      _after(c.at, () {
        bridge.send(SanctumCommand('cue', {'upachara': step.upachara, 'cue': c.type.name, 'arg': c.arg}));
        if (c.type == CueType.highlightName) {
          actionsDone = c.arg as int;
          notifyListeners();
        }
      });
    }
  }

  void _cancelTimers() {
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
  }

  void _after(double seconds, void Function() f) => _timers.add(Timer(Duration(milliseconds: (seconds * 1000 * timeScale).round()), f));

  String _spokenFor(PoojaStep s) {
    if (s.upachara == 'sankalpam' && sankalpamText.isNotEmpty) return sankalpamText;
    final m = s.mantra.of(lang);
    if (mode == PoojaMode.watch) return m.isNotEmpty ? m : s.title.of(lang);
    final i = s.instruction.of(lang);
    return m.isEmpty ? i : '$i $m';
  }

  void _enterStep() {
    _cancelTimers();
    // D14: nothing of the last step's action survives into this one.
    aartiArmed = false;
    _iconBusy = false;
    runningAction = null;
    actionsDone = 0;
    stepProgress = 0;
    chosenOption = step.options.isNotEmpty ? step.options.first : null;
    if (step.upachara == 'closing') status = PoojaStatus.closing;
    _startVoice();

    if (guided) {
      recognizer = NoopRecognizer(GestureSink(onAction: () {}));
      _playTimeline();
      return;
    }
    // A Hands-on action step with no icon (the abhishekam, Addendum 3:
    // no pour icon) performs itself, like Watch Mode. A recited step (no
    // action, or the Sankalpam with its recording) is heard, not performed.
    if (mode == PoojaMode.watch || step.action == PoojaAction.none || iconFor(step) == null || recitedNow) {
      recognizer = NoopRecognizer(GestureSink(onAction: () {}));
      _playTimeline();
    } else if (archanaHeard) {
      // Hands-on Archana: the recording is the archana; the step ends when
      // it ends. The Pushpam icon offers a flower with each name.
      recognizer = NoopRecognizer(GestureSink(onAction: () {}));
      bridge.send(SanctumCommand.beginStep(step.upachara, action: step.action, target: step.target, option: chosenOption));
      _pendingComplete = true;
    } else {
      recognizer = UpacharaRecognizer.forAction(
        step.action,
        GestureSink(
          onAction: _registerAction,
          onProgress: (v) {
            stepProgress = v;
            bridge.emit(SanctumEvent(SanctumEventType.progress, upachara: step.upachara, value: v));
            notifyListeners();
          },
          onEffect: (e) => bridge.send(SanctumCommand('effect', {'upachara': step.upachara, 'effect': e})),
        ),
      );
      bridge.send(SanctumCommand.beginStep(step.upachara, action: step.action, target: step.target, option: chosenOption));
    }
  }

  /// 05a, the gotram-and-name pause, then 05b. Null when 05a is not
  /// bundled (the whole-step recording plays instead). 05b is the god's own
  /// half; until its render lands the step ends after the pause.
  Future<void>? _splitSankalpam() {
    final s = step;
    if (s.voiceBeforeName.isPlaceholder) return null;
    // Ayyappa's saranam x3 opens his Sankalpam (founder, 29 Nov 2026).
    final open = s.voiceOpening.isPlaceholder ? null : _play(s.voiceOpening);
    final at = stepIndex;
    bool stale() => at != stepIndex || !isActive;
    if (open != null) {
      final pv0 = voice;
      if (pv0 is PreloadingVoice) (pv0 as PreloadingVoice).preload(s.voiceBeforeName);
      return () async {
        await open;
        if (stale()) return;
        // 05a not bundled: the whole-step recording, as without the opening.
        final rest = _splitAfterOpening(s, at) ?? (s.voice.isPlaceholder ? null : _play(s.voice));
        if (rest != null) await rest;
      }();
    }
    return _splitAfterOpening(s, at);
  }

  Future<void>? _splitAfterOpening(PoojaStep s, int at) {
    final a = _play(s.voiceBeforeName);
    if (a == null) return null;
    final pv = voice;
    if (pv is PreloadingVoice) (pv as PreloadingVoice).preload(s.voiceNamePrompt);
    bool stale() => at != stepIndex || !isActive;
    return () async {
      await a;
      if (stale()) return;
      // Guruswamy's own prompt ("say your gotram and name"), when bundled.
      final v = voice;
      if (v is PreloadingVoice) (v as PreloadingVoice).preload(s.voiceAfterName);
      final prompt = _play(s.voiceNamePrompt);
      if (prompt != null) await prompt;
      if (stale()) return;
      namePause = true;
      _logPlay('name pause start (${namePauseSeconds.toStringAsFixed(1)} s)');
      final r = _resumeName = Completer<void>();
      notifyListeners();
      // Exactly [namePauseSeconds] from the moment the line appears; the
      // Android male voice says it during the pause, not before it.
      _namePauseTimer = Timer(Duration(milliseconds: (namePauseSeconds * 1000 * timeScale).round()), () {
        if (!r.isCompleted) r.complete();
      });
      if (hasNameAndGotra) unawaited(voice.sayName(sankalpamNameLine));
      await r.future;
      _namePauseTimer?.cancel();
      _namePauseTimer = null;
      _logPlay('name pause end');
      namePause = false;
      _resumeName = null;
      if (stale()) return;
      notifyListeners();
      final b = s.voiceAfterName.isPlaceholder ? null : _play(s.voiceAfterName);
      if (b != null) await b;
    }();
  }

  /// True when nothing of Guruswamy sounds at this step in either mode:
  /// the step has no recording (and no Sankalpam split). Founder rule,
  /// 2 Dec 2026 (superseding the silent Hands-on actions of 29 Nov 2026):
  /// every step that HAS a recording speaks it in Hands-on and Watch
  /// alike — the instruction first, then Hands-on waits for the icon.
  /// A step without a recording shows its text and the "voice coming"
  /// chip instead; there is no silent pointing at a step that can speak.
  bool get silentStep => step.voice.isPlaceholder && step.voiceBeforeName.isPlaceholder;

  /// A recitation step: nothing to perform, the recording is the step.
  /// The Sankalpam is recited too (founder, 29 Nov 2026: no tap anywhere in
  /// it), the Archana/Pushpam keep their own rule below.
  static bool _recited(PoojaStep st) => st.action == PoojaAction.none || st.upachara == 'sankalpam';

  /// Hands-on: this recited step's recording is playing, so the step ends
  /// on the recording's end (build-21 R3: recited steps complete on their
  /// recording; action steps wait for the devotee).
  bool get recitedNow => mode == PoojaMode.handsOn && _recited(step) && voicePlaying;
  bool _endsOnVoice = false;

  /// The Archana and the Pushpam (step 31, Mantrapushpam, founder 29 Nov
  /// 2026) keep their recordings in Hands-on: the recording is the step.
  bool _archanaVoiced(PoojaStep st) => (st.upachara == 'archana' || st.upachara == 'pushpam') && !st.voice.isPlaceholder;

  /// Hands-on Archana with a recording: it completes on the recording's end.
  bool get archanaHeard => mode == PoojaMode.handsOn && !guided && _archanaVoiced(step) && voicePlaying;

  void _startVoice() {
    _pendingComplete = false;
    _endsOnVoice = false;
    _voiceDone = null;
    namePause = false;
    _releaseNamePause();
    voice.stop();
    _logPlay('start step ${stepIndex + 1}/$stepCount ${step.upachara} ${step.voice.uri}');
    final f = (step.upachara == 'sankalpam' ? _splitSankalpam() : null) ?? _play(step.voice);
    final v = voice;
    if (v is PreloadingVoice && !isLastStep) (v as PreloadingVoice).preload(vidhanam.steps[stepIndex + 1].voice);
    if (f == null) {
      voice.speak(_spokenFor(step));
      return;
    }
    _voiceDone = f;
    _endsOnVoice = guided || (mode == PoojaMode.handsOn && _recited(step));
    final at = stepIndex;
    f.whenComplete(() {
      if (!identical(_voiceDone, f)) return;
      _voiceDone = null;
      if (_endsOnVoice && at == stepIndex && isActive) {
        // The next step starts the moment this one's recording ends.
        _logPlay('end step ${at + 1} ${vidhanam.steps[at].upachara}');
        _complete();
        return;
      }
      if (_pendingComplete && at == stepIndex && isActive) {
        _pendingComplete = false;
        _complete();
      } else {
        notifyListeners();
      }
    });
  }

  /// Completes the step, after the step's recording when it is still playing.
  void _completeWhenHeard() {
    if (_voiceDone != null) {
      _pendingComplete = true;
      notifyListeners();
      return;
    }
    _complete();
  }

  void _playTimeline() {
    bridge.send(SanctumCommand.autoPerform(step.upachara, option: chosenOption));
    final tl = choreography.forStep(step, closingType: deity.closingType, option: chosenOption);
    for (final c in tl.cues) {
      // Guided: nothing plays underneath the steps (no closing chant layer).
      if (hasGuidedQueue && c.type == CueType.playClosingAudio) continue;
      _after(c.at, () {
        bridge.send(SanctumCommand('cue', {'upachara': step.upachara, 'cue': c.type.name, 'arg': c.arg}));
        if (c.type == CueType.highlightName) {
          actionsDone = c.arg as int;
          notifyListeners();
        }
      });
    }
    // Guided (and a Hands-on recited step): the step ends when its
    // recording ends; a step with no recording shows its instruction and
    // moves on by itself.
    if (_endsOnVoice && _voiceDone != null) return;
    _after(tl.duration, () {
      _iconBusy = false;
      _completeWhenHeard();
    });
  }

  void chooseOption(String option) {
    chosenOption = option;
    bridge.send(SanctumCommand.beginStep(step.upachara, action: step.action, target: step.target, option: option));
    notifyListeners();
  }

  void _registerAction() {
    if (!isActive || mode == PoojaMode.watch) return;
    if (namePause) return; // the pause runs its 5 seconds; taps do nothing
    actionsDone++;
    stepProgress = 0;
    final effect = WatchChoreography.effectOfAction(step.upachara);
    if (effect != null) {
      bridge.send(SanctumCommand('cue', {'upachara': step.upachara, 'cue': effect.name, 'arg': null}));
    }
    if (actionsDone >= step.target) {
      _completeWhenHeard();
    } else {
      notifyListeners();
    }
  }

  // ------------------------------------------------ upachara icon bar

  /// The icon bar (founder decisions of 29 Nov 2026): actions fire only
  /// from these icons; touching the scene does nothing (a drag moves the
  /// view). It shows in Hands-on, in Watch Mode and throughout the
  /// Guruswamy Nitya Pooja. No Abhishekam icon (Addendum 3): the guided
  /// abhishekam step keeps its timed visual and no tap ever pours.
  /// [offerIcon] is the "offer" button for steps with no icon of their own
  /// (dhyanam, avahanam, vastram ...).
  static const icons = ['deepam', 'pushpam', 'dhoopam', 'aarti', 'bell', 'shankh', 'coconut', 'naivedyam'];
  static const offerIcon = 'offer';

  /// The icon that performs [s], or null when the step runs by itself.
  static String? iconFor(PoojaStep s) {
    if (s.action == PoojaAction.none) return null;
    return switch (s.upachara) {
      'deepam' => 'deepam',
      'pushpam' || 'mantrapushpam' || 'archana' => 'pushpam',
      'abhishekam' => null,
      'dhoopam' => 'dhoopam',
      'aarti' => 'aarti',
      'bell' => 'bell',
      'shankh' => 'shankh',
      'coconut' => 'coconut',
      'naivedyam' || 'tambulam' => 'naivedyam',
      _ => offerIcon,
    };
  }

  /// The icon the current step waits for (Hands-on only).
  String? get expectedIcon =>
      mode == PoojaMode.handsOn && !guided && !_endsOnVoice && isActive && !_iconBusy && runningAction == null && !namePause ? iconFor(step) : null;

  /// The icon bar shows in both modes (founder, 29 Nov 2026); what differs
  /// is what it does: in Hands-on the step's icon glows and the step waits
  /// for it, in Watch Mode nothing glows and icons only add effects.
  bool get showsIconBar => true;

  /// Hands-on: how many of the step's actions are done (k / N on screen).
  bool get showsCount => mode == PoojaMode.handsOn && !guided && expectedIcon != null && step.target > 1;

  /// Kept for the scene's touch routing; the aarti now circles by itself.
  bool aartiArmed = false;
  bool _iconBusy = false;

  /// The recognizer the scene's touches go to: none (icons only).
  UpacharaRecognizer? get sceneRecognizer => mode == PoojaMode.handsOn && isActive && aartiArmed ? recognizer : null;

  void _cue(String cue, [Object? arg]) => bridge.send(SanctumCommand('cue', {'upachara': step.upachara, 'cue': cue, 'arg': arg}));

  // ------------------------------------------------ action runner

  /// The icon whose action is running now (its Stop button shows), or null.
  String? runningAction;

  /// Its length in seconds, for the progress ring.
  double runningSeconds = 0;
  final Stopwatch _runClock = Stopwatch();
  double get runningElapsed => _runClock.elapsedMilliseconds / 1000 / (timeScale == 0 ? 1 : timeScale);
  final List<Timer> _runTimers = [];

  /// Every tap answers (a dead tap is a defect): the last tap's outcome,
  /// one of performed, effect, busy, pause, sound. [tapSerial] changes on
  /// every tap so the screen can flash it.
  String? lastTap;
  int tapSerial = 0;

  /// Fixed action lengths (seconds), the same in every pooja.
  static double actionLength(String icon, {bool archana = false}) => switch (icon) {
    'deepam' => 2,
    'pushpam' => archana ? 0.8 : 3,
    'dhoopam' => 10,
    'aarti' => 10,
    'bell' => 1.5,
    'shankh' => 3,
    'coconut' => 2.5,
    'naivedyam' => 3,
    _ => 2,
  };

  void _runAt(double seconds, void Function() f) => _runTimers.add(Timer(Duration(milliseconds: (seconds * 1000 * timeScale).round()), f));

  void _cancelRun() {
    for (final t in _runTimers) {
      t.cancel();
    }
    _runTimers.clear();
    _runClock
      ..stop()
      ..reset();
    runningAction = null;
  }

  /// Sends the action's cues: one timeline per icon, the same whether it
  /// performs the step or is offered freely.
  void _actionCues(String icon) {
    final archana = step.upachara == 'archana';
    switch (icon) {
      case 'deepam':
        _cue(CueType.lightLamp.name);
      case 'pushpam':
        if (archana) {
          _cue(CueType.flowers.name, 1);
        } else {
          for (var i = 0; i < 3; i++) {
            _runAt(i * 0.6, () => _cue(CueType.flowers.name, 20));
          }
        }
      case 'dhoopam':
        // Three turns, the ganta ringing with each (3.2 s per turn).
        for (var i = 0; i < 3; i++) {
          _runAt(i * 3.3, () {
            _cue(CueType.dhoopCircle.name);
            _cue(CueType.bell.name);
          });
        }
      case 'aarti':
        // Three rounds, the ganta ringing once with EACH round (founder,
        // 5 Dec 2026: one aarathi task = 3 rounds = 3 bell sounds, timed
        // to the rounds — the same pattern as dhoopam above).
        for (var i = 0; i < 3; i++) {
          _runAt(0.1 + i * 3.3, () {
            _cue(CueType.aartiCircle.name);
            _cue(CueType.bell.name);
          });
        }
      case 'bell':
        _cue(CueType.bell.name);
      case 'shankh':
        _cue(CueType.shankh.name);
      case 'coconut':
        _cue(CueType.coconut.name);
      case 'naivedyam':
        _cue(CueType.offerTray.name, step.upachara == 'tambulam' ? 'tambulam' : 'naivedyam');
      default:
        final e = WatchChoreography.effectOfAction(step.upachara);
        if (e == CueType.drape) {
          _cue(e!.name, step.upachara);
        } else {
          _cue((e ?? CueType.flowers).name, e == null ? 6 : null);
        }
    }
  }

  /// Runs [icon]'s action for its fixed length; [then] runs at its end.
  void _runAction(String icon, {void Function()? then}) {
    _cancelRun();
    runningAction = icon;
    runningSeconds = actionLength(icon, archana: step.upachara == 'archana');
    _runClock.start();
    _logPlay('action start $icon ${runningSeconds.toStringAsFixed(1)} s');
    _actionCues(icon);
    final at = stepIndex;
    _runAt(runningSeconds, () {
      _logPlay('action end $icon');
      _runClock
        ..stop()
        ..reset();
      runningAction = null;
      if (at == stepIndex && isActive) then?.call();
      notifyListeners();
    });
    notifyListeners();
  }

  /// Stop on a running action: the sound and the Unity effect end within a
  /// second, the screen returns to idle, nothing is marked done.
  void stopAction() {
    final a = runningAction;
    if (a == null) return;
    _cancelRun();
    _iconBusy = false;
    bridge.send(SanctumCommand.stopAll());
    _logPlay('stop action $a');
    debugPrint('KALPAM_STOP action $a step ${stepIndex + 1} ${step.upachara} stopped, not done');
    notifyListeners();
  }

  void _tap(String icon, String result) {
    lastTap = result;
    tapSerial++;
    final s = 'KALPAM_INPUT icon $icon step ${stepIndex + 1} ${step.upachara} -> $result';
    playLog.add(s);
    debugPrint(s);
  }

  /// A tap on an icon. Returns true when it performed the current step.
  /// While an action runs the other icons are inert (the bell and shankham
  /// still sound); during the name pause only the bell and shankham sound.
  bool offer(String icon) {
    if (!isActive) {
      _tap(icon, 'idle');
      notifyListeners();
      return false;
    }
    final sound = icon == 'bell' || icon == 'shankh';
    if (runningAction != null || namePause) {
      if (sound) {
        _cue(icon == 'bell' ? CueType.bell.name : CueType.shankh.name);
        lastFreeEffect = icon;
        _tap(icon, 'sound');
      } else {
        _tap(icon, namePause ? 'pause' : 'busy');
      }
      notifyListeners();
      return false;
    }
    if (icon != expectedIcon) {
      // Off its step, in Watch Mode or in the guided Nitya Pooja: the icon
      // performs its effect without moving the pooja on.
      lastFreeEffect = icon;
      _tap(icon, 'effect');
      _runAction(icon);
      return false;
    }
    _tap(icon, 'performed');
    if (step.upachara == 'pushpam' && archanaHeard) {
      // The recording ends the step; the icon showers flowers meanwhile.
      _runAction(icon);
      return true;
    }
    if (step.upachara == 'archana') {
      if (archanaHeard) {
        _runAction(icon);
        actionsDone = (actionsDone + 1).clamp(0, step.target);
        return true;
      }
      _cue(CueType.flowers.name, 1);
      _registerAction();
      return true;
    }
    _iconBusy = true;
    _runAction(
      icon,
      then: () {
        _iconBusy = false;
        if (step.action == PoojaAction.tap && icon == offerIcon) {
          final at = stepIndex;
          while (isActive && stepIndex == at && !_pendingComplete && actionsDone < step.target) {
            actionsDone++;
          }
        }
        _completeWhenHeard();
      },
    );
    return true;
  }

  /// Last icon effect fired outside its step (tests, captures log).
  String? lastFreeEffect;

  void _onEvent(SanctumEvent e) {
    if (e.type == SanctumEventType.error) {
      // D15: a Unity error is logged, never swallowed.
      _logPlay('unity-error ${e.message ?? ''}');
      return;
    }
    if (!isActive) return;
    if (e.upachara != null && e.upachara != step.upachara) return;
    if (e.type == SanctumEventType.actionDone) _registerAction();
  }

  /// ±10 s beside Play/Pause while a Guruswamy step recording plays (not
  /// in Watch Mode, not during the name pause). Seeks inside the current
  /// recording only; the step still ends at the recording's real end.
  bool get canSeek =>
      mode != PoojaMode.watch && isActive && !namePause && (program != null ? program!.canSeek : voicePlaying && voice is SeekableVoice);

  Future<void> seekVoice(int seconds) async {
    if (!canSeek) return;
    if (program != null) {
      _logPlay('seek ${seconds > 0 ? '+' : ''}$seconds s in step ${stepIndex + 1}');
      await program!.seekBy(Duration(seconds: seconds));
      return;
    }
    _logPlay('seek ${seconds > 0 ? '+' : ''}$seconds s in step ${stepIndex + 1}');
    await (voice as SeekableVoice).seekBy(Duration(seconds: seconds));
  }

  /// A song step can be ended by the devotee at any time (build 27): the
  /// after-Archana song runs to its recording's end — Vishnu Sahasranamam
  /// is 56 minutes — so it must never trap the pooja. Skipping stops the
  /// recording and moves on; on the last step the pooja completes.
  bool get canSkipStep => isActive && program == null && step.upachara == 'song';

  void skipStep() {
    if (!canSkipStep) return;
    _logPlay('skip step ${stepIndex + 1} ${step.upachara}');
    // Detach the recording's completion first, so its late end cannot
    // complete the step that follows.
    _voiceDone = null;
    voice.stop();
    _complete();
  }

  /// Elder-friendly escape hatch: perform just this step for me.
  void performForMe() {
    if (!isActive) return;
    _cancelTimers();
    _cancelRun();
    _iconBusy = true;
    _playTimeline();
    notifyListeners();
  }

  /// The mode changes the rules at once: the current step is re-entered
  /// under the new mode (build-21 R3). Leaving Watch Mode on the Nitya or
  /// Daily Pooja ends its queue and Hands-on picks up at the same step;
  /// entering Watch Mode starts the queue from the current step.
  void switchMode(PoojaMode m) {
    if (modeLocked) return; // vratams are Darshan-only; the mode never changes
    if (m == mode) return;
    final wasActive = isActive;
    _teardownProgram();
    mode = m;
    _logPlay('mode ${m.name} at step ${stepIndex + 1}');
    if (wasActive) {
      if (sequenced && _segments().isNotEmpty) {
        unawaited(_startSequence(from: stepIndex));
      } else {
        _enterStep();
      }
    }
    notifyListeners();
  }

  void _teardownProgram() {
    final p = program;
    if (p == null) return;
    program = null;
    p.onSegment = null;
    p.onFinished = null;
    p.removeListener(notifyListeners);
    unawaited(KalpamAudio.instance.detach(p).whenComplete(p.dispose));
  }

  void pause() {
    if (!isActive) return;
    if (program != null) {
      // Audio programs resume mid-segment.
      _cancelRun();
      bridge.send(SanctumCommand.stopAll());
      unawaited(program!.pause());
      status = PoojaStatus.paused;
      notifyListeners();
      return;
    }
    _cancelTimers();
    _cancelRun();
    _releaseNamePause();
    bridge.send(SanctumCommand.stopAll());
    _pendingComplete = false;
    _voiceDone = null;
    voice.stop();
    status = PoojaStatus.paused;
    notifyListeners();
  }

  /// Stop on the whole pooja: the voice and every effect end, the screen
  /// returns to idle, the step is not marked done. Resume re-enters it.
  void stop() {
    if (!isActive && status != PoojaStatus.paused) return;
    if (program != null) {
      _cancelTimers();
      _cancelRun();
      bridge.send(SanctumCommand.stopAll());
      unawaited(program!.pause());
      status = PoojaStatus.stopped;
      debugPrint('KALPAM_STOP pooja:${vidhanam.id} step ${stepIndex + 1} ${step.upachara} stopped, not done');
      _logPlay('stop pooja at step ${stepIndex + 1}');
      notifyListeners();
      return;
    }
    _releaseNamePause();
    _cancelTimers();
    _cancelRun();
    _pendingComplete = false;
    _voiceDone = null;
    voice.stop();
    bridge.send(SanctumCommand.stopAll());
    status = PoojaStatus.stopped;
    debugPrint('KALPAM_STOP pooja:${vidhanam.id} step ${stepIndex + 1} ${step.upachara} stopped, not done');
    _logPlay('stop pooja at step ${stepIndex + 1}');
    notifyListeners();
  }

  /// Resume re-enters only the current step.
  void resume() {
    if (status != PoojaStatus.paused && status != PoojaStatus.stopped) return;
    aartiArmed = false;
    _iconBusy = false;
    if (program != null) {
      status = step.upachara == 'closing' ? PoojaStatus.closing : PoojaStatus.running;
      unawaited(KalpamAudio.instance.play());
      notifyListeners();
      return;
    }
    status = step.upachara == 'closing' ? PoojaStatus.closing : PoojaStatus.running;
    _enterStep();
    notifyListeners();
  }

  void _complete() {
    _cancelTimers();
    _cancelRun();
    _iconBusy = false;
    _pendingComplete = false;
    actionsDone = step.target;
    if (isLastStep) {
      status = PoojaStatus.completed;
      NotificationGate.poojaActive.value = false;
      bridge.send(const SanctumCommand('closeSanctum', {}));
    } else {
      stepIndex++;
      _enterStep();
    }
    notifyListeners();
  }

  /// Leaving the sanctum: everything stops. Leaving early is a stop, not
  /// a completion.
  void end() {
    _teardownProgram();
    _releaseNamePause();
    _cancelTimers();
    _cancelRun();
    _pendingComplete = false;
    _voiceDone = null;
    voice.stop();
    if (status != PoojaStatus.completed && status != PoojaStatus.notStarted) {
      bridge.send(SanctumCommand.stopAll());
      status = PoojaStatus.stopped;
      bridge.send(const SanctumCommand('closeSanctum', {}));
    }
    NotificationGate.poojaActive.value = false;
    notifyListeners();
  }

  @override
  void dispose() {
    if (program != null) end();
    _releaseNamePause();
    _cancelTimers();
    _cancelRun();
    _sub.cancel();
    NotificationGate.poojaActive.value = false;
    super.dispose();
  }
}
