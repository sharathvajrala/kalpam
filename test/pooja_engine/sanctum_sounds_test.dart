import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/core/audio/audio_manifest.dart';
import 'package:kalpam/features/sannidhanam/sanctum_sounds.dart';
import 'package:kalpam/pooja_engine/sanctum_bridge.dart';

import 'dart:io';

import 'package:kalpam/core/content/pack_repository.dart';

Future<PackRepository> loadTestRepo() => PackRepository.load((p) => File(p).readAsString());

class _Fake implements SfxPlayer {
  final played = <String>[];
  @override
  Future<void> playAsset(String asset, {double volume = 1}) async => played.add(asset);
  @override
  Future<void> fadeOut() async {}
  @override
  Future<void> stop() async {}
  @override
  Future<void> dispose() async {}
}

AudioTrack _t(String id, String file) => AudioTrack(id: id, title: id, file: file, license: 'CC0', artist: 'a', sourcePage: '', durationSec: 1);

void main() {
  test('sanctum plays Om, shankh and Harivarasanam from bundled recordings', () async {
    final repo = await loadTestRepo();
    final ayyappa = repo.deities['ayyappa']!;
    final manifest = AudioManifest({
      'audio.free.om_single': _t('audio.free.om_single', 'assets/audio/om-single.mp3'),
      'audio.free.shankh_conch': _t('audio.free.shankh_conch', 'assets/audio/shankh-conch.mp3'),
      'audio.cc.harivarasanam_sailaja': _t('audio.cc.harivarasanam_sailaja', 'assets/audio/harivarasanam.mp3'),
    }, {'assets/audio/om-single.mp3', 'assets/audio/shankh-conch.mp3', 'assets/audio/harivarasanam.mp3'});
    final bridge = SanctumBridge();
    final fakes = <_Fake>[];

    final s2 = SanctumSounds(bridge, ayyappa, manifest: manifest, playerFactory: () {
      final f = _Fake();
      fakes.add(f);
      return f;
    });
    expect(s2.recorded, ['shankh']);
    bridge.send(SanctumCommand.loadSanctum('sanctum_ayyappa', alankaram: 'daily'));
    bridge.send(const SanctumCommand('cue', {'cue': 'shankh'}));
    bridge.send(const SanctumCommand('cue', {'cue': 'playClosingAudio'}));
    final all = [for (final f in fakes) ...f.played];
    expect(all, ['assets/audio/om-single.mp3', 'assets/audio/shankh-conch.mp3', 'assets/audio/harivarasanam.mp3']);
    await s2.dispose();
  });

  test('nothing plays (and no synth is muted) when a recording is not bundled', () async {
    final repo = await loadTestRepo();
    final bridge = SanctumBridge();
    final s = SanctumSounds(bridge, repo.deities['ayyappa']!, manifest: AudioManifest(const {}, const {}), playerFactory: () => throw StateError('no player'));
    expect(s.recorded, isEmpty);
    bridge.send(const SanctumCommand('cue', {'cue': 'shankh'}));
    expect(s.lastPlayed, isNull);
    await s.dispose();
  });
}
