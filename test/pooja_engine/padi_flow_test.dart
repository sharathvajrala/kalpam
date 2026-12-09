// Build 1.2.0 WS2: the Padi Pooja wiring — the 35-entry sequence of
// PADI-SPOKEN-RENDER-LIST.md (27 Guruswamy renders + 6 reuses + the name
// mechanism + the interim avahanam reuse), bound to the scene contract's
// phases and step messages, in both modes.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/features/padi/padi_flow.dart';
import 'package:kalpam/pooja_engine/sanctum_bridge.dart';

class _Rig {
  final played = <String>[];
  final sent = <SanctumCommand>[];
  final spoken = <String>[];
  late final PadiFlowController flow = PadiFlowController(
    playClip: (id) async => played.add(id),
    send: sent.add,
    sayName: (line) async => spoken.add(line),
    devoteeName: 'Sharath',
    gotram: 'Bharadwaja',
    timeScale: 0.001,
  );

  List<String> get phases => [for (final c in sent.where((c) => c.type == 'padiPhase')) '${c.payload['phase']}${c.payload['step'] != null ? ':${c.payload['step']}' : ''}'];
  List<int> get completedSteps => [for (final c in sent.where((c) => c.type == 'padiCompleteStep')) c.payload['step'] as int];
}

void main() {
  test('darshan: the whole sequence plays in the founder\'s order (9 Dec 2026), phases and step messages bound', () async {
    final r = _Rig();
    r.flow.setHandsOn(false);
    await r.flow.start();
    expect(r.flow.phase, PadiPhase.done);
    expect(r.flow.litCount, 18);
    expect(r.played, [
      PadiClips.opening,
      PadiClips.ganapatiInstr, PadiClips.ganapatiDhyanam, PadiClips.sankalpam05a, PadiClips.sankalpamPrompt,
      // (name pause — no clip)
      PadiClips.sankalpam05b, PadiClips.avahanamInstr, PadiClips.avahanamInterim,
      // Avahanam carries invocation ONLY: the lamp-lighting instruction
      // (stepsInstr) must NOT sound here — it belongs to the steps
      // phase alone (founder, live on 1.2.2, 9 Dec 2026).
      // Abhishekam: the G-2 narration, then the template's verified
      // snanam run.
      PadiClips.abhishekamInstr, PadiClips.asanam, PadiClips.padyam, PadiClips.arghyam, PadiClips.achamaniyam,
      PadiClips.madhuparkam, PadiClips.panchamrutaSnanam, PadiClips.shuddhodakaSnanam, PadiClips.vastram, PadiClips.yajnopaveetam,
      // The main pooja — archana (alankaram, anga pooja, moola mantram,
      // pushpam archana, the 16 names, dhoopam, deepam).
      PadiClips.parimalaDravyani, PadiClips.akshatalu, PadiClips.angaPooja, PadiClips.moolaMantram,
      PadiClips.pushpamArchana, PadiClips.archana16, PadiClips.archanaClosing, PadiClips.dhoopam, PadiClips.deepam,
      // Naivedyam (G-3 narration + the template's pair).
      PadiClips.naivedyamInstr, PadiClips.naivedyam, PadiClips.tambulam,
      // Bhajans + sharana ghosha (the ghosha lives here, not in the
      // closing — unchanged by the reorder).
      PadiClips.ghoshaInstr, PadiClips.sharanaGhosha, PadiClips.saranamSong,
      // Padi — the 18 steps: the steps instruction sounds only now,
      // then each step's salutation, meaning and action instruction.
      PadiClips.stepsInstr,
      for (var n = 1; n <= 18; n++) ...[PadiClips.salutation(n), PadiClips.meaning(n), PadiClips.stepAction],
      // The Padam song, attached to the steps block (right after
      // step 18), then the closing: Harivarasanam, aarathi, prasadam.
      PadiClips.song,
      PadiClips.harivarasanam, PadiClips.aarathiInstr, PadiClips.neerajanam, PadiClips.closing,
    ]);
    expect(r.phases, [
      'opening', 'sankalpam', 'abhishekam', 'archana', 'naivedyam', 'bhajans',
      for (var n = 1; n <= 18; n++) 'step:$n',
      'song', 'closing',
    ]);
    expect(r.completedSteps, [for (var n = 1; n <= 18; n++) n]);
    // The name mechanism spoke the devotee's own line in the pause.
    expect(r.spoken, ['Bharadwaja గోత్రోద్భవస్య Sharath నామధేయస్య']);
    r.flow.dispose();
  });

  test('hands-on: each step waits for its tap; a wrong-step tap is ignored', () async {
    final r = _Rig();
    final done = r.flow.start();
    // The founder's order (9 Dec 2026): the sanctum phases come BEFORE
    // the steps. In Hands-on each holds at its offering moment until
    // the devotee acts. Poll on the PHASE (not just the wait flag):
    // the flag stays up across the hand-off between one phase's wait
    // and the next, so a flag-only poll can fire performAction at a
    // wait that has already been released.
    for (final phase in [PadiPhase.abhishekam, PadiPhase.archana, PadiPhase.naivedyam]) {
      for (var i = 0; i < 200 && !(r.flow.phase == phase && r.flow.awaitingAction); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 2));
      }
      expect(r.flow.phase, phase);
      expect(r.flow.awaitingAction, isTrue, reason: '$phase waits for the devotee\'s offering');
      r.flow.performAction();
    }
    // Then the bhajans run through and the steps phase begins: let the
    // flow reach step 1's tap wait.
    for (var i = 0; i < 200 && !r.flow.awaitingTap; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
    expect(r.flow.awaitingTap, isTrue);
    expect(r.flow.currentStep, 1);
    expect(r.played.last, PadiClips.stepAction, reason: 'salutation then action instruction, then the tap');
    r.flow.onEvent(const SanctumEvent(SanctumEventType.padiStepTapped, value: 2));
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(r.flow.awaitingTap, isTrue, reason: 'step 2 is not the active step');
    expect(r.completedSteps, isEmpty);
    // Drive all 18 taps (with their lit confirmations).
    for (var n = 1; n <= 18; n++) {
      for (var i = 0; i < 50 && !r.flow.awaitingTap; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 2));
      }
      expect(r.flow.currentStep, n);
      r.flow.onEvent(SanctumEvent(SanctumEventType.padiStepTapped, value: n.toDouble()));
      for (var i = 0; i < 50 && r.flow.litCount < n; i++) {
        r.flow.onEvent(SanctumEvent(SanctumEventType.padiStepLit, value: n.toDouble()));
        await Future<void>.delayed(const Duration(milliseconds: 2));
      }
      expect(r.flow.litCount, n);
    }
    await done;
    expect(r.flow.phase, PadiPhase.done);
    r.flow.dispose();
  });

  test('switching to Darshan mid-step releases the tap wait (the contract clears a pending tap)', () async {
    final r = _Rig();
    final done = r.flow.start();
    // The sanctum phases precede the steps (founder's order): release
    // their offering waits on the way to step 1's tap wait.
    for (var i = 0; i < 400 && !r.flow.awaitingTap; i++) {
      if (r.flow.awaitingAction) r.flow.performAction();
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
    expect(r.flow.awaitingTap, isTrue);
    r.flow.setHandsOn(false);
    await done;
    expect(r.flow.phase, PadiPhase.done);
    expect(r.sent.any((c) => c.type == 'padiMode' && c.payload['mode'] == 'darshan'), isTrue);
    r.flow.dispose();
  });

  test('no name and gotram: the pause still runs, nothing is spoken, the flow completes', () async {
    final played = <String>[];
    final flow = PadiFlowController(
      playClip: (id) async => played.add(id),
      send: (_) {},
      sayName: (line) async => fail('no line may be spoken without name+gotram'),
      timeScale: 0.001,
    );
    flow.setHandsOn(false);
    await flow.start();
    expect(flow.phase, PadiPhase.done);
    expect(flow.sankalpamNameLine, 'మీ గోత్రం, మీ పేరు చెప్పండి');
    flow.dispose();
  });

  test('song not in the bundle: no song phase, no stall, closing still complete', () async {
    final played = <String>[];
    final phases = <String>[];
    final flow = PadiFlowController(
      playClip: (id) async => played.add(id),
      send: (c) {
        if (c.type == 'padiPhase') phases.add(c.payload['phase'] as String);
      },
      songAvailable: false,
      timeScale: 0.001,
    );
    flow.setHandsOn(false);
    await flow.start();
    expect(flow.phase, PadiPhase.done);
    expect(played, isNot(contains(PadiClips.song)));
    expect(phases, isNot(contains('song')));
    flow.dispose();
  });

  test('the song is skippable', () async {
    var songFinished = false;
    final flow = PadiFlowController(
      playClip: (id) async {
        if (id == PadiClips.song) {
          await Future<void>.delayed(const Duration(seconds: 30));
          songFinished = true;
        }
      },
      send: (_) {},
      stopClip: () {},
      timeScale: 0.001,
    );
    flow.setHandsOn(false);
    final done = flow.start();
    for (var i = 0; i < 100 && flow.phase != PadiPhase.song; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
    expect(flow.phase, PadiPhase.song);
    flow.skipSong();
    await done;
    expect(flow.phase, PadiPhase.done);
    expect(songFinished, isFalse, reason: 'the skip ended the song phase without waiting for the recording');
    flow.dispose();
  });

  test('manifest: the 27 Padi clips and the song are registered, with files, measured durations and hashes', () {
    final m = jsonDecode(File('assets/audio/manifest.json').readAsStringSync()) as Map<String, dynamic>;
    final tracks = {for (final t in (m['tracks'] as List).cast<Map<String, dynamic>>()) t['id'] as String: t};
    const expectedDur = {
      'instr_opening': 8.13, 'instr_ganapati': 6.75, 'sankalpam_05b': 30.43, 'instr_avahanam': 6.75,
      'instr_steps': 8.64, 'instr_step_action': 5.47, 'instr_ghosha': 5.18, 'instr_aarathi': 4.51, 'instr_closing': 5.86,
    };
    var total = 0.0;
    for (final e in expectedDur.entries) {
      final t = tracks['audio.gs.ayyappa.padi.${e.key}'];
      expect(t, isNotNull, reason: e.key);
      expect(File(t!['file'] as String).existsSync(), isTrue, reason: e.key);
      expect((t['duration_sec'] as num).toDouble(), closeTo(e.value, 0.06), reason: e.key);
      expect((t['sha256_mp3_prefix'] as String).length, 16, reason: e.key);
      expect(t['pending'], isNot(true), reason: e.key);
      total += e.value;
    }
    for (var n = 1; n <= 18; n++) {
      final id = 'audio.gs.ayyappa.padi.step_${n.toString().padLeft(2, '0')}_salutation';
      final t = tracks[id];
      expect(t, isNotNull, reason: id);
      expect(File(t!['file'] as String).existsSync(), isTrue, reason: id);
      total += (t['duration_sec'] as num).toDouble();
    }
    expect(total, closeTo(202.9, 1.0), reason: 'the render batch totalled 202.9 s');
    // The 18 fuller step-meaning clips (scene-completion batch, Item D):
    // registered with files, measured durations and hashes; rendered
    // 8 Dec 2026 at the Ayyappa bed gain (0.012).
    var meaningTotal = 0.0;
    for (var n = 1; n <= 18; n++) {
      final id = 'audio.gs.ayyappa.padi.step_${n.toString().padLeft(2, '0')}_meaning';
      final t = tracks[id];
      expect(t, isNotNull, reason: id);
      expect(File(t!['file'] as String).existsSync(), isTrue, reason: id);
      expect((t['sha256_mp3_prefix'] as String).length, 16, reason: id);
      expect(t['pending'], isNot(true), reason: id);
      expect(t['encoding'], contains('0.012'), reason: id);
      meaningTotal += (t['duration_sec'] as num).toDouble();
    }
    expect(meaningTotal, closeTo(215.37, 1.5), reason: 'the meaning render batch totalled 215.37 s');
    final song = tracks['audio.padi.song']!;
    expect(song['bundle'], isNot(false), reason: 'the Mana Stars permission landed 6 Dec 2026 — the song ships');
    expect(File(song['file'] as String).existsSync(), isTrue);
    expect(File(song['file'] as String).lengthSync(), 2080656);
    expect(song['license'], contains('permission confirmed by the founder'));
    expect(song['license'], contains('Mana Stars broadcast'));
  });

  test('step anchors are the contract\'s, in order', () {
    expect(padiSteps.map((s) => s.anchor).toList(), [
      for (var n = 1; n <= 5; n++) 'padi_step_${n.toString().padLeft(2, '0')}_panchendriya_$n',
      for (var n = 6; n <= 13; n++) 'padi_step_${n.toString().padLeft(2, '0')}_ashtaraga_${n - 5}',
      for (var n = 14; n <= 16; n++) 'padi_step_${n.toString().padLeft(2, '0')}_triguna_${n - 13}',
      'padi_step_17_vidya',
      'padi_step_18_avidya',
    ]);
    // Every meaning is bilingual-complete (the Dwarapalak rule for data).
    for (final s in padiSteps) {
      expect(s.meaning.en, isNotEmpty);
      expect(s.meaning.of('te'), isNotEmpty);
      expect(s.meaning.of('te'), isNot(s.meaning.en));
    }
  });

  group('transport (8 Dec 2026: pause / stop / previous step)', () {
    Future<void> until(bool Function() ok, String what) async {
      for (var i = 0; i < 300; i++) {
        if (ok()) return;
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      fail('timed out waiting for $what');
    }

    /// Finishes gated clips until [ok] holds (the tap waits have no
    /// pending clip, so this settles exactly there). The sanctum
    /// phases precede the steps (founder's order), so their offering
    /// waits are released on the way.
    Future<void> drive(_GateRig rig, bool Function() ok, String what) async {
      for (var i = 0; i < 400; i++) {
        rig.finishClip();
        if (rig.flow.awaitingAction) rig.flow.performAction();
        if (ok()) return;
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      fail('timed out driving to $what');
    }

    Future<void> toStep(_GateRig rig, int step) async {
      final f = rig.flow;
      for (var n = 1; n < step; n++) {
        await drive(rig, () => f.awaitingTap && f.currentStep == n, 'tap wait at step $n');
        f.onEvent(SanctumEvent(SanctumEventType.padiStepTapped, value: n.toDouble()));
        f.onEvent(SanctumEvent(SanctumEventType.padiStepLit, value: n.toDouble()));
      }
      await drive(rig, () => f.awaitingTap && f.currentStep == step, 'tap wait at step $step');
    }

    test('pause halts clip progression; resume continues', () async {
      final rig = _GateRig();
      final f = rig.flow..setHandsOn(false); // Watch: no tap waits
      final done = f.start();
      await until(() => rig.played.length == 1, 'first clip');
      rig.finishClip();
      await until(() => rig.played.length == 2, 'second clip');
      f.pause();
      expect(rig.pauses, 1);
      rig.finishClip(); // the sounding clip ends while paused
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(rig.played.length, 2, reason: 'no new clip starts while paused');
      f.resume();
      expect(rig.resumes, 1);
      await until(() => rig.played.length == 3, 'clip after resume');
      for (var i = 0; i < 600 && f.phase != PadiPhase.done; i++) {
        rig.finishClip();
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      await done;
      expect(f.phase, PadiPhase.done);
      f.dispose();
    });

    test('stop mid-step retires the runner; nothing advances after', () async {
      final rig = _GateRig();
      final f = rig.flow;
      final done = f.start();
      await toStep(rig, 1);
      f.stop();
      expect(f.stopped, isTrue);
      expect(rig.sent.any((c) => c.type == 'stopAll'), isTrue);
      await done; // the runner returns instead of hanging on the tap wait
      expect(rig.completedSteps, isEmpty);
      f.dispose();
    });

    test('a tap while paused is held, not consumed', () async {
      final rig = _GateRig();
      final f = rig.flow;
      final done = f.start();
      await toStep(rig, 1);
      f.pause();
      f.onEvent(const SanctumEvent(SanctumEventType.padiStepTapped, value: 1));
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(rig.completedSteps, isEmpty);
      expect(f.awaitingTap, isTrue);
      f.resume();
      f.onEvent(const SanctumEvent(SanctumEventType.padiStepTapped, value: 1));
      await until(() => rig.completedSteps.length == 1, 'step completes after resume');
      f.stop();
      await done;
      f.dispose();
    });

    test('previous step rewinds, resets the staircase and re-runs the step', () async {
      final rig = _GateRig();
      final f = rig.flow;
      final done = f.start();
      await toStep(rig, 2);
      expect(f.litCount, 1);
      expect(f.canGoBack, isTrue);
      f.previousStep();
      await drive(rig, () => f.awaitingTap && f.currentStep == 1, 'back at step 1');
      expect(rig.sent.any((c) => c.type == 'padiReset'), isTrue, reason: 'the staircase is reset for the re-run');
      expect(f.litCount, 0);
      f.onEvent(const SanctumEvent(SanctumEventType.padiStepTapped, value: 1));
      f.onEvent(const SanctumEvent(SanctumEventType.padiStepLit, value: 1));
      await drive(rig, () => f.awaitingTap && f.currentStep == 2, 'step 2 again');
      f.stop();
      await done;
      f.dispose();
    });
  });

  group('Item 0: the device tap path (scene-completion batch, 8 Dec 2026)', () {
    Future<void> until(bool Function() ok, String what) async {
      for (var i = 0; i < 300; i++) {
        if (ok()) return;
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      fail('timed out waiting for $what');
    }

    Future<void> drive(_GateRig rig, bool Function() ok, String what) async {
      for (var i = 0; i < 400; i++) {
        rig.finishClip();
        if (rig.flow.awaitingAction) rig.flow.performAction();
        if (ok()) return;
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      fail('timed out driving to $what');
    }

    test('an early tap during the salutation completes the step — no second tap needed', () async {
      final rig = _GateRig();
      final f = rig.flow;
      final done = f.start();
      // Reach step 1 with its salutation still sounding (a clip gated).
      await drive(rig, () => rig.played.contains(PadiClips.salutation(1)), 'step 1 salutation');
      expect(f.currentStep, 1);
      expect(f.awaitingTap, isFalse, reason: 'the tap wait has not begun — this is the founder\'s phone case');
      // The devotee taps the glowing step now (and once more, impatient).
      f.onEvent(const SanctumEvent(SanctumEventType.padiStepTapped, value: 1));
      f.onEvent(const SanctumEvent(SanctumEventType.padiStepTapped, value: 1));
      expect(f.hasBufferedTap, isTrue, reason: 'the early tap is buffered, not dropped');
      expect(rig.completedSteps, isEmpty, reason: 'nothing completes before the clips finish');
      // Let the salutation, meaning and action clips finish: the step
      // completes from the buffered tap alone.
      await drive(rig, () => rig.completedSteps.contains(1), 'step 1 completes from the buffered tap');
      expect(f.hasBufferedTap, isFalse, reason: 'the buffer is consumed by the completion');
      f.onEvent(const SanctumEvent(SanctumEventType.padiStepLit, value: 1));
      // A mid step behaves the same: early tap at step 2's salutation.
      await drive(rig, () => rig.played.contains(PadiClips.salutation(2)), 'step 2 salutation');
      f.onEvent(const SanctumEvent(SanctumEventType.padiStepTapped, value: 2));
      await drive(rig, () => rig.completedSteps.contains(2), 'step 2 completes from its buffered tap');
      f.stop();
      await done;
      f.dispose();
    });

    test('an early tap on the WRONG step is not buffered', () async {
      final rig = _GateRig();
      final f = rig.flow;
      final done = f.start();
      await drive(rig, () => rig.played.contains(PadiClips.salutation(1)), 'step 1 salutation');
      f.onEvent(const SanctumEvent(SanctumEventType.padiStepTapped, value: 2));
      expect(f.hasBufferedTap, isFalse);
      // The step still waits for its own tap when the wait begins.
      await drive(rig, () => f.awaitingTap && f.currentStep == 1, 'step 1 tap wait');
      f.onEvent(const SanctumEvent(SanctumEventType.padiStepTapped, value: 1));
      await until(() => rig.completedSteps.contains(1), 'step 1 completes on its wait tap');
      f.stop();
      await done;
      f.dispose();
    });
  });

  test('scene cues: the sanctum offerings and the closing aarathi, in flow order (Items C+F)', () async {
    final r = _Rig();
    r.flow.setHandsOn(false);
    await r.flow.start();
    final cues = [for (final c in r.sent.where((c) => c.type == 'cue')) c.payload['cue'] as String];
    expect(cues, ['pour', 'flowers', 'offerTray', 'bell', 'aartiCircle'],
        reason: 'abhishekam pour, archana flowers, naivedyam tray — then the closing aarathi: one bell at the round\'s start, then the plate circles');
    r.flow.dispose();
  });
}

/// A rig whose clips finish only when the test completes them, so
/// pause/resume can be observed mid-clip.
class _GateRig {
  final played = <String>[];
  final sent = <SanctumCommand>[];
  final pending = <Completer<void>>[];
  int pauses = 0;
  int resumes = 0;

  List<int> get completedSteps => [for (final c in sent.where((c) => c.type == 'padiCompleteStep')) c.payload['step'] as int];

  late final PadiFlowController flow = PadiFlowController(
    playClip: (id) {
      played.add(id);
      final c = Completer<void>();
      pending.add(c);
      return c.future;
    },
    send: sent.add,
    sayName: (_) async {},
    stopClip: () {},
    pauseClip: () => pauses++,
    resumeClip: () => resumes++,
    devoteeName: 'Sharath',
    gotram: 'Bharadwaja',
    songAvailable: true,
    timeScale: 0.01,
  );

  void finishClip() {
    if (pending.isNotEmpty) pending.removeAt(0).complete();
  }
}
