import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/core/audio/music_bed.dart';

import 'fakes.dart';

void main() {
  late FakeBedPlayer player;
  MusicBed bed() => MusicBed(
        playerFactory: () => player = FakeBedPlayer(),
        fadeIn: const Duration(milliseconds: 100),
        fadeOut: const Duration(milliseconds: 100),
      );

  test('fades in to ~18% under the voice, loops the drone, fades out on release', () async {
    final b = bed();
    expect(b.volume, inInclusiveRange(0.15, 0.20));
    await b.hold('chant');
    expect(player.loaded, 'assets/audio/bed/tanpura-drone.wav');
    expect(player.playing, isTrue);
    expect(b.level, lessThan(0.05), reason: 'starts quiet');
    await until(() => b.level == b.volume);
    await b.release('chant');
    await until(() => !player.playing);
    expect(b.level, 0);
  });

  test('stays up while any owner holds it', () async {
    final b = bed();
    await b.hold('ritual');
    await b.hold('archana');
    await b.release('archana');
    expect(b.running, isTrue);
    await b.release('ritual');
    expect(b.running, isFalse);
  });

  test('switched off: keeps running silently (iOS keeps the session alive)', () async {
    final b = bed()..configure(enabled: false);
    await b.hold('chant');
    expect(player.playing, isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(player.volume, 0);
  });

  test('lock-screen pause suspends, play resumes', () async {
    final b = bed();
    await b.hold('ritual');
    await b.suspend();
    await until(() => !player.playing);
    await b.resume();
    expect(player.playing, isTrue);
  });

  test('volume changes apply live and are clamped', () async {
    final b = bed();
    await b.hold('x');
    b.configure(volume: 0.9);
    expect(b.volume, MusicBed.maxVolume);
    await until(() => (player.volume - MusicBed.maxVolume).abs() < 1e-9);
  });

  test('Om chanting is chosen only when its file is bundled', () {
    final b = bed()..configure(track: BedTrack.om);
    expect(b.track, BedTrack.drone);
    b.available.add(BedTrack.om);
    b.configure(track: BedTrack.om);
    expect(b.track, BedTrack.om);
  });
}
