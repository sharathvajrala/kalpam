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
    this.namePauseSeconds = 6,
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

  /// Ends the Sankalpam pause early (tap).
  void resumeSankalpam() {
    final r = _resumeName;
    if (r != null && !r.isCompleted) r.complete();
  }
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
        alankaram: 'daily', extra: {...sanctumStateFor(deity, vidhanam, devoteeName: devoteeName, gotram: gotra), ...sanctumExtra}));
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
    actionsDone = 0;
    stepProgress = 0;
    chosenOption = step.options.isNotEmpty ? step.options.first : null;
    if (step.upachara == 'closing') status = PoojaStatus.closing;
    _startVoice();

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
    final a = voice.play(s.voiceBeforeName);
    if (a == null) return null;
    final at = stepIndex;
    bool stale() => at != stepIndex || !isActive;
    return () async {
      await a;
      if (stale()) return;
      // Guruswamy's own prompt ("say your gotram and name"), when bundled.
      final prompt = voice.play(s.voiceNamePrompt);
      if (prompt != null) await prompt;
      if (stale()) return;
      namePause = true;
      final r = _resumeName = Completer<void>();
      notifyListeners();
      if (hasNameAndGotra) await voice.sayName(sankalpamNameLine);
      await Future.any([r.future, Future<void>.delayed(Duration(milliseconds: (namePauseSeconds * 1000 * timeScale).round()))]);
      namePause = false;
      _resumeName = null;
      if (stale()) return;
      notifyListeners();
      final b = voice.play(s.voiceAfterName);
      if (b != null) await b;
    }();
  }

  void _startVoice() {
    _pendingComplete = false;
    _voiceDone = null;
    namePause = false;
    voice.stop();
    final f = (step.upachara == 'sankalpam' ? _splitSankalpam() : null) ?? voice.play(step.voice);
    if (f == null) {
      voice.speak(_spokenFor(step));
      return;
    }
    _voiceDone = f;
    final at = stepIndex;
    f.whenComplete(() {
      if (!identical(_voiceDone, f)) return;
      _voiceDone = null;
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
      _after(c.at, () {
        bridge.send(SanctumCommand('cue', {'upachara': step.upachara, 'cue': c.type.name, 'arg': c.arg}));
        if (c.type == CueType.highlightName) {
          actionsDone = c.arg as int;
          notifyListeners();
        }
      });
    }
    _after(tl.duration, _completeWhenHeard);
  }

  void chooseOption(String option) {
    chosenOption = option;
    bridge.send(SanctumCommand.beginStep(step.upachara, action: step.action, target: step.target, option: option));
    notifyListeners();
  }

  void _registerAction() {
    if (!isActive || mode == PoojaMode.watch) return;
    if (namePause) {
      resumeSankalpam();
      return;
    }
    actionsDone++;
    stepProgress = 0;
    final effect = WatchChoreography.effectOfAction(step.upachara);
    if (effect != null) {
      bridge.send(SanctumCommand('cue', {'upachara': step.upachara, 'cue': effect.name, 'arg': null}));
    }
    if (step.action == PoojaAction.archana && actionsDone < step.target && _voiceDone == null) {
      voice.speak(step.names[nameIndex].script);
    }
    if (actionsDone >= step.target) {
      _completeWhenHeard();
    } else {
      notifyListeners();
    }
  }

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
    _cancelTimers();
    _sub.cancel();
    NotificationGate.poojaActive.value = false;
    super.dispose();
  }
}
