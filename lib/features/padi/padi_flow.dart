/// Padi Pooja flow: the clip sequence, the scene binding and the step
/// state machine for Ayyappa's 18 sacred steps, inside the full home
/// Maha Padi Pooja.
///
/// The phase order is the founder's order (9 Dec 2026, superseding
/// the Atlanta booklet's day-programme timetable that 1.2.2 shipped —
/// he rejected that order on his phone): Ganapati pooja → Sankalpam →
/// Avahanam → Abhishekam → Archana (the main pooja) → Naivedyam →
/// Bhajans → Padi (the 18 steps, the Padam song attached right after
/// step 18) → Harivarasanam → Aarathi → prasadam/closing. The
/// avahanam carries invocation content only; the lamp-lighting
/// instruction sounds at the steps phase alone. The binding table lives in
/// project-docs/padi/CLIP-BINDING.md; the spoken Padi clips follow
/// files/PADI-SPOKEN-RENDER-LIST.md and files/PADI-MEANING-TEXTS.md,
/// and the sanctum phases reuse the everyday Ayyappa template's
/// verified clips. The scene side is project-docs/padi/SCENE-CONTRACT.md:
/// Flutter owns audio, timing and the step sequence; the scene renders
/// what it is told and reports taps.
///
/// Per step the order is: the step's salutation sounds, then the step's
/// fuller spoken meaning (scene-completion batch, Item D), then the
/// step-action instruction ("hear the word, press the step, light
/// the lamp"), then — Hands-on — the devotee's tap on the step, then
/// `padiCompleteStep` lights the lamp and offers the step's flowers.
/// A tap that lands on the current step at ANY point of its turn counts
/// (Item 0: early taps are buffered, never dropped). Darshan runs the
/// same sequence with no tap. The song is ONE live recording with no verified per-verse cue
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

  /// The step's fuller spoken meaning (audit item C3, rendered in the
  /// scene-completion batch from the requirements doc's own step
  /// meanings — see files/PADI-MEANING-TEXTS.md). Plays between the
  /// salutation and the step-action instruction.
  static String meaning(int n) => 'audio.gs.ayyappa.padi.step_${n.toString().padLeft(2, '0')}_meaning';
  static const ghoshaInstr = 'audio.gs.ayyappa.padi.instr_ghosha';
  static const sharanaGhosha = 'audio.gs.ayyappa.step_34'; // reuse
  static const harivarasanam = 'audio.cc.harivarasanam_sailaja'; // reuse
  static const aarathiInstr = 'audio.gs.ayyappa.padi.instr_aarathi';
  static const neerajanam = 'audio.gs.ayyappa.step_29'; // reuse
  static const closing = 'audio.gs.ayyappa.padi.instr_closing';
  static const song = 'audio.padi.song';

  // Item F (scene-completion batch): the Atlanta booklet phases wired
  // from the everyday Ayyappa template's verified clips (the study's
  // §6 app mapping). New Padi narration only where the study prescribes
  // it (G-2 abhishekam, G-3 naivedyam) — no traditional text composed.
  static const abhishekamInstr = 'audio.gs.ayyappa.padi.instr_abhishekam'; // G-2 narration
  static const asanam = 'audio.gs.ayyappa.step_10'; // reuse
  static const padyam = 'audio.gs.ayyappa.step_11'; // reuse
  static const arghyam = 'audio.gs.ayyappa.step_12'; // reuse
  static const achamaniyam = 'audio.gs.ayyappa.step_13'; // reuse
  static const madhuparkam = 'audio.gs.ayyappa.step_14'; // reuse
  static const panchamrutaSnanam = 'audio.gs.ayyappa.step_15'; // reuse
  static const shuddhodakaSnanam = 'audio.gs.ayyappa.step_16'; // reuse
  static const vastram = 'audio.gs.ayyappa.step_17'; // reuse
  static const yajnopaveetam = 'audio.gs.ayyappa.step_18'; // reuse
  static const parimalaDravyani = 'audio.gs.ayyappa.step_19'; // reuse (alankaram)
  static const akshatalu = 'audio.gs.ayyappa.step_20'; // reuse (alankaram)
  static const angaPooja = 'audio.gs.ayyappa.step_21'; // reuse
  static const moolaMantram = 'audio.gs.ayyappa.step_22'; // reuse
  static const pushpamArchana = 'audio.gs.ayyappa.step_24'; // reuse
  static const archana16 = 'audio.gs.ayyappa.archana_16'; // reuse (16 names)
  static const archanaClosing = 'audio.gs.ayyappa.archana_closing'; // reuse
  static const dhoopam = 'audio.gs.ayyappa.step_25'; // reuse
  static const deepam = 'audio.gs.ayyappa.step_26'; // reuse
  static const naivedyamInstr = 'audio.gs.ayyappa.padi.instr_naivedyam'; // G-3 narration
  static const naivedyam = 'audio.gs.ayyappa.step_27'; // reuse
  static const tambulam = 'audio.gs.ayyappa.step_28'; // reuse
  static const saranamSong = 'audio.gs.ayyappa.saranam_108_song'; // reuse (bhajans)
}

