import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/app_state.dart';
import 'app/notifications/notification_routes.dart';
import 'app/notifications/notification_scheduler.dart';
import 'core/audio/audio_manifest.dart';
import 'core/audio/kalpam_audio.dart';
import 'core/audio/music_bed.dart';
import 'core/content/pack_repository.dart';
import 'pooja_engine/pooja_session.dart';
import 'features/sannidhanam/pooja_screen.dart';

/// Optional fixed date for demos / screenshots:
/// `flutter run --dart-define=KALPAM_NOW=2026-12-20T07:30:00+05:30`
const _fixedNow = String.fromEnvironment('KALPAM_NOW');

/// Demo recordings only: speeds up Watch Mode (`--dart-define=KALPAM_DEMO_SPEED=6`).
const _demoSpeed = int.fromEnvironment('KALPAM_DEMO_SPEED', defaultValue: 1);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  PoojaScreen.debugTimeScale = 1 / _demoSpeed;
  final repo = await PackRepository.load(rootBundle.loadString);
  // Free-licensed recordings bundled in this build (assets/audio/manifest.json).
  final manifest = await AudioManifest.load(rootBundle);
  if (manifest.bundled.contains(MusicBed.assets[BedTrack.om])) MusicBed.instance.available.add(BedTrack.om);
  final prefs = await SharedPreferences.getInstance();
  final fixed = _fixedNow.isEmpty ? null : DateTime.parse(_fixedNow);
  final state = AppState(repo: repo, prefs: prefs, clock: fixed == null ? null : () => fixed);
  // Local notifications: real scheduling on phones; web previews keep the
  // plan in memory (Settings shows it under "Coming up").
  final scheduler = NotificationScheduler(state, kIsWeb ? MemoryNotificationPort() : LocalNotificationPort())
    ..onTap = (payload) => openNotificationPayload(state, payload);
  // Background / lock-screen audio service (all app audio goes through it).
  await KalpamAudio.init().timeout(const Duration(seconds: 6), onTimeout: () {});
  // The Sannidhanam is a guided ritual too: the music bed plays under it
  // while a pooja is active (and keeps the audio session alive if locked).
  final poojaBed = Object();
  NotificationGate.poojaActive.addListener(() => NotificationGate.poojaActive.value
      ? MusicBed.instance.hold(poojaBed)
      : MusicBed.instance.release(poojaBed));
  runApp(KalpamApp(state: state));
  unawaited(scheduler.start());
}
