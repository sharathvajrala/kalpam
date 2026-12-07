/// Padi Pooja flow (build 1.2.0): the clip sequence, the scene binding and
/// the step state machine for Ayyappa's 18 sacred steps.
///
/// The binding table lives in project-docs/padi/CLIP-BINDING.md and follows
/// files/PADI-SPOKEN-RENDER-LIST.md (35 entries: 27 Guruswamy renders,
/// 6 reuses of everyday Ayyappa clips, the Sankalpam name-insert mechanism,
/// and the avahanam mantra as an interim reuse of step_09). The scene side
/// is project-docs/padi/SCENE-CONTRACT.md: Flutter owns audio, timing and
/// the step sequence; the scene renders what it is told and reports taps.
///
/// Per step the order is the render list's: the step's salutation sounds,
/// then the step-action instruction ("hear the word, press the step, light
/// the lamp"), then — Hands-on — the devotee's tap on the step, then
/// `padiCompleteStep` lights the lamp. Darshan runs the same sequence with
/// no tap. The song is ONE live recording with no verified per-verse cue
/// timings, so it is never sliced: it sounds whole, as its own phase,
/// after the 18th lamp is lit and before the closing section, and it is
/// skippable like the everyday flows' song steps.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/content/localized.dart';
import '../../pooja_engine/sanctum_bridge.dart';

/// One of the 18 steps: its scene anchor and what it means (bilingual).
class PadiStepInfo {
  const PadiStepInfo(this.n, this.anchor, this.meaning, this.group);
  final int n;

  /// Scene object name from the contract (also the lamp's pair).
  final String anchor;
  final LocalizedText meaning, group;
}

const _senses = LocalizedText.bi('Panchendriyas — the five senses', 'పంచేంద్రియాలు — ఐదు ఇంద్రియాలు');
const _ragas = LocalizedText.bi('Ashtaragas — the eight passions to conquer', 'అష్టరాగాలు — జయించవలసిన ఎనిమిది రాగాలు');
const _gunas = LocalizedText.bi('Trigunas — the three gunas', 'త్రిగుణాలు');

const padiSteps = <PadiStepInfo>[
  PadiStepInfo(1, 'padi_step_01_panchendriya_1', LocalizedText.bi('Sight', 'దృష్టి'), _senses),
  PadiStepInfo(2, 'padi_step_02_panchendriya_2', LocalizedText.bi('Hearing', 'వినికిడి'), _senses),
  PadiStepInfo(3, 'padi_step_03_panchendriya_3', LocalizedText.bi('Smell', 'వాసన'), _senses),
  PadiStepInfo(4, 'padi_step_04_panchendriya_4', LocalizedText.bi('Taste', 'రుచి'), _senses),
  PadiStepInfo(5, 'padi_step_05_panchendriya_5', LocalizedText.bi('Touch', 'స్పర్శ'), _senses),
  PadiStepInfo(6, 'padi_step_06_ashtaraga_1', LocalizedText.bi('Kama — desire', 'కామం'), _ragas),
  PadiStepInfo(7, 'padi_step_07_ashtaraga_2', LocalizedText.bi('Krodha — anger', 'క్రోధం'), _ragas),
  PadiStepInfo(8, 'padi_step_08_ashtaraga_3', LocalizedText.bi('Lobha — greed', 'లోభం'), _ragas),
  PadiStepInfo(9, 'padi_step_09_ashtaraga_4', LocalizedText.bi('Moha — delusion', 'మోహం'), _ragas),
  PadiStepInfo(10, 'padi_step_10_ashtaraga_5', LocalizedText.bi('Asuya — envy', 'అసూయ'), _ragas),
  PadiStepInfo(11, 'padi_step_11_ashtaraga_6', LocalizedText.bi('Dambha — show', 'దంభం'), _ragas),
  PadiStepInfo(12, 'padi_step_12_ashtaraga_7', LocalizedText.bi('Mada — arrogance', 'మదం'), _ragas),
  PadiStepInfo(13, 'padi_step_13_ashtaraga_8', LocalizedText.bi('Matsarya — rivalry', 'మాత్సర్యం'), _ragas),
  PadiStepInfo(14, 'padi_step_14_triguna_1', LocalizedText.bi('Sattva — purity', 'సత్వ గుణం'), _gunas),
  PadiStepInfo(15, 'padi_step_15_triguna_2', LocalizedText.bi('Rajas — activity', 'రజో గుణం'), _gunas),
  PadiStepInfo(16, 'padi_step_16_triguna_3', LocalizedText.bi('Tamas — inertia', 'తమో గుణం'), _gunas),
  PadiStepInfo(17, 'padi_step_17_vidya', LocalizedText.bi('Vidya — knowledge', 'విద్య'), LocalizedText.bi('Vidya', 'విద్య')),
  PadiStepInfo(18, 'padi_step_18_avidya', LocalizedText.bi('Avidya — ignorance', 'అవిద్య'), LocalizedText.bi('Avidya', 'అవిద్య')),
];

