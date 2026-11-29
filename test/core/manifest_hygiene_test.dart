import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Every manifest track either ships its MP3 or says why not: an alternate
/// rendition kept out of the app (`bundle: false`, founder size fix 29 Nov
/// 2026) or a Guruswamy render still on its way (`pending: true`, e.g. the
/// Archana closing). No entry silently points at a missing file.
void main() {
  test('manifest entries without a file are flagged bundle:false or pending', () {
    final j = jsonDecode(File('assets/audio/manifest.json').readAsStringSync()) as Map<String, dynamic>;
    for (final t in (j['tracks'] as List).cast<Map<String, dynamic>>()) {
      if (File(t['file'] as String).existsSync()) continue;
      expect(t['bundle'] == false || t['pending'] == true, isTrue, reason: '${t['id']} -> ${t['file']}');
    }
  });
}
