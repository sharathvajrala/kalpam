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
import '../core/content/models.dart';
import 'choreography.dart';
import 'gestures.dart';
import 'sanctum_bridge.dart';

enum PoojaMode { handsOn, watch }

enum PoojaStatus { notStarted, running, paused, closing, completed }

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
  PoojaSession({
    required this.deity,
    required this.vidhanam,
    required this.mode,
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
  }) : voice = voice ?? SilentVoice() {
    _sub = bridge.events.listen(_onEvent);
  }

  final DeityPack deity;
  final PoojaVidhanam vidhanam;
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
  bool get guided => vidhanam.id == guidedPoojaId;
  static const guidedPoojaId = 'guruswamy_nitya';

  /// Timestamped playback log (`KALPAM_SEQ`): each step's start, the pause.
  final List<String> playLog = [];
  final _since = Stopwatch();
  /// Repetition guard (founder, 29 Nov 2026): each recording plays at
  /// most once in this pooja. A resumed or re-entered step may restart its
  /// own recording; any other second attempt is refused and logged.
  late final QueueGuard _guard = QueueGuard('pooja:${vidhanam.id}');

  /// The recordings step [st] would queue in this mode.
  List<String> _filesOf(PoojaStep st) {
    if (!guided && mode == PoojaMode.handsOn && st.action != PoojaAction.none && st.upachara != 'sankalpam') return const [];
    if (st.upachara == 'sankalpam' && !st.voiceBeforeName.isPlaceholder && !st.voiceAfterName.isPlaceholder) {
      return [st.voiceBeforeName.uri, if (!st.voiceNamePrompt.isPlaceholder) st.voiceNamePrompt.uri, st.voiceAfterName.uri];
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
  String get sankalpamNameLine => hasNameAndGotra
      ? '${gotra.trim()} గోత్రోద్భవస్య ${devoteeName.trim()} నామధేయస్య'
      : 'మీ గోత్రం, మీ పేరు చెప్పండి';

  /// Its transliteration, shown under it. Names are shown as saved.
  String get sankalpamNameTranslit => hasNameAndGotra
      ? '${gotra.trim()} gotrodbhavasya ${devoteeName.trim()} namadheyasya'
      : 'Mee gotram, mee peru cheppandi';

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
    bridge.send(SanctumCommand.loadSanctum(deity.sceneId,
        alankaram: 'daily',
        extra: {...sanctumStateFor(deity, vidhanam, devoteeName: devoteeName, gotram: gotra), ...sanctumExtra, if (guided) 'guided': true}));
    // The constructed queue, every pooja (repetition guard: any file listed
    // twice would show here before a build ships).
    final files = [
      for (final (i, st) in vidhanam.steps.indexed)
        for (final f in _filesOf(st)) '${i + 1}.${st.upachara}=${f.split('.').last}',
    ];
    final dupes = files.map((f) => f.split('=').last).toList();
    final repeated = {for (final f in dupes) if (dupes.where((x) => x == f).length > 1) f};
    final q = 'KALPAM_QUEUE pooja:${vidhanam.id} mode=${mode.name} repeat=off ${vidhanam.steps.length} steps, '
        '${files.length} recordings, repeated=${repeated.isEmpty ? 'none' : repeated.join(',')}: ${files.join(' ')}';
    playLog.add(q);
    debugPrint(q);
    _enterStep();
    notifyListeners();
  }

  void _cancelTimers() {
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
  }

  void _after(double seconds, void Function() f) =>
      _timers.add(Timer(Duration(milliseconds: (seconds * 1000 * timeScale).round()), f));

  String _spokenFor(PoojaStep s) {
    if (s.upachara == 'sankalpam' && sankalpamText.isNotEmpty) return sankalpamText;
    final m = s.mantra.of(lang);
    if (mode == PoojaMode.watch) return m.isNotEmpty ? m : s.title.of(lang);
    final i = s.instruction.of(lang);
    return m.isEmpty ? i : '$i $m';
  }

  void _enterStep() {
    _cancelTimers();
    aartiArmed = false;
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
    if (mode == PoojaMode.watch || step.action == PoojaAction.none) {
      recognizer = NoopRecognizer(GestureSink(onAction: () {}));
      _playTimeline();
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

  /// 05a, the gotram-and-name pause, then 05b. Null when either half is
  /// not bundled (the whole-step recording plays instead).
  Future<void>? _splitSankalpam() {
    final s = step;
    if (s.voiceBeforeName.isPlaceholder || s.voiceAfterName.isPlaceholder) return null;
    final a = _play(s.voiceBeforeName);
    if (a == null) return null;
    final pv = voice;
    if (pv is PreloadingVoice) (pv as PreloadingVoice).preload(s.voiceNamePrompt);
    final at = stepIndex;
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
      final b = _play(s.voiceAfterName);
      if (b != null) await b;
    }();
  }

  /// Hands-on: an action step is silent (founder decision, 29 Nov 2026):
  /// only the action's own sound, the step text stays on screen. The
  /// Sankalpam and the recited steps (no action) keep Guruswamy's voice;
  /// Watch Mode keeps its guided voice throughout.
  bool get silentStep => !guided && mode == PoojaMode.handsOn && step.action != PoojaAction.none && step.upachara != 'sankalpam';

  void _startVoice() {
    _pendingComplete = false;
    _voiceDone = null;
    namePause = false;
    _releaseNamePause();
    voice.stop();
    if (silentStep) return;
    _logPlay('start step ${stepIndex + 1}/$stepCount ${step.upachara} ${step.voice.uri}');
    final f = (step.upachara == 'sankalpam' ? _splitSankalpam() : null) ?? _play(step.voice);
    final v = voice;
    if (v is PreloadingVoice && !isLastStep) (v as PreloadingVoice).preload(vidhanam.steps[stepIndex + 1].voice);
    if (f == null) {
      voice.speak(_spokenFor(step));
      return;
    }
    _voiceDone = f;
    final at = stepIndex;
    f.whenComplete(() {
      if (!identical(_voiceDone, f)) return;
      _voiceDone = null;
      if (guided && at == stepIndex && isActive) {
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
      if (guided && c.type == CueType.playClosingAudio) continue;
      _after(c.at, () {
        bridge.send(SanctumCommand('cue', {'upachara': step.upachara, 'cue': c.type.name, 'arg': c.arg}));
        if (c.type == CueType.highlightName) {
          actionsDone = c.arg as int;
          notifyListeners();
        }
      });
    }
    // Guided: the step ends when its recording ends; a step with no
    // recording shows its instruction and moves on by itself.
    if (guided && _voiceDone != null) return;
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

  /// The icon bar of Hands-on (founder decision, 29 Nov 2026): actions fire
  /// only from these icons; touching the scene does nothing (a drag moves
  /// the view). [offerIcon] is the "offer" button for steps with no icon
  /// of their own (dhyanam, avahanam, vastram ...).
  static const icons = ['deepam', 'pushpam', 'abhishekam', 'dhoopam', 'aarti', 'bell', 'shankh', 'coconut', 'naivedyam'];
  static const offerIcon = 'offer';

  /// The icon that performs [s], or null when the step runs by itself.
  static String? iconFor(PoojaStep s) {
    if (s.action == PoojaAction.none) return null;
    return switch (s.upachara) {
      'deepam' => 'deepam',
      'pushpam' || 'mantrapushpam' || 'archana' => 'pushpam',
      'abhishekam' => 'abhishekam',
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
  String? get expectedIcon => (mode == PoojaMode.handsOn || guided) && isActive && !_iconBusy ? iconFor(step) : null;

  /// The icon bar shows in Hands-on and throughout the Guruswamy Nitya Pooja.
  bool get showsIconBar => mode == PoojaMode.handsOn || guided;

  /// Aarathi: the icon arms the plate; the devotee then circles it by
  /// dragging. The only time a touch on the scene does anything.
  bool aartiArmed = false;
  bool _iconBusy = false;

  /// The recognizer the scene's touches go to: none, except the armed aarti.
  UpacharaRecognizer? get sceneRecognizer => mode == PoojaMode.handsOn && isActive && aartiArmed ? recognizer : null;

  void _cue(String cue, [Object? arg]) =>
      bridge.send(SanctumCommand('cue', {'upachara': step.upachara, 'cue': cue, 'arg': arg}));

  /// Performs the step, then completes it after [seconds] (its sound and
  /// animation play out).
  void _iconDone(double seconds) {
    _iconBusy = true;
    _after(seconds, () {
      _iconBusy = false;
      _completeWhenHeard();
    });
    notifyListeners();
  }

  /// A tap on an icon. Returns true when it performed the current step.
  /// The bell and shankham sound whenever tapped.
  bool offer(String icon) {
    if (!isActive || !showsIconBar) return false;
    // Every icon answers every time (founder contract, 29 Nov 2026): off
    // its step, during the name pause or in the guided Nitya Pooja it
    // performs its effect without moving the pooja on.
    if (guided || namePause || icon != expectedIcon) {
      _freeEffect(icon);
      return false;
    }
    switch (step.upachara) {
      case 'aarti':
        aartiArmed = true;
        bridge.send(SanctumCommand('effect', {'upachara': step.upachara, 'effect': 'arm:aarti'}));
        notifyListeners();
      case 'archana':
        _cue(CueType.flowers.name, 1);
        _registerAction();
      case 'pushpam' || 'mantrapushpam':
        for (var i = 0; i < 3; i++) {
          _after(i * 0.6, () => _cue(CueType.flowers.name, 20));
        }
        _iconDone(2.6);
      case 'deepam':
        _cue(CueType.lightLamp.name);
        _iconDone(1.6);
      case 'bell':
        _cue(CueType.bell.name);
        _iconDone(1.4);
      case 'shankh':
        _cue(CueType.shankh.name);
        _iconDone(2.6);
      case 'coconut':
        _cue(CueType.coconut.name);
        _iconDone(2.2);
      case 'naivedyam' || 'tambulam':
        _cue(CueType.offerTray.name, step.upachara);
        _iconDone(2.6);
      case 'vastram' || 'yagnopavitam':
        _cue(CueType.drape.name, step.upachara);
        _iconDone(2.2);
      default:
        if (step.action == PoojaAction.tap) {
          final at = stepIndex;
          while (isActive && stepIndex == at && !_pendingComplete && actionsDone < step.target) {
            _registerAction();
          }
        } else {
          // Dhoopam (three turns with the ganta), abhishekam (each liquid),
          // pradakshina: the sanctum performs it.
          _iconBusy = true;
          _playTimeline();
          notifyListeners();
        }
    }
    return true;
  }

  /// An icon's own effect, outside its step (never changes the step).
  void _freeEffect(String icon) {
    lastFreeEffect = icon;
    switch (icon) {
      case 'deepam':
        _cue(CueType.lightLamp.name);
      case 'pushpam':
        _cue(CueType.flowers.name, step.upachara == 'archana' ? 1 : 12);
      case 'abhishekam':
        _cue(CueType.pour.name, 'milk');
      case 'dhoopam':
        _cue(CueType.dhoopCircle.name);
        _cue(CueType.bell.name);
      case 'aarti':
        _cue(CueType.aartiCircle.name);
      case 'bell':
        _cue(CueType.bell.name);
      case 'shankh':
        _cue(CueType.shankh.name);
      case 'coconut':
        _cue(CueType.coconut.name);
      case 'naivedyam':
        _cue(CueType.offerTray.name, 'naivedyam');
      default:
        _cue(CueType.flowers.name, 6);
    }
    notifyListeners();
  }

  /// Last icon effect fired outside its step (tests, captures log).
  String? lastFreeEffect;

  void _onEvent(SanctumEvent e) {
    if (!isActive) return;
    if (e.upachara != null && e.upachara != step.upachara) return;
    if (e.type == SanctumEventType.actionDone) _registerAction();
  }

  /// Elder-friendly escape hatch: perform just this step for me.
  void performForMe() {
    if (!isActive) return;
    _cancelTimers();
    _playTimeline();
    notifyListeners();
  }

  void switchMode(PoojaMode m) {
    if (m == mode) return;
    mode = m;
    if (isActive) _enterStep();
    notifyListeners();
  }

  void pause() {
    if (!isActive) return;
    _cancelTimers();
    _pendingComplete = false;
    _voiceDone = null;
    voice.stop();
    status = PoojaStatus.paused;
    notifyListeners();
  }

  void resume() {
    if (status != PoojaStatus.paused) return;
    status = step.upachara == 'closing' ? PoojaStatus.closing : PoojaStatus.running;
    _enterStep();
    notifyListeners();
  }

  void _complete() {
    _cancelTimers();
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

  void end() {
    _releaseNamePause();
    _cancelTimers();
    _pendingComplete = false;
    _voiceDone = null;
    voice.stop();
    if (status != PoojaStatus.completed) {
      status = PoojaStatus.completed;
      bridge.send(const SanctumCommand('closeSanctum', {}));
    }
    NotificationGate.poojaActive.value = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _releaseNamePause();
    _cancelTimers();
    _sub.cancel();
    NotificationGate.poojaActive.value = false;
    super.dispose();
  }
}
