import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/core/audio/voice_select.dart';

void main() {
  group('iOS', () {
    final voices = [
      {'name': 'Rishi', 'locale': 'en-IN', 'gender': 'male', 'quality': 'default'},
      {'name': 'Isha', 'locale': 'en-IN', 'gender': 'female', 'quality': 'enhanced'},
      {'name': 'Veena', 'locale': 'en-IN', 'gender': 'female', 'quality': 'default'},
      {'name': 'Samantha', 'locale': 'en-US', 'gender': 'female', 'quality': 'enhanced'},
      {'name': 'Lekha', 'locale': 'hi-IN', 'gender': 'female', 'quality': 'default'},
    ];

    test('English UI picks the best female en-IN voice', () {
      final c = selectVoice(voices, uiLang: 'en', ios: true);
      expect(c.name, 'Isha');
      expect(c.locale, 'en-IN');
      expect(c.speaksTelugu, isFalse);
    });

    test('Telugu UI without a te-IN voice falls back to en-IN reading transliteration', () {
      final c = selectVoice(voices, uiLang: 'te', ios: true);
      expect(c.locale, 'en-IN');
      expect(c.speaksTelugu, isFalse);
      expect(c.reason, contains('no te-IN voice'));
    });

    test('Telugu UI uses a te-IN voice when installed', () {
      final c = selectVoice([...voices, {'name': 'Telugu Voice', 'locale': 'te-IN', 'gender': 'female', 'quality': 'default'}], uiLang: 'te', ios: true);
      expect(c.locale, 'te-IN');
      expect(c.speaksTelugu, isTrue);
    });

    test('never picks a non-Indian English voice', () {
      final c = selectVoice([voices[3]], uiLang: 'en', ios: true);
      expect(c.voice, isNull);
      expect(c.reason, contains('system default'));
    });
  });

  group('Android (Google TTS)', () {
    final voices = [
      {'name': 'en-in-x-end-local', 'locale': 'en-IN', 'quality': 'high', 'network_required': '0', 'features': ''},
      {'name': 'en-in-x-ena-network', 'locale': 'en-IN', 'quality': 'high', 'network_required': '1', 'features': ''},
      {'name': 'en-in-x-ena-local', 'locale': 'en-IN', 'quality': 'high', 'network_required': '0', 'features': ''},
      {'name': 'te-in-x-tem-network', 'locale': 'te-IN', 'quality': 'high', 'network_required': '1', 'features': ''},
      {'name': 'te-in-x-tem-local', 'locale': 'te-IN', 'quality': 'high', 'network_required': '0', 'features': 'notInstalled'},
    ];

    test('English UI picks the female en-IN voice, offline first', () {
      expect(selectVoice(voices, uiLang: 'en', ios: false).name, 'en-in-x-ena-local');
    });

    test('Telugu UI picks an installed te-IN voice (skips not-installed)', () {
      final c = selectVoice(voices, uiLang: 'te', ios: false);
      expect(c.name, 'te-in-x-tem-network');
      expect(c.speaksTelugu, isTrue);
    });

    test('fresh engine (every voice not installed): still an Indian voice, network first', () {
      final fresh = [
        {'name': 'te-in-x-tef-local', 'locale': 'te-IN', 'network_required': '0', 'features': 'notInstalled'},
        {'name': 'te-in-x-tem-network', 'locale': 'te-IN', 'network_required': '1', 'features': 'notInstalled'},
      ];
      final c = selectVoice(fresh, uiLang: 'te', ios: false);
      expect(c.locale, 'te-IN');
      expect(c.name, 'te-in-x-tem-network');
    });

    test('nothing Indian installed: system default, never Telugu script', () {
      final c = selectVoice([{'name': 'en-us-x-sfg-local', 'locale': 'en-US'}], uiLang: 'te', ios: false);
      expect(c.voice, isNull);
      expect(c.speaksTelugu, isFalse);
    });
  });

  test('delivery is slow, low and breathes', () {
    expect(Delivery.rate, inInclusiveRange(0.42, 0.45));
    expect(Delivery.pitch, 0.9);
    expect(Delivery.linePause.inMilliseconds, greaterThan(400));
  });
}
