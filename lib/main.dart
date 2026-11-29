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
import 'core/content/pack_repository.dart';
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
  await AudioManifest.load(rootBundle);
  final prefs = await SharedPreferences.getInstance();
  final fixed = _fixedNow.isEmpty ? null : DateTime.parse(_fixedNow);
  final state = AppState(repo: repo, prefs: prefs, clock: fixed == null ? null : () => fixed);
  // Local notifications: real scheduling on phones; web previews keep the
  // plan in memory (Settings shows it under "Coming up").
  final scheduler = NotificationScheduler(state, kIsWeb ? MemoryNotificationPort() : LocalNotificationPort())
    ..onTap = (payload) => openNotificationPayload(state, payload);
  // Background / lock-screen audio service (all app audio goes through it).
  await KalpamAudio.init().timeout(const Duration(seconds: 6), onTimeout: () {});
  // No audio plays until the devotee starts something (founder decision,
  // 29 Nov 2026: the background music bed is removed).
  runApp(KalpamApp(state: state));
  unawaited(scheduler.start());
}
