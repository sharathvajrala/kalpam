// Build-21 audit R1 / brief item 4: the Hanuman Chalisa ships its full
// verified text (86 lines, roman + Telugu) and the highlight follows the
// singer from Puppy's measured cues, not the syllable estimate.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/core/audio/audio_program.dart';
import 'package:kalpam/core/chant/chant_engine.dart';
import 'package:kalpam/core/content/models.dart';
import 'package:kalpam/core/content/pack_repository.dart';

import 'audio/fakes.dart';

void main() {
  late PackRepository repo;
  late Map<String, dynamic> cues;
  setUpAll(() async {
    repo = await PackRepository.load((p) => File(p).readAsString());
    cues = jsonDecode(File('content/lyrics/hanuman_chalisa.cues.json').readAsStringSync()) as Map<String, dynamic>;
  });

  /// The line the singer is on at [s] seconds, straight from the cue file.
  int singerAt(double s) {
    final lines = (cues['lines'] as Map<String, dynamic>);
    var at = 0;
    for (var i = 1; i <= lines.length; i++) {
      if ((lines['L$i']['tSung'] as num) <= s) at = i - 1;
    }
    return at;
  }

  test('the pack is the full verified text: 86 lines, complete, Telugu + roman, every line cued', () {
    final st = repo.stotras['hanuman_chalisa']!;
    expect(st.complete, isTrue, reason: 'no Sample chip any more');
    expect(st.lines.length, 86);
    expect(st.lines.every((l) => l.tSung != null), isTrue);
    expect(st.lines[84].translit, 'Pavanatanaya sankata harana mangala murati rupa');
    expect(st.lines[84].script, 'పవనతనయ సంకట హరన మంగల మూరతి రూప');
    expect(st.lines.first.meaning.of('en'), isNotEmpty, reason: 'the sample meanings stay on their lines');
    expect(st.songLyrics!.verses.length, 43, reason: '2 dohas + 40 chaupais + closing doha');
    expect(st.songLyrics!.cues!.length, 43);
    expect(st.songLyrics!.versesFor('te').first.first, startsWith('శ్రీగురు'));
  });

  Future<int> lineAt(List<TextLine> lines, double seconds) async {
    final track = FakeTrack(const Duration(milliseconds: 377250));
    final p = ChantProgram(
      id: 'stotra:hanuman_chalisa#0',
      engine: ChantEngine(lines: lines),
      title: 'Hanuman Chalisa',
      artist: 'Hanuman',
      lang: 'te',
      recordingAsset: 'assets/audio/hanuman-chalisa.mp3',
      player: () => track,
      tick: const Duration(milliseconds: 5),
    );
    await p.play();
    track.skipAhead(Duration(milliseconds: (seconds * 1000).round()));
    await Future<void>.delayed(const Duration(milliseconds: 40));
    final i = p.engine.lineIndex;
    await p.stop();
    p.dispose();
    return i;
  }

  for (final mark in [60.0, 180.0, 300.0]) {
    test('highlight within one line of the singer at ${mark.toInt()} s', () async {
      final st = repo.stotras['hanuman_chalisa']!;
      final singer = singerAt(mark);
      final shown = await lineAt(st.lines, mark);
      // The same 86 lines with the cues stripped: the old syllable estimate.
      final guessed = await lineAt([for (final l in st.lines) TextLine(id: l.id, script: l.script, translit: l.translit, meaning: l.meaning)], mark);
      // ignore: avoid_print
      print('KALPAM_PROOF chalisa ${mark.toInt()} s: singer L${singer + 1}, highlight L${shown + 1} (cues); old estimate would show L${guessed + 1}');
      expect((shown - singer).abs(), lessThanOrEqualTo(1));
    });
  }

  test('SongLyrics.verseAt follows the measured cues (Bhajans player)', () {
    final sl = repo.stotras['hanuman_chalisa']!.songLyrics!;
    expect(sl.verseAt(const Duration(seconds: 50), const Duration(seconds: 377)), 2, reason: 'first chaupai starts at 49.9 s');
    expect(sl.verseAt(const Duration(seconds: 49), const Duration(seconds: 377)), 1);
  });

  test('Harivarasanam: one verified text in BOTH players, Telugu variant ingested, paced by verse', () {
    final st = repo.stotras['harivarasanam']!;
    expect(st.complete, isTrue);
    expect(st.lines.length, 34, reason: '8 verses × 4 + 2 closing lines');
    expect(st.lines.first.translit, 'harivarāsanaṃ viśvamohanaṃ');
    expect(st.lines.first.script, 'హరివరాసనం విశ్వమోహనం');
    expect(st.lines.every((l) => l.verse != null), isTrue);
    final flat = st.songLyrics!.verses.expand((v) => v).toList();
    expect([for (final l in st.lines) l.translit], flat, reason: 'Grantham and Bhajans show the same text');
    expect(st.songLyrics!.versesFor('te').first.first, 'హరివరాసనం విశ్వమోహనం');
    expect(st.songLyrics!.versesFor('en').first.first, 'harivarāsanaṃ viśvamohanaṃ');
  });
}