/// Clip ids of the flow, in play order around the dynamic parts.
abstract final class PadiClips {
  static const opening = 'audio.gs.ayyappa.padi.instr_opening';
  static const ganapatiInstr = 'audio.gs.ayyappa.padi.instr_ganapati';
  static const ganapatiDhyanam = 'audio.gs.ayyappa.step_06'; // reuse
  static const sankalpam05a = 'audio.gs.ayyappa.step_05a'; // reuse (shared)
  static const sankalpamPrompt = 'audio.gs.ayyappa.step_05_prompt'; // reuse
  static const sankalpam05b = 'audio.gs.ayyappa.padi.sankalpam_05b';
  static const avahanamInstr = 'audio.gs.ayyappa.padi.instr_avahanam';
  static const avahanamInterim = 'audio.gs.ayyappa.step_09'; // interim reuse
  static const stepsInstr = 'audio.gs.ayyappa.padi.instr_steps';
  static const stepAction = 'audio.gs.ayyappa.padi.instr_step_action';
  static String salutation(int n) => 'audio.gs.ayyappa.padi.step_${n.toString().padLeft(2, '0')}_salutation';
  static const ghoshaInstr = 'audio.gs.ayyappa.padi.instr_ghosha';
  static const sharanaGhosha = 'audio.gs.ayyappa.step_34'; // reuse
  static const harivarasanam = 'audio.cc.harivarasanam_sailaja'; // reuse
  static const aarathiInstr = 'audio.gs.ayyappa.padi.instr_aarathi';
  static const neerajanam = 'audio.gs.ayyappa.step_29'; // reuse
  static const closing = 'audio.gs.ayyappa.padi.instr_closing';
  static const song = 'audio.padi.song';
}

enum PadiPhase { opening, sankalpam, steps, song, closing, done }

/// Plays one manifest track to completion (the screen resolves the asset;
/// a track whose file is not in this build's bundle completes at once, so
/// a missing binary never stalls or breaks the flow).
typedef PadiClipPlayer = Future<void> Function(String trackId);

/// Speaks the devotee's own gotram-and-name line in the Sankalpam pause
/// (the one founder-approved device-voice line, as in the everyday flow).
typedef PadiNameSpeaker = Future<void> Function(String line);

class PadiFlowController extends ChangeNotifier {
  PadiFlowController({
    required this.playClip,
    required this.send,
    this.sayName,
    this.stopClip,
    this.devoteeName = '',
    this.gotram = '',
    this.songAvailable = true,
    this.handsOn = true,
    this.timeScale = 1.0,
  });

  final PadiClipPlayer playClip;
  final void Function(SanctumCommand) send;
  final PadiNameSpeaker? sayName;
  final void Function()? stopClip;
  final String devoteeName, gotram;

  /// Whether the song's MP3 is in this build's bundle (feature-detected
  /// from the asset manifest by the screen).
  final bool songAvailable;
  final double timeScale;

  PadiPhase phase = PadiPhase.opening;
  int currentStep = 0;
  int litCount = 0;
  bool namePause = false;
  bool awaitingTap = false;
  bool handsOn;

  bool _started = false;
  bool _disposed = false;
  int _gen = 0;
  Completer<void>? _tapWait;
  Completer<void>? _litWait;
  Completer<void>? _songWait;
  Timer? _delayTimer;
  Completer<void>? _delayWait;

  /// A delay the dispose can cut short: the runner wakes, sees the flow
  /// is gone, and returns — no timer outlives the screen.
  Future<void> _delay(Duration d) {
    _delayTimer?.cancel();
    final c = Completer<void>();
    _delayWait = c;
    _delayTimer = Timer(d, () {
      if (!c.isCompleted) c.complete();
    });
    return c.future;
  }

  bool get hasNameAndGotra => devoteeName.trim().isNotEmpty && gotram.trim().isNotEmpty;

  /// The pause line, word for word the everyday Sankalpam's.
  String get sankalpamNameLine =>
      hasNameAndGotra ? '${gotram.trim()} గోత్రోద్భవస్య ${devoteeName.trim()} నామధేయస్య' : 'మీ గోత్రం, మీ పేరు చెప్పండి';
  String get sankalpamNameTranslit =>
      hasNameAndGotra ? '${gotram.trim()} gotrodbhavasya ${devoteeName.trim()} namadheyasya' : 'Mee gotram, mee peru cheppandi';

  PadiStepInfo? get currentStepInfo => currentStep >= 1 && currentStep <= 18 ? padiSteps[currentStep - 1] : null;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  bool _alive(int g) => !_disposed && g == _gen;

  Future<bool> _play(String id, int g) async {
    await playClip(id);
    return _alive(g);
  }

