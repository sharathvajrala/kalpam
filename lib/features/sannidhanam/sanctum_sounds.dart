import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import '../../core/audio/audio_manifest.dart';
import '../../core/content/models.dart';
import '../../pooja_engine/sanctum_bridge.dart';

/// Recorded sound inside the Sannidhanam, from assets/audio/manifest.json:
/// Om as the sanctum opens, the shankh when it is blown, and the closing
/// chant (Ayyappa: Harivarasanam as the nada closes). Listens to the same
/// bridge commands the renderer gets, so it works for the Unity sanctum and
/// the stand-in alike. A sound plays only when its recording is bundled;
/// otherwise the renderer's own effect stays (bell and coconut have no
/// recording yet, see ASSETS_TODO). The music bed is not touched here: it
/// is held by the pooja session itself (NotificationGate.poojaActive).
class SanctumSounds {
  SanctumSounds(this.bridge, this.deity, {AudioManifest? manifest, this.playerFactory}) : manifest = manifest ?? AudioManifest.instance {
    _sub = bridge.commands.listen(_on);
  }

  final SanctumBridge bridge;
  final DeityPack deity;
  final AudioManifest manifest;

  /// Test seam: makes the one-shot player.
  final SfxPlayer Function()? playerFactory;

  static const om = MediaRef('manifest://audio.free.om_single');
  static const shankh = MediaRef('manifest://audio.free.shankh_conch');

  /// Closing chants per pack slot, until the packs point at the manifest.
  static const closingRecordings = {
    'placeholder://audio/ayyappa/harivarasanam': MediaRef('manifest://audio.cc.harivarasanam_sailaja'),
  };

  StreamSubscription<SanctumCommand>? _sub;
  final Map<String, SfxPlayer> _players = {};

  /// What this build can play, sent to the renderer so it mutes its own
  /// synthesised stand-in for those sounds.
  List<String> get recorded => [if (manifest.has(shankh)) 'shankh'];

  String? get closingAsset => manifest.assetFor(deity.closingAudio) ?? _mapped(deity.closingAudio);
  String? _mapped(MediaRef r) {
    final m = closingRecordings[r.uri];
    return m == null ? null : manifest.assetFor(m);
  }

  /// Last sound started (tests, captures log).
  String? lastPlayed;

  void _on(SanctumCommand c) {
    final p = c.payload;
    switch (c.type) {
      case 'loadSanctum':
        // The Guruswamy Nitya Pooja has nothing underneath its steps
        // (founder contract, 29 Nov 2026): no Om layer at the start.
        if (p['guided'] != true) _play('om', manifest.assetFor(om), volume: 0.9);
      case 'cue':
        switch (p['cue']) {
          case 'shankh':
            _play('shankh', manifest.assetFor(shankh));
          case 'playClosingAudio':
            _play('closing', closingAsset, volume: 0.85);
        }
      case 'effect':
        if (p['effect'] == 'hold:1' && p['upachara'] == 'shankh') _play('shankh', manifest.assetFor(shankh));
        if (p['effect'] == 'hold:0' && p['upachara'] == 'shankh') unawaited(_players['shankh']?.fadeOut());
      case 'closeSanctum':
        // The closing chant runs to its end; anything else stops.
        for (final e in _players.entries) {
          if (e.key != 'closing') unawaited(e.value.stop());
        }
    }
  }

  void _play(String slot, String? asset, {double volume = 1}) {
    if (asset == null) return;
    lastPlayed = asset;
    final pl = _players.putIfAbsent(slot, () => (playerFactory ?? JustAudioSfx.new)());
    unawaited(pl.playAsset(asset, volume: volume).catchError((Object e) => debugPrint('[sanctum] $asset: $e')));
  }

  Future<void> dispose() async {
    await _sub?.cancel();
    for (final p in _players.values) {
      await p.dispose();
    }
    _players.clear();
  }
}

abstract class SfxPlayer {
  Future<void> playAsset(String asset, {double volume = 1});
  Future<void> fadeOut();
  Future<void> stop();
  Future<void> dispose();
}

class JustAudioSfx implements SfxPlayer {
  final _p = AudioPlayer(handleInterruptions: false, handleAudioSessionActivation: false);
  String? _loaded;

  @override
  Future<void> playAsset(String asset, {double volume = 1}) async {
    if (_loaded != asset) {
      await _p.setAsset(asset);
      _loaded = asset;
    }
    await _p.setVolume(volume);
    await _p.seek(Duration.zero);
    unawaited(_p.play());
  }

  @override
  Future<void> fadeOut() async {
    for (var v = _p.volume; v > 0.05; v -= 0.15) {
      await _p.setVolume(v);
      await Future<void>.delayed(const Duration(milliseconds: 60));
    }
    await _p.pause();
  }

  @override
  Future<void> stop() => _p.stop();

  @override
  Future<void> dispose() => _p.dispose();
}
