// WS4 (founder amendment, 2 Dec 2026): the Ayyappa Saranam pack ships the
// full verified 108 calls (no 12-line sample), sung by Guruswamy's own
// render, and the Grantham highlight follows the chant from Puppy's
// measured cues — the Hanuman Chalisa package pattern.
//
// Build 1.0.3 (founder ruling, 6 Dec 2026): the spoken Sharanu Ghosha
// version is REMOVED — the song version is the pack's only recording and
// its primary. The pack lines' tSung now carry the SONG's measurements
// (tSung is defined as the primary recording's cues), matching the
// alternateCues the player resolves for the song ref.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/core/audio/audio_manifest.dart';
import 'package:kalpam/core/audio/audio_program.dart';
import 'package:kalpam/core/chant/chant_engine.dart';
import 'package:kalpam/core/content/models.dart';
import 'package:kalpam/core/content/pack_repository.dart';

import 'audio/fakes.dart';

void main() {
  late PackRepository repo;
  late Map<String, dynamic> songCues;
  late Map<String, AudioTrack> tracks;
  setUpAll(() async {
    repo = await PackRepository.load((p) => File(p).readAsString());
    songCues = jsonDecode(File('content/lyrics/ayyappa_saranam_108_song.cues.json').readAsStringSync()) as Map<String, dynamic>;
    final m = jsonDecode(File('assets/audio/manifest.json').readAsStringSync()) as Map<String, dynamic>;
    tracks = {for (final t in (m['tracks'] as List).cast<Map<String, dynamic>>()) t['id'] as String: AudioTrack.fromJson(t)};
  });

  /// The line the song is on at [s] seconds, straight from its cue file.
  int singerAt(double s) {
    final lines = (songCues['lines'] as Map<String, dynamic>);
    var at = 0;
    for (var i = 1; i <= lines.length; i++) {
      if ((lines['l$i']['tSung'] as num) <= s) at = i - 1;
    }
    return at;
  }

  test('the pack is the full verified text: 108 lines, complete, every line cued to the song version', () {
    final st = repo.stotras['ayyappa_saranam_108']!;
    expect(st.complete, isTrue, reason: 'no Sample chip any more');
    expect(st.lines.length, 108);
    expect(st.lines.every((l) => l.tSung != null), isTrue);
    expect(st.sung.uri, 'manifest://audio.gs.ayyappa.saranam_108_song', reason: 'build 1.0.3: the song is the primary (and only) recording');
    expect(st.shortSung.uri, 'manifest://audio.gs.ayyappa.archana_16', reason: 'the short Archana slot is unchanged');
    expect(st.lines.first.script, 'స్వామియే శరణం అయ్యప్ప');
    expect(st.lines.first.translit, 'Swamiye saranam Ayyappa');
    // The 12 shipped sample lines keep their exact wording at their
    // verified positions in the full list.
    expect(st.lines[5].translit, 'Annadana prabhuve saranam Ayyappa');
    expect(st.lines[12].translit, 'Kannimoola Ganapathi bhagavane saranam Ayyappa');
    expect(st.lines[102].translit, 'Pathinettampadiye saranam Ayyappa');
    // The closing line carries no refrain, as the source prints it.
    expect(st.lines[107].translit, 'Om Shri Hariharasutan anandachittan Ayyan Ayyappa');
    // Pack cues are the SONG cue file's measurements, in milliseconds
    // (the song is the primary recording since build 1.0.3).
    final fileLines = (songCues['lines'] as Map<String, dynamic>);
    for (var i = 0; i < 108; i++) {
      expect(st.lines[i].tSung!.$1, ((fileLines['l${i + 1}']['tSung'] as num) * 1000).round(), reason: 'l${i + 1} start');
      expect(st.lines[i].tSung!.$2, ((fileLines['l${i + 1}']['tEnd'] as num) * 1000).round(), reason: 'l${i + 1} end');
    }
  });

  Future<int> lineAt(List<TextLine> lines, double seconds) async {
    final track = FakeTrack(const Duration(milliseconds: 359760));
    final p = ChantProgram(
      id: 'stotra:ayyappa_saranam_108#0',
      engine: ChantEngine(lines: lines),
      title: 'Ayyappa 108 Saranams',
      artist: 'Ayyappa',
      lang: 'te',
      recordingAsset: 'assets/audio/guruswamy/ayyappa-saranam-108-songversion.mp3',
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
    test('highlight within one line of the song at ${mark.toInt()} s', () async {
      final st = repo.stotras['ayyappa_saranam_108']!;
      final singer = singerAt(mark);
      final shown = await lineAt(st.lines, mark);
      // ignore: avoid_print
      print('KALPAM_PROOF saranam ${mark.toInt()} s: song line ${singer + 1}, highlight line ${shown + 1} (cues)');
      expect((shown - singer).abs(), lessThanOrEqualTo(1));
    });
  }

  // The song version (founder-approved, 2 Dec 2026): the same 108 calls in
  // the same Guruswamy voice at a song's pace. Since build 1.0.3 it is the
  // pack's ONLY recording (founder ruling, 6 Dec 2026: "remove the
  // guruswamy version, just keep song version").
  const songRef = 'manifest://audio.gs.ayyappa.saranam_108_song';

  test('the song is the only listening option: the spoken ghosha is gone from pack, manifest and bundle', () {
    final st = repo.stotras['ayyappa_saranam_108']!;
    expect(st.sung.uri, songRef, reason: 'the song is the primary');
    expect(st.alternates, isEmpty, reason: 'no second rendition is offered');
    expect(tracks.containsKey('audio.gs.ayyappa.saranam_108'), isFalse, reason: 'the ghosha track leaves the manifest');
    expect(File('assets/audio/guruswamy/ayyappa-saranam-108-guruswamy.mp3').existsSync(), isFalse, reason: 'the ghosha MP3 leaves the bundle');
    final song = tracks['audio.gs.ayyappa.saranam_108_song']!;
    expect(File(song.file).existsSync(), isTrue, reason: song.file);
    expect(song.durationSec, 359, reason: 'the manifest stores whole seconds (359.76)');
    // The rendition chip in the player labels it from the manifest artist.
    expect(song.artist, startsWith('Song version'));
  });

  test('the song version carries its own 108 cues, matching its cue file', () {
    final st = repo.stotras['ayyappa_saranam_108']!;
    final own = st.alternateCues[songRef]!;
    expect(own.length, 108);
    final fileLines = (songCues['lines'] as Map<String, dynamic>);
    for (var i = 0; i < 108; i++) {
      expect(own[i].$1, ((fileLines['l${i + 1}']['tSung'] as num) * 1000).round(), reason: 'l${i + 1} start');
      expect(own[i].$2, ((fileLines['l${i + 1}']['tEnd'] as num) * 1000).round(), reason: 'l${i + 1} end');
    }
    // Its own pace, not the chant's: the last line ends near 357.6 s,
    // far past the chant's 208.95 s.
    expect(own.last.$2, greaterThan(350000));
  });

  int songSingerAt(double s) {
    final lines = (songCues['lines'] as Map<String, dynamic>);
    var at = 0;
    for (var i = 1; i <= lines.length; i++) {
      if ((lines['l$i']['tSung'] as num) <= s) at = i - 1;
    }
    return at;
  }

  Future<int> songLineAt(double seconds) async {
    final st = repo.stotras['ayyappa_saranam_108']!;
    final track = FakeTrack(const Duration(milliseconds: 359760));
    final p = ChantProgram(
      id: 'stotra:ayyappa_saranam_108#1',
      engine: ChantEngine(lines: st.lines),
      title: 'Ayyappa 108 Saranams',
      artist: 'Ayyappa',
      lang: 'te',
      recordingAsset: 'assets/audio/guruswamy/ayyappa-saranam-108-songversion.mp3',
      lineCues: st.alternateCues[songRef],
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
    test('song version highlight within one line at ${mark.toInt()} s', () async {
      final singer = songSingerAt(mark);
      final shown = await songLineAt(mark);
      // ignore: avoid_print
      print('KALPAM_PROOF saranam song ${mark.toInt()} s: song line ${singer + 1}, highlight line ${shown + 1} (own cues)');
      expect((shown - singer).abs(), lessThanOrEqualTo(1));
    });
  }
}