/// The flow's phases, in play order — the founder's order
/// (9 Dec 2026): opening (Ganapati pooja) → Sankalpam → avahanam →
/// abhishekam → archana (the main pooja) → naivedyam → bhajans →
/// steps (the 18 steps) → song (the Padam, attached to the steps) →
/// closing (Harivarasanam → aarathi → prasadam). Phases with no
/// verified material (Ganapathi Homam, Subramanya Pooja, the
/// Bhoothanatha opening sloka, the morning Sabarigireesashtakam) are
/// NOT silently dropped — they are named sourcing gaps in the batch
/// manifest, awaiting sourcing.
enum PadiPhase { opening, sankalpam, abhishekam, archana, naivedyam, bhajans, steps, song, closing, done }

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
    this.pauseClip,
    this.resumeClip,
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

  /// Pauses / resumes the clip that is sounding now (the screen's audio
  /// service). The flow's own progression halts separately, at the
  /// checkpoint after the current clip, so a pause taken between clips
  /// still freezes the pooja before the next line is spoken.
  final void Function()? pauseClip;
  final void Function()? resumeClip;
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

  /// Hands-on in the sanctum phases (Item F): the abhishekam, archana
  /// and naivedyam phases each hold at their offering moment until the
  /// devotee performs the action — the panel's offering button, or a
  /// scene tap (the same tap-to-perform pattern as the steps). Darshan
  /// never waits. [performAction] releases the wait.
  bool awaitingAction = false;

  /// Transport state (founder, 8 Dec 2026: the Padi screen had no way to
  /// pause or stop the pooja). [paused] freezes the sounding clip and the
  /// flow's progression; [stopped] ends the pooja where it stands — the
  /// screen then offers only Done, like the everyday flow's stop.
  bool paused = false;
  bool stopped = false;

  bool _started = false;
  bool _disposed = false;
  int _gen = 0;
  int? _rewindTo;

  /// A tap for the current step that arrived BEFORE the tap wait began
  /// (scene-completion batch, Item 0). On the founder's phone the step
  /// glows for the whole step phase, so a devotee naturally taps while
  /// the salutation is still sounding; the shipped flow dropped that
  /// tap (it only listened during the wait) while Unity latched its own
  /// `_awaiting` on the same tap and refused every later one — the two
  /// together hard-stuck Hands-on at step 1. A tap for the current step
  /// is therefore buffered whenever it lands during the step's clips
  /// and consumed the moment the tap wait begins. Duplicates are
  /// harmless: the buffer holds one step number, and consuming it is
  /// the same completion a wait-time tap produces.
  int? _bufferedTap;
  Completer<void>? _tapWait;
  Completer<void>? _actionWait;
  Completer<void>? _litWait;
  Completer<void>? _songWait;
  Completer<void>? _resumeWait;
  Timer? _delayTimer;
  Completer<void>? _delayWait;

  /// A delay the dispose can cut short: the runner wakes, sees the flow
  /// is gone, and returns — no timer outlives the screen. The delay is
  /// pause-aware: while [paused] the clock does not run down (the
  /// Sankalpam name pause keeps its full five seconds of silence), and a
  /// stop wakes it at once so the runner can retire.
  Future<void> _delay(Duration d) async {
    final sw = Stopwatch()..start();
    while (sw.elapsed < d) {
      if (_disposed || stopped) return;
      if (paused) {
        sw.stop();
        await _waitResume();
        sw.start();
        continue;
      }
      final left = d - sw.elapsed;
      final slice = left < const Duration(milliseconds: 50) ? left : const Duration(milliseconds: 50);
      _delayTimer?.cancel();
      final c = Completer<void>();
      _delayWait = c;
      _delayTimer = Timer(slice, () {
        if (!c.isCompleted) c.complete();
      });
      await c.future;
    }
  }

  Future<void> _waitResume() {
    final c = _resumeWait ??= Completer<void>();
    return c.future;
  }

  void _releasePauseGate() {
    final c = _resumeWait;
    _resumeWait = null;
    if (c != null && !c.isCompleted) c.complete();
  }

  /// Wakes every wait the runner may be parked in (a stop or a rewind
  /// interrupts taps, lamp confirmations, delays and the song alike);
  /// the runner then re-checks its state and does the right thing.
  void _wakeWaits() {
    _delayTimer?.cancel();
    for (final c in [_tapWait, _actionWait, _litWait, _songWait, _delayWait]) {
      if (c != null && !c.isCompleted) c.complete();
    }
    _releasePauseGate();
  }

  /// The Hands-on offering wait of the sanctum phases (Item F): parks
  /// the runner until the devotee performs the offering
  /// ([performAction]), the mode switches to Darshan, or the pooja is
  /// stopped. Returns false when the runner should retire.
  Future<bool> _offeringWait(int g) async {
    if (!handsOn) return _checkpoint(g);
    awaitingAction = true;
    _notify();
    _actionWait = Completer<void>();
    await _actionWait!.future;
    awaitingAction = false;
    _notify();
    if (!_alive(g) || stopped) return false;
    return _checkpoint(g);
  }

  /// The devotee performed the sanctum-phase offering (panel button or
  /// a scene tap while [awaitingAction]).
  void performAction() {
    if (!awaitingAction || paused || stopped) return;
    final w = _actionWait;
    if (w != null && !w.isCompleted) w.complete();
  }

  /// The pause gate, checked after every clip and every wait: while the
  /// devotee has paused, nothing further is spoken or lit. Returns false
  /// when the runner should retire (disposed, stopped, superseded).
  Future<bool> _checkpoint(int g) async {
    while (paused && _alive(g) && !stopped) {
      await _waitResume();
    }
    return _alive(g) && !stopped;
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
    return _checkpoint(g);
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
    // Avahanam ends the opening, and it carries invocation ONLY: the
    // instruction clip invites Swamy onto the steps, and the interim
    // clip is the template's own avahanam mantra ("Avahayami" — I
    // invoke). The lamp-lighting instruction (instr_steps) sounds at
    // the steps phase alone — in the 1.2.2 order it played immediately
    // after this mantra, so the devotee heard "light the lamps on the
    // stairs" during avahanam (founder, live on 1.2.2, 9 Dec 2026).
    // Abhishekam (the founder's order: avahanam → abhishekam → the
    // main pooja; the steps come after the bhajans). The template's
    // verified snanam run:
    // asanam → padyam → arghyam → achamaniyam → madhuparkam →
    // panchamruta snanam → shuddhodaka snanam → vastram →
    // yajnopaveetam. The G-2 instruction narration names the offering
    // and its substances (the booklet's list); no traditional text was
    // needed — the mantram clips are the template's own.
    phase = PadiPhase.abhishekam;
    send(const SanctumCommand('padiPhase', {'phase': 'abhishekam'}));
    _notify();
    if (!await _play(PadiClips.abhishekamInstr, g)) return;
    if (!await _offeringWait(g)) return;
    send(const SanctumCommand('cue', {'upachara': 'abhishekam', 'cue': 'pour', 'arg': 'panchamrutam'}));
    for (final clip in [
      PadiClips.asanam, PadiClips.padyam, PadiClips.arghyam, PadiClips.achamaniyam, PadiClips.madhuparkam,
      PadiClips.panchamrutaSnanam, PadiClips.shuddhodakaSnanam, PadiClips.vastram, PadiClips.yajnopaveetam,
    ]) {
      if (!await _play(clip, g)) return;
    }
    // The main pooja — archana (the booklet readies thamboolams "for
    // archana and Padi"; the study's §6 row 6): alankaram (parimala
    // dravyani, akshatalu), anga pooja, moola mantram, the pushpam
    // archana run, the 16 names (the Ayyappa Archana tier's verified
    // form — never silently swapped for the 108), dhoopam, deepam.
    phase = PadiPhase.archana;
    send(const SanctumCommand('padiPhase', {'phase': 'archana'}));
    _notify();
    if (!await _offeringWait(g)) return;
    send(const SanctumCommand('cue', {'upachara': 'archana', 'cue': 'flowers', 'arg': 20}));
    for (final clip in [
      PadiClips.parimalaDravyani, PadiClips.akshatalu, PadiClips.angaPooja, PadiClips.moolaMantram,
      PadiClips.pushpamArchana, PadiClips.archana16, PadiClips.archanaClosing, PadiClips.dhoopam, PadiClips.deepam,
    ]) {
      if (!await _play(clip, g)) return;
    }
    // Naivedyam (G-3 narration; the template's naivedyam + tambulam).
    phase = PadiPhase.naivedyam;
    send(const SanctumCommand('padiPhase', {'phase': 'naivedyam'}));
    _notify();
    if (!await _play(PadiClips.naivedyamInstr, g)) return;
    if (!await _offeringWait(g)) return;
    send(const SanctumCommand('cue', {'upachara': 'naivedyam', 'cue': 'offerTray', 'arg': 'naivedyam'}));
    if (!await _play(PadiClips.naivedyam, g)) return;
    if (!await _play(PadiClips.tambulam, g)) return;
    // Bhajans + sharana ghosha (the booklet's bhajan team, woven
    // through the event, is a section here — the study's §6 row 8):
    // the ghosha and the verified Saranam 108 SONG version (the
    // founder's 6 Dec ruling: the song version only). The ghosha moved
    // here from the closing, where it sat before this restructure.
    phase = PadiPhase.bhajans;
    send(const SanctumCommand('padiPhase', {'phase': 'bhajans'}));
    _notify();
    if (!await _play(PadiClips.ghoshaInstr, g)) return;
    if (!await _play(PadiClips.sharanaGhosha, g)) return;
    if (!await _play(PadiClips.saranamSong, g)) return;
    // The steps instruction sounds HERE — at the steps phase alone
    // (founder correction, 9 Dec 2026; see the avahanam note above).
    if (!await _play(PadiClips.stepsInstr, g)) return;
    // The 18 steps. A while loop, not a for: the devotee can step back
    // (previousStep) and the loop re-runs the earlier step.
    phase = PadiPhase.steps;
    var n = 1;
    while (n <= 18) {
      currentStep = n;
      _bufferedTap = null; // a stale buffer never crosses a step boundary
      send(SanctumCommand('padiPhase', {'phase': 'step', 'step': n}));
      _notify();
      if (!await _play(PadiClips.salutation(n), g)) return;
      if (_takeRewind() case final rw?) {
        n = rw;
        continue;
      }
      if (!await _play(PadiClips.meaning(n), g)) return;
      if (_takeRewind() case final rw?) {
        n = rw;
        continue;
      }
      if (!await _play(PadiClips.stepAction, g)) return;
      if (_takeRewind() case final rw?) {
        n = rw;
        continue;
      }
      if (handsOn) {
        if (_bufferedTap == n) {
          // The devotee already tapped this step while its clips were
          // sounding (Item 0): the tap counts, no second tap is asked.
          _bufferedTap = null;
        } else {
          awaitingTap = true;
          _notify();
          _tapWait = Completer<void>();
          await _tapWait!.future;
          if (!_alive(g) || stopped) return;
          awaitingTap = false;
          _notify();
        }
        if (_takeRewind() case final rw?) {
          n = rw;
          continue;
        }
        if (!await _checkpoint(g)) return;
      }
      send(SanctumCommand('padiCompleteStep', {'step': n}));
      _litWait = Completer<void>();
      await Future.any([_litWait!.future, _delay(Duration(milliseconds: (1200 * timeScale).round()))]);
      if (!_alive(g) || stopped) return;
      if (_takeRewind() case final rw?) {
        n = rw;
        continue;
      }
      if (litCount < n) litCount = n;
      _notify();
      n++;
    }
    // The song (Padi paatu): one whole recording, its own phase,
    // skippable.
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
    // Closing: Harivarasanam, then the aarathi, then prasadam — the
    // founder's order (the song, attached to the steps → Harivarasanam
    // → aarathi → prasadam/closing), with the aarathi at the
    // Harivarasanam's side as in S2/S3's combined step.
    phase = PadiPhase.closing;
    send(const SanctumCommand('padiPhase', {'phase': 'closing'}));
    _notify();
    if (!await _play(PadiClips.harivarasanam, g)) return;
    if (!await _play(PadiClips.aarathiInstr, g)) return;
    // The closing aarathi is SEEN, not only heard (scene-completion
    // batch, Item C): the aarathi plate comes before Swamy and circles
    // as in the everyday sanctum, the bell ringing once at the round's
    // start — the standing aarathi rule, the everyday flow's own cue
    // pair. (In the Padi scene the plate starts hidden with the other
    // sanctum props; the aartiCircle cue is what brings it out.)
    send(const SanctumCommand('cue', {'upachara': 'aarathi', 'cue': 'bell', 'arg': null}));
    send(const SanctumCommand('cue', {'upachara': 'aarathi', 'cue': 'aartiCircle', 'arg': null}));
    if (!await _play(PadiClips.neerajanam, g)) return;
    if (!await _play(PadiClips.closing, g)) return;
    phase = PadiPhase.done;
    currentStep = 0;
    _notify();
  }

  /// A step tap, from the scene (`padiStepTapped`) or from the panel's
  /// step lamps. (The panel lamps are a full tap path of their own, not
  /// a stand-in-only fallback: if a scene tap ever fails to arrive on a
  /// phone, the pooja can still be completed from the panel.)
  ///
  /// A tap counts whenever it lands on the current step during that
  /// step's turn — during the tap wait it completes the wait at once;
  /// earlier (while the step's salutation, meaning and action clips are
  /// still sounding) it is buffered and consumed when the wait begins
  /// (Item 0 — the two-sided latch that hard-stuck the founder's phone
  /// at step 1). A tap while paused is still held, not consumed: the
  /// pause contract is unchanged.
  void tapStep(int n) {
    if (phase != PadiPhase.steps || n != currentStep || paused || stopped) return;
    if (awaitingTap) {
      final w = _tapWait;
      if (w != null && !w.isCompleted) w.complete();
    } else if (handsOn) {
      _bufferedTap = n;
    }
  }

  /// Whether a tap for the current step already landed early and is
  /// buffered for the tap wait (Item 0; read by tests).
  bool get hasBufferedTap => _bufferedTap != null && _bufferedTap == currentStep;

  // ------------------------------------------------------------- transport
  /// Pause: the sounding clip pauses (via the screen's [pauseClip]) and
  /// the flow halts at its next checkpoint; a tap wait or the Sankalpam
  /// name pause simply holds. Nothing is lost and nothing restarts.
  void pause() {
    if (paused || stopped || !_started || phase == PadiPhase.done) return;
    paused = true;
    pauseClip?.call();
    _notify();
  }

  /// Resume from [pause]: the clip and the flow continue where they held.
  void resume() {
    if (!paused || stopped) return;
    paused = false;
    resumeClip?.call();
    _releasePauseGate();
    _notify();
  }

  /// Stop the pooja where it stands. The runner retires at its next
  /// check; the scene is told to stop (lit lamps stay lit); the screen
  /// shows the stopped state. There is no resume from a stop — the
  /// devotee closes the screen and begins again, as with the everyday
  /// flow's stop.
  void stop() {
    if (stopped || phase == PadiPhase.done) return;
    stopped = true;
    paused = false;
    awaitingTap = false;
    awaitingAction = false;
    _bufferedTap = null;
    _gen++;
    stopClip?.call();
    send(SanctumCommand.stopAll());
    _wakeWaits();
    _notify();
  }

  /// The step the Previous button returns to, or null when there is no
  /// earlier step to redo: during step n the button redoes step n−1 —
  /// or step n itself when its lamp has already lit (the pooja is about
  /// to move on, so "back" redoes the step just completed).
  int? get previousStepTarget {
    if (phase != PadiPhase.steps || stopped) return null;
    final target = litCount >= currentStep ? currentStep : currentStep - 1;
    return target >= 1 ? target : null;
  }

  bool get canGoBack => previousStepTarget != null;

  /// Go back one step (steps phase only): the current clip ends, the
  /// scene's lamps are re-set to the steps before the target, and the
  /// target step is worshipped again from its salutation.
  void previousStep() {
    final target = previousStepTarget;
    if (target == null) return;
    _rewindTo = target;
    stopClip?.call();
    _wakeWaits();
    _notify();
  }

  /// Consumes a pending rewind: re-syncs the lamp state to just before
  /// the target step and returns the step to run, or null.
  int? _takeRewind() {
    final target = _rewindTo;
    if (target == null) return null;
    _rewindTo = null;
    awaitingTap = false;
    _bufferedTap = null;
    litCount = target - 1;
    send(const SanctumCommand('padiReset', {}));
    if (litCount > 0) send(SanctumCommand('padiRestore', {'lit': litCount}));
    _notify();
    return target;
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
      _bufferedTap = null;
      final w = _tapWait;
      if (w != null && !w.isCompleted) w.complete();
      final a = _actionWait;
      if (a != null && !a.isCompleted) a.complete();
    }
    _notify();
  }

  /// Scene events (already decoded by the sanctum bridge).
  void onEvent(SanctumEvent e) {
    switch (e.type) {
      case SanctumEventType.padiStepTapped:
        // In the sanctum phases a scene tap is the devotee performing
        // the phase's offering (Item F); in the steps phase it is the
        // step tap.
        if (awaitingAction) {
          performAction();
        } else {
          tapStep((e.value ?? 0).round());
        }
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
    _wakeWaits();
    stopClip?.call();
    super.dispose();
  }
}
