import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/core/chant/playlist.dart';
import 'package:kalpam/core/content/pack_repository.dart';

void main() {
  late PackRepository repo;
  setUpAll(() async => repo = await PackRepository.load((p) => File(p).readAsString()));

  test('bhajans reset: every shipped bhajan is a licensed recording', () {
    expect(repo.bhajans, isNotEmpty);
    for (final id in ['shiva', 'sai_baba', 'subrahmanya']) {
      expect(repo.deities[id]!.bhajans.where(repo.bhajans.containsKey), isNotEmpty, reason: id);
    }
    for (final b in repo.bhajans.values) {
      expect(b.audio.isPlaceholder, isFalse, reason: '${b.id} has a recording');
      expect(b.audio.uri, startsWith('manifest://'), reason: b.id);
      expect(b.licenseHolder, isNotNull, reason: '${b.id} has a licence block');
    }
  });

  test('playlist auto-advances through the set and stops at the end', () {
    final items = ['shiva_panchakshari', 'shiva_panchakshari'].map((id) => repo.bhajans[id]!).toList();
    final p = BhajanPlaylist(items);
    p.play();
    var guard = 0;
    final seen = <String>{p.current.id};
    while (!p.finished && guard++ < 10000) {
      p.advance(0.5);
      seen.add(p.current.id);
    }
    expect(seen, items.map((b) => b.id).toSet());
    expect(p.finished, isTrue);
    expect(p.playing, isFalse);
  });

  test('loop returns to the first bhajan; next and previous wrap', () {
    final items = ['shiva_panchakshari', 'shiva_panchakshari'].map((id) => repo.bhajans[id]!).toList();
    final p = BhajanPlaylist(items, loop: true)..play();
    var guard = 0;
    while (p.index == 0 && guard++ < 10000) {
      p.advance(0.5);
    }
    while (p.index == 1 && guard++ < 10000) {
      p.advance(0.5);
    }
    expect(p.index, 0);
    expect(p.playing, isTrue);
    p.previous();
    expect(p.index, 1);
    p.next();
    expect(p.index, 0);
    p.dispose();
  });
}
