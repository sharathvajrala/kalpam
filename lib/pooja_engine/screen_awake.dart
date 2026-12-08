/// Keeps the phone's screen awake for the length of a pooja session
/// (founder, 8 Dec 2026: the screen must not go off or auto-lock during
/// Archana or any pooja). Acquired when a pooja session screen opens —
/// the everyday PoojaScreen, the Padi Pooja screen, the VratamScreen —
/// and released when the devotee leaves, so normal auto-lock resumes.
///
/// The bhajan/chant player is deliberately NOT covered: background and
/// lock-screen playback there is a designed feature.
///
/// Reference-counted: session screens nest (a VratamScreen pushes a
/// PoojaScreen), and the platform wakelock is only released when the
/// last session screen closes.
library;

import 'package:flutter/foundation.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// The platform side of [ScreenAwake]; replaced in tests.
abstract class AwakeGate {
  Future<void> enable();
  Future<void> disable();
}

class _WakelockPlusGate implements AwakeGate {
  @override
  Future<void> enable() async {
    try {
      await WakelockPlus.enable();
    } catch (e) {
      // A platform that refuses the wakelock must never break a pooja.
      debugPrint('[screen-awake] enable failed: $e');
    }
  }

  @override
  Future<void> disable() async {
    try {
      await WakelockPlus.disable();
    } catch (e) {
      debugPrint('[screen-awake] disable failed: $e');
    }
  }
}

class ScreenAwake {
  ScreenAwake._();

  /// Test seam: swap in a recording gate.
  static AwakeGate gate = _WakelockPlusGate();

  static int _holders = 0;

  /// How many session screens currently hold the wakelock (tests read it).
  static int get holders => _holders;

  static Future<void> enable() async {
    _holders++;
    if (_holders == 1) await gate.enable();
  }

  static Future<void> disable() async {
    if (_holders == 0) return;
    _holders--;
    if (_holders == 0) await gate.disable();
  }

  /// Test seam: forget all holders (a test that leaked a screen must not
  /// poison the next one's counts).
  static void resetForTest() => _holders = 0;
}
