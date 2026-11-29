import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/core/audio/kalpam_audio.dart';
import 'package:kalpam/core/audio/sequence_program.dart';

import 'fakes.dart';

class _Voice implements Interruptible {
  bool on = true;
  final log = <String>[];
  @override
  bool get playingNow => on;
  @override
  Future<void> pauseForInterruption() async {
    on = false;
    log.add('pause');
  }

  @override
  Future<void> resumeAfterInterruption() async {
    on = true;
    log.add('resume');
  }

  double volume = 1;
  @override
  Future<void> setVolume(double v) async {
    volume = v;
    log.add('volume $v');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<(SequenceProgram, FakeSequence)> playing() async {
    final f = FakeSequence();
    final p = SequenceProgram(
      id: 'ritual:test',
      segments: const [
        Segment(id: 'a', title: 'a', asset: 'a.mp3'),
        Segment(id: 'b', title: 'b', asset: 'b.mp3'),
      ],
      title: 't',
      artist: 'x',
      player: () => f,
    );
    await KalpamAudio.instance.attach(p);
    await KalpamAudio.instance.play();
    return (p, f);
  }

  test('a call pauses the ritual and it resumes by itself when the call ends, even with no resume hint', () async {
    final (p, f) = await playing();
    KalpamAudio.instance.onInterruption(begin: true, type: 'pause');
    await Future<void>.delayed(Duration.zero);
    expect(p.playing, isFalse);
    expect(f.playingNow, isFalse);
    expect(KalpamAudio.instance.interrupted, isTrue);
    // The call ends; the system gives no "should resume" hint.
    KalpamAudio.instance.onInterruption(begin: false, type: 'unknown');
    await Future<void>.delayed(const Duration(milliseconds: 800));
    expect(p.playing, isTrue, reason: 'no tap, no Resume button');
    expect(f.playingNow, isTrue);
    expect(KalpamAudio.interruptLog.last, contains('RESUMED automatically'));
    await KalpamAudio.instance.detach(p);
  });

  test('a notification ping only dips the volume and never pauses, even if its end never arrives', () async {
    final (p, f) = await playing();
    final v = _Voice();
    KalpamAudio.interruptibles.add(v);
    KalpamAudio.instance.onInterruption(begin: true, type: 'duck');
    await Future<void>.delayed(Duration.zero);
    expect(p.playing, isTrue, reason: 'a ping never pauses');
    expect(f.playingNow, isTrue);
    expect(f.volume, KalpamAudio.duckVolume);
    expect(v.volume, KalpamAudio.duckVolume, reason: 'the pooja voice dips too');
    expect(v.log, isNot(contains('pause')));
    await Future<void>.delayed(const Duration(milliseconds: 4300));
    expect(f.volume, 1.0, reason: 'never left dipped');
    expect(v.volume, 1.0);
    expect(KalpamAudio.interruptLog.last, contains('volume back to 1.0'));
    KalpamAudio.interruptibles.remove(v);
    await KalpamAudio.instance.detach(p);
  });

  test('a ping with its end signal: dip, then full volume', () async {
    final (p, f) = await playing();
    KalpamAudio.instance.onInterruption(begin: true, type: 'duck');
    expect(f.volume, KalpamAudio.duckVolume);
    KalpamAudio.instance.onInterruption(begin: false, type: 'duck');
    expect(f.volume, 1.0);
    expect(p.playing, isTrue);
    await KalpamAudio.instance.detach(p);
  });

  test('the pooja voice holds for a call and carries on after it', () async {
    final v = _Voice();
    KalpamAudio.interruptibles.add(v);
    KalpamAudio.instance.onInterruption(begin: true, type: 'pause');
    expect(v.on, isFalse);
    KalpamAudio.instance.onInterruption(begin: false, type: 'pause');
    await Future<void>.delayed(const Duration(milliseconds: 800));
    expect(v.log, ['pause', 'resume']);
    KalpamAudio.interruptibles.remove(v);
  });
}
