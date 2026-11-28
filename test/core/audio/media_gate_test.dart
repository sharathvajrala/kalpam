import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The NotificationGate (no pushes during a pooja) must never take down the
/// lock-screen media controls: it may only cancel *pending* scheduled
/// reminders, never every shown notification (which on Android includes
/// audio_service's media notification).
void main() {
  test('reminder port cancels pending notifications only', () {
    final src = File('lib/app/notifications/notification_scheduler.dart').readAsStringSync();
    expect(src, contains('cancelAllPendingNotifications'));
    expect(RegExp(r'_plugin\.cancelAll\(\)').hasMatch(src), isFalse);
  });
}
