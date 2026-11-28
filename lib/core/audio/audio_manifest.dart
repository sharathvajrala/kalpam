import 'dart:convert';

import 'package:flutter/services.dart';

import '../content/models.dart';

/// The free-licensed recordings in assets/audio/manifest.json, and which of
/// their files are actually bundled in this build.
///
/// A pack points at a recording with `manifest://<track id>` (e.g.
/// `manifest://audio.free.lingashtakam`). The recording plays only when its
/// MP3 is in the bundle; otherwise the item stays on the flagged TTS
/// placeholder. Credits for every bundled track are shown in Settings.
class AudioTrack {
  const AudioTrack({required this.id, required this.title, required this.file, required this.license, required this.artist, required this.sourcePage, required this.durationSec});
  final String id, title, file, license, artist, sourcePage;
  final int durationSec;

  factory AudioTrack.fromJson(Map<String, dynamic> j) => AudioTrack(
        id: j['id'] as String,
        title: (j['title'] ?? '') as String,
        file: (j['file'] ?? '') as String,
        license: (j['license'] ?? '') as String,
        artist: (j['artist'] ?? '') as String,
        sourcePage: (j['source_page'] ?? j['source_url'] ?? '') as String,
        durationSec: (j['duration_sec'] as num?)?.toInt() ?? 0,
      );

  /// "Title - Artist - License" for the credits list.
  String get credit => '$title - $artist - $license';
}

class AudioManifest {
  AudioManifest(this.tracks, this.bundled);

  /// No manifest loaded (tests, web previews).
  static AudioManifest instance = AudioManifest(const {}, const {});

  final Map<String, AudioTrack> tracks;

  /// Asset paths present in this build.
  final Set<String> bundled;

  static Future<AudioManifest> load(AssetBundle bundle) async {
    try {
      final j = jsonDecode(await bundle.loadString('assets/audio/manifest.json')) as Map<String, dynamic>;
      final tracks = {
        for (final t in (j['tracks'] as List).cast<Map<String, dynamic>>()) t['id'] as String: AudioTrack.fromJson(t),
      };
      final assets = (await AssetManifest.loadFromAssetBundle(bundle)).listAssets().toSet();
      return instance = AudioManifest(tracks, assets);
    } catch (_) {
      return instance;
    }
  }

  static const scheme = 'manifest://';

  /// The bundled asset path for [ref], or null when no recording is here.
  String? assetFor(MediaRef ref) {
    if (ref.uri.startsWith(scheme)) {
      final t = tracks[ref.uri.substring(scheme.length)];
      if (t != null && bundled.contains(t.file)) return t.file;
      return null;
    }
    if (ref.isAsset && bundled.contains(ref.assetPath)) return ref.assetPath;
    return null;
  }

  bool has(MediaRef ref) => assetFor(ref) != null;

  /// Bundled tracks, for the credits list.
  List<AudioTrack> get bundledTracks => [for (final t in tracks.values) if (bundled.contains(t.file)) t];
}