  Future<void> start() async {
    if (_started) return;
    _started = true;
    final g = ++_gen;
    // Opening.
    phase = PadiPhase.opening;
    send(const SanctumCommand('padiPhase', {'phase': 'opening'}));
    _notify();
    if (!await _play(PadiClips.opening, g)) return;
    // Sankalpam (the shared Ayyappa pattern, Padi's own 05b).
    phase = PadiPhase.sankalpam;
    send(const SanctumCommand('padiPhase', {'phase': 'sankalpam'}));
    _notify();
    if (!await _play(PadiClips.ganapatiInstr, g)) return;
    if (!await _play(PadiClips.ganapatiDhyanam, g)) return;
    if (!await _play(PadiClips.sankalpam05a, g)) return;
    if (!await _play(PadiClips.sankalpamPrompt, g)) return;
    // The name-insert pause: exactly 5 seconds, no tap ends it (the
    // everyday Sankalpam rule). Skipped cleanly when nothing interrupts:
    // the pause itself always runs, the spoken line only when the profile
    // carries both a name and a gotram.
    namePause = true;
    _notify();
    if (hasNameAndGotra && sayName != null) unawaited(sayName!(sankalpamNameLine));
    await _delay(Duration(milliseconds: (5000 * timeScale).round()));
    if (!_alive(g)) return;
    namePause = false;
    _notify();
    if (!await _play(PadiClips.sankalpam05b, g)) return;
    if (!await _play(PadiClips.avahanamInstr, g)) return;
    if (!await _play(PadiClips.avahanamInterim, g)) return;
    if (!await _play(PadiClips.stepsInstr, g)) return;
    // The 18 steps.
    phase = PadiPhase.steps;
    for (var n = 1; n <= 18; n++) {
      currentStep = n;
      send(SanctumCommand('padiPhase', {'phase': 'step', 'step': n}));
      _notify();
      if (!await _play(PadiClips.salutation(n), g)) return;
      if (!await _play(PadiClips.stepAction, g)) return;
      if (handsOn) {
        awaitingTap = true;
        _notify();
        _tapWait = Completer<void>();
        await _tapWait!.future;
        if (!_alive(g)) return;
        awaitingTap = false;
        _notify();
      }
      send(SanctumCommand('padiCompleteStep', {'step': n}));
      _litWait = Completer<void>();
      await Future.any([_litWait!.future, _delay(Duration(milliseconds: (1200 * timeScale).round()))]);
      if (!_alive(g)) return;
      if (litCount < n) litCount = n;
      _notify();
    }
    // The song: one whole recording, its own phase, skippable.
    if (songAvailable) {
      phase = PadiPhase.song;
      send(const SanctumCommand('padiPhase', {'phase': 'song'}));
      _notify();
      _songWait = Completer<void>();
      unawaited(playClip(PadiClips.song).then((_) {
        if (_songWait != null && !_songWait!.isCompleted) _songWait!.complete();
      }));
      await _songWait!.future;
      if (!_alive(g)) return;
    }
    // Closing.
    phase = PadiPhase.closing;
    send(const SanctumCommand('padiPhase', {'phase': 'closing'}));
    _notify();
    if (!await _play(PadiClips.ghoshaInstr, g)) return;
    if (!await _play(PadiClips.sharanaGhosha, g)) return;
    if (!await _play(PadiClips.harivarasanam, g)) return;
    if (!await _play(PadiClips.aarathiInstr, g)) return;
    if (!await _play(PadiClips.neerajanam, g)) return;
    if (!await _play(PadiClips.closing, g)) return;
    phase = PadiPhase.done;
    currentStep = 0;
    _notify();
  }

  /// A step tap, from the scene (`padiStepTapped`) or from the panel's
  /// step dots when the stand-in sanctum is showing.
  void tapStep(int n) {
    if (phase != PadiPhase.steps || !awaitingTap || n != currentStep) return;
    final w = _tapWait;
    if (w != null && !w.isCompleted) w.complete();
  }

  /// Skips the song phase (the everyday flows' song steps are skippable).
  void skipSong() {
    if (phase != PadiPhase.song) return;
    stopClip?.call();
    final w = _songWait;
    if (w != null && !w.isCompleted) w.complete();
  }

  /// Mode switch (the scene's mode is not locked). Switching to Darshan
  /// while a tap is pending releases the wait, as the contract's
  /// `padiMode` clears a pending tap.
  void setHandsOn(bool value) {
    if (handsOn == value) return;
    handsOn = value;
    send(SanctumCommand('padiMode', {'mode': value ? 'handsOn' : 'darshan'}));
    if (!value) {
      final w = _tapWait;
      if (w != null && !w.isCompleted) w.complete();
    }
    _notify();
  }

  /// Scene events (already decoded by the sanctum bridge).
  void onEvent(SanctumEvent e) {
    switch (e.type) {
      case SanctumEventType.padiStepTapped:
        tapStep((e.value ?? 0).round());
      case SanctumEventType.padiStepLit:
        final n = (e.value ?? 0).round();
        if (n > litCount) {
          litCount = n;
          _notify();
        }
        // Only the active step's confirmation releases its wait — a late
        // confirmation for an earlier step must not skip this one.
        if (n == currentStep) {
          final w = _litWait;
          if (w != null && !w.isCompleted) w.complete();
        }
      case SanctumEventType.padiComplete:
        final w = _litWait;
        if (w != null && !w.isCompleted) w.complete();
      default:
        break;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _gen++;
    _delayTimer?.cancel();
    final c = _delayWait;
    if (c != null && !c.isCompleted) c.complete();
    stopClip?.call();
    super.dispose();
  }
}
