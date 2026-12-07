// Founder rule (5 Dec 2026): vratams and sankalpams are Darshan (Watch)
// mode ONLY — no Hands-on variant, no mode picker, no in-screen switch.
// The rule is structural: a vidhanam marked PoojaFlowKind.vratam resolves
// to Watch in the shared flow logic (modeForFlow), the session coerces
// and locks it, and everyday god flows keep both modes.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/core/content/localized.dart';
import 'package:kalpam/core/content/models.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/pooja_engine/pooja_session.dart';
import 'package:kalpam/pooja_engine/sanctum_bridge.dart';

void main() {
  late PackRepository repo;
  setUpAll(() async => repo = await PackRepository.load((p) => File(p).readAsString()));

  /// The vidhanam the Mandala screen builds for its Udyapanam — the real
  /// pack steps, marked as a vratam flow exactly as vratam_screen does.
  PoojaVidhanam mandalaUdyapanam() {
    final v = repo.vratams['ayyappa_mandala']!;
    return PoojaVidhanam(
      id: '${v.id}:udyapanam',
      name: const LocalizedText({'en': 'Udyapanam'}),
      lengthMin: 5,
      steps: v.udyapanam,
      kind: PoojaFlowKind.vratam,
    );
  }

  PoojaVidhanam everyday() => repo.deities['ayyappa']!.pooja('guruswamy_nitya')!;

  test('modeForFlow: a vratam resolves to Watch whatever was requested; an everyday flow keeps the request', () {
    final v = mandalaUdyapanam();
    expect(v.isVratam, isTrue);
    expect(modeForFlow(vidhanam: v, requested: PoojaMode.handsOn), PoojaMode.watch);
    expect(modeForFlow(vidhanam: v, requested: PoojaMode.watch), PoojaMode.watch);
    final e = everyday();
    expect(e.isVratam, isFalse, reason: 'pack poojas default to the everyday kind');
    expect(modeForFlow(vidhanam: e, requested: PoojaMode.handsOn), PoojaMode.handsOn);
    expect(modeForFlow(vidhanam: e, requested: PoojaMode.watch), PoojaMode.watch);
  });

  test('a vratam session launched as Hands-on is coerced to Darshan and locked', () {
    final d = repo.deities['ayyappa']!;
    final s = PoojaSession(deity: d, vidhanam: mandalaUdyapanam(), mode: PoojaMode.handsOn, bridge: SanctumBridge(), lang: 'te');
    expect(s.mode, PoojaMode.watch, reason: 'no Hands-on variant exists for a vratam');
    expect(s.modeLocked, isTrue);
    s.switchMode(PoojaMode.handsOn);
    expect(s.mode, PoojaMode.watch, reason: 'the mode of a vratam never changes');
    s.dispose();
  });

  testWidgets('the Mandala Udyapanam performs itself: it never waits for an icon', (t) async {
    final d = repo.deities['ayyappa']!;
    final s = PoojaSession(
      deity: d,
      vidhanam: mandalaUdyapanam(),
      mode: PoojaMode.handsOn, // even a Hands-on request runs Darshan
      bridge: SanctumBridge(),
      lang: 'te',
      timeScale: 0.02,
    );
    await s.start();
    expect(s.isActive, isTrue);
    expect(s.mode, PoojaMode.watch);
    expect(s.expectedIcon, isNull, reason: 'Darshan never waits for the devotee to tap');
    await t.pump(const Duration(seconds: 30));
    expect(s.stepIndex, greaterThan(0), reason: 'the pooja moved on by itself, Guruswamy-guided');
    expect(s.expectedIcon, isNull);
    s.end();
    s.dispose();
  });

  test('an everyday session keeps both modes: Hands-on holds, and the switch still flips it', () {
    final d = repo.deities['ayyappa']!;
    final s = PoojaSession(deity: d, vidhanam: everyday(), mode: PoojaMode.handsOn, bridge: SanctumBridge(), lang: 'te');
    expect(s.mode, PoojaMode.handsOn);
    expect(s.modeLocked, isFalse);
    s.switchMode(PoojaMode.watch);
    expect(s.mode, PoojaMode.watch);
    s.switchMode(PoojaMode.handsOn);
    expect(s.mode, PoojaMode.handsOn);
    s.dispose();
  });
}
