import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/core/content/pack_repository.dart';

/// Bhajan verification, 30 Nov 2026 (audits/BHAJAN-VERIFICATION-2026-11-30.md).
void main() {
  late PackRepository repo;
  setUpAll(() async => repo = await PackRepository.load((p) => File(p).readAsString()));

  Map<String, dynamic> pack(String rel) => jsonDecode(File('assets/packs/$rel').readAsStringSync()) as Map<String, dynamic>;
  int lineCount(String id) => File('content/lyrics/$id.md').readAsLinesSync().where((l) => RegExp(r'^L\d+\. ').hasMatch(l)).length;

  test('1. Guru Stotram and Sai Baba Chalisa: verified script, one measured cue per line', () {
    for (final (id, lines, lang) in [('guru_stotram', 28, 'sa'), ('sai_baba_chalisa', 87, 'te')]) {
      final j = pack('bhajans/$id.json');
      expect(lineCount(id), lines, reason: id);
      expect(j['lyricsVerified'], isTrue, reason: id);
      expect(j['language'], lang, reason: id);
      final sl = j['songLyrics'] as Map;
      expect((sl['verses'] as List).length, lines, reason: '$id: one unit per line');
      expect((sl['teVerses'] as List).length, lines, reason: '$id: Telugu script, same split');
      expect((sl['cues'] as List).length, lines, reason: '$id: cue count == line count');
      final cues = (sl['cues'] as List).cast<int>();
      for (var i = 1; i < cues.length; i++) {
        expect(cues[i], greaterThanOrEqualTo(cues[i - 1]), reason: '$id cue $i in order');
      }
      final b = repo.bhajans[id]!;
      expect(b.lyricsVerified, isTrue);
      expect(b.songLyrics!.cues, hasLength(lines), reason: 'the app keeps the cues');
      expect(b.songLyrics!.versesFor('te').first.first, isNot(b.songLyrics!.verses.first.first), reason: 'Telugu script in the Telugu app');
    }
    expect(repo.bhajans['guru_stotram']!.songLyrics!.verses.first.first, 'akhaṇḍamaṇḍalākāraṃ vyāptaṃ yena carācaram');
  });

  test('2. Lakshmi Aarti: Hindi, title unchanged, no script yet', () {
    final b = repo.bhajans['lakshmi_aarti']!;
    expect(b.language, 'hi');
    expect(b.title.of('en'), 'Lakshmi Aarti');
    expect(b.lyricsVerified, isFalse);
    expect(b.songLyrics, isNull);
    expect(b.lyrics, isEmpty);
  });

  test('3. sai_telugu_songs and shiva_panchakshari are out of Bhajans', () {
    final idx = pack('index.json');
    final paths = [for (final p in idx['packs'] as List) (p as Map)['path'] as String];
    for (final gone in ['sai_telugu_songs', 'shiva_panchakshari']) {
      expect(repo.bhajans.containsKey(gone), isFalse, reason: gone);
      expect(paths, isNot(contains('bhajans/$gone.json')), reason: gone);
      for (final d in repo.deities.values) {
        expect(d.bhajans, isNot(contains(gone)), reason: '${d.id} lists $gone');
        expect(d.rituals.afterArchana, isNot(contains(gone)), reason: '${d.id} ritual plays $gone');
      }
    }
    expect(repo.bhajans.keys.toSet(), {'guru_stotram', 'sai_saranam', 'sai_baba_chalisa', 'lakshmi_aarti', 'subrahmanya_ahvanam'});
  });

  test('4. Subrahmanya Ahvanam: a chant, the single name in its three sung blocks', () {
    final b = repo.bhajans['subrahmanya_ahvanam']!;
    expect(b.isChant, isTrue);
    expect(b.songLyrics!.verses, [
      ['Subrahmanyam'],
      ['Subrahmanyam'],
      ['Subrahmanyam'],
    ]);
    expect(b.songLyrics!.cues, [0, 43000, 76000]);
    expect(pack('bhajans/subrahmanya_ahvanam.json')['chantBlocks'], [
      [0, 28000],
      [43000, 58000],
      [76000, 97000],
    ]);
    expect(b.songLyrics!.verseAt(const Duration(seconds: 50), const Duration(seconds: 97)), 1);
  });

  test('5. Grantham Harivarasanam: the full verified text, no timings', () {
    final s = repo.stotras['harivarasanam']!;
    expect(s.complete, isTrue);
    expect(s.lines.length, greaterThan(5));
    expect(s.lines.first.translit, 'harivarāsanaṃ viśvamohanaṃ');
    expect(s.lines.where((l) => l.translit == 'Harivarasanam vishwamohanam'), isEmpty, reason: 'the 5-line sample is gone');
    expect(s.lines.where((l) => l.tSung != null), isEmpty, reason: 'no highlight timings until the listening check');
    expect(s.songLyrics!.cues, isNull);
    expect(File('content/lyrics/harivarasanam.cues.json').existsSync(), isFalse);
  });
}
