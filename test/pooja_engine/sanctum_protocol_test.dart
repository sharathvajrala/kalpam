import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/core/content/localized.dart';
import 'package:kalpam/core/content/models.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/pooja_engine/pooja_session.dart';
import 'package:kalpam/pooja_engine/sanctum_bridge.dart';

/// The Unity sanctum (unity/kalpam-unity) reads exactly these messages.
void main() {
  late PackRepository repo;
  setUpAll(() async => repo = await PackRepository.load((p) => File(p).readAsString()));

  PoojaStep archana(int n) => PoojaStep.archana(
        title: const LocalizedText({'en': 'Archana'}),
        instruction: const LocalizedText({'en': 'Offer'}),
        names: repo.stotras['ayyappa_saranam_108']!.lines.take(n).toList(),
      );

  test('loadSanctum carries god, colours and the archana count from the pack', () async {
    final d = repo.deities['ayyappa']!;
    for (final n in [3, 108]) {
      final bridge = SanctumBridge();
      final s = PoojaSession(
        deity: d, vidhanam: d.pooja('nitya5')!.withArchana(archana(n)), mode: PoojaMode.watch,
        bridge: bridge, lang: 'te', devoteeName: 'Ravi', gotram: 'Bharadwaja', timeScale: 0.001,
      );
      await s.start();
      final load = jsonDecode(bridge.sentLog.first) as Map<String, dynamic>;
      expect(load['type'], 'loadSanctum');
      expect(load['sceneId'], 'sanctum_ayyappa');
      expect(load['deityId'], 'ayyappa');
      // Whatever the pack holds today (12 placeholder names until the
      // verified 108 land) is what the sanctum lays out: no code change.
      expect(load['archanaCount'], repo.stotras['ayyappa_saranam_108']!.lines.take(n).length);
      expect(load['closingType'], 'curtains');
      expect(load['primary'], matches(RegExp(r'^#[0-9A-F]{6}$')));
      expect(load['devoteeName'], 'Ravi');
      expect(load['gotram'], 'Bharadwaja');
      s.end();
      s.dispose();
    }
  });

  test('every god with a sanctum sends the same message shape (god-agnostic)', () {
    for (final d in repo.deities.values.where((d) => !d.isLight)) {
      final st = sanctumStateFor(d, d.poojas.first);
      expect(st.keys, containsAll(['deityId', 'primary', 'accent', 'closingType', 'archanaCount']));
    }
  });

  test('Unity events decode into bridge events', () {
    expect(SanctumEvent.decode('{"type":"ready","value":0}').type, SanctumEventType.ready);
    final fps = SanctumEvent.decode('{"type":"fps","value":29.7}');
    expect(fps.type, SanctumEventType.fps);
    expect(fps.value, closeTo(29.7, 1e-9));
    expect(jsonDecode(SanctumCommand.hello().encode('local', 0))['type'], 'hello');
  });
}
