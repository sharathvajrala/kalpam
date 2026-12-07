// Font coverage guard for the F5 subsets (bundle audit 2026-12-05).
//
// The three bundled fonts are subset to the scripts the app actually
// renders (Latin + Telugu + punctuation), keeping the FULL Latin ranges so
// remote text (the Events feed) can never tofu. This test proves the
// subsets — and any future re-subset — still cover:
//   1. every codepoint the ORIGINAL fonts offered inside the kept zones
//      (the baked-in range lists below, generated from the originals), and
//   2. every codepoint the app's shipped text actually uses (scanned live
//      from the ARBs, the audio manifest and every content pack), in the
//      fonts responsible for that script: Telugu in both Noto fonts, the
//      Devanagari danda pair in both Noto fonts, Latin (incl. the IAST
//      dot-below letters) in Cormorant Garamond.
// Tamil/Malayalam strings inside some packs are NOT asserted: no bundled
// font has ever covered them — they render through the platform fallback,
// exactly as before subsetting.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

/// Parses a TTF cmap (format 4 or 12 subtable) into the set of codepoints
/// mapped to a non-zero glyph.
Set<int> fontCoverage(Uint8List bytes) {
  final data = ByteData.sublistView(bytes);
  final numTables = data.getUint16(4);
  var cmapOffset = -1;
  for (var i = 0; i < numTables; i++) {
    final rec = 12 + i * 16;
    final tag = String.fromCharCodes(bytes.sublist(rec, rec + 4));
    if (tag == 'cmap') cmapOffset = data.getUint32(rec + 8);
  }
  if (cmapOffset < 0) fail('no cmap table');
  final numSub = data.getUint16(cmapOffset + 2);
  var fmt12 = -1, fmt4 = -1;
  for (var i = 0; i < numSub; i++) {
    final rec = cmapOffset + 4 + i * 8;
    final offset = data.getUint32(rec + 4);
    if (offset == 0) continue;
    final format = data.getUint16(cmapOffset + offset);
    if (format == 12 && fmt12 < 0) fmt12 = cmapOffset + offset;
    if (format == 4 && fmt4 < 0) fmt4 = cmapOffset + offset;
  }
  final covered = <int>{};
  if (fmt12 >= 0) {
    final nGroups = data.getUint32(fmt12 + 12);
    for (var g = 0; g < nGroups; g++) {
      final rec = fmt12 + 16 + g * 12;
      final start = data.getUint32(rec);
      final end = data.getUint32(rec + 4);
      final glyph = data.getUint32(rec + 8);
      for (var cp = start; cp <= end; cp++) {
        if (glyph + (cp - start) != 0) covered.add(cp);
      }
    }
    return covered;
  }
  if (fmt4 >= 0) {
    final segCount = data.getUint16(fmt4 + 6) ~/ 2;
    final endBase = fmt4 + 14;
    final startBase = endBase + 2 * segCount + 2;
    final deltaBase = startBase + 2 * segCount;
    final rangeBase = deltaBase + 2 * segCount;
    for (var s = 0; s < segCount; s++) {
      final end = data.getUint16(endBase + 2 * s);
      final start = data.getUint16(startBase + 2 * s);
      final delta = data.getInt16(deltaBase + 2 * s);
      final rangeOff = data.getUint16(rangeBase + 2 * s);
      for (var cp = start; cp <= end && cp < 0xFFFF; cp++) {
        int glyph;
        if (rangeOff == 0) {
          glyph = (cp + delta) % 65536;
        } else {
          final gIndexPos = rangeBase + 2 * s + rangeOff + 2 * (cp - start);
          final g = data.getUint16(gIndexPos);
          glyph = g == 0 ? 0 : (g + delta) % 65536;
        }
        if (glyph != 0) covered.add(cp);
      }
    }
    return covered;
  }
  fail('no format 4/12 cmap subtable');
}

/// "0020-007E,00A0" style range list -> the codepoint set.
Set<int> parseRanges(String spec) {
  final out = <int>{};
  for (final part in spec.split(',')) {
    final p = part.trim();
    if (p.isEmpty) continue;
    if (p.contains('-')) {
      final ab = p.split('-');
      final a = int.parse(ab[0], radix: 16), b = int.parse(ab[1], radix: 16);
      for (var cp = a; cp <= b; cp++) {
        out.add(cp);
      }
    } else {
      out.add(int.parse(p, radix: 16));
    }
  }
  return out;
}

// Codepoints the ORIGINAL fonts covered inside the zones the subsets keep
// (full Latin + punctuation for future/remote text; the full Telugu block;
// Vedic/danda marks the mantras use). Generated from the original files.
const _cormorantRequired =
    '0020-007E,00A0-00B4,00B6-017F,018F,0192,0197,01A0-01A1,01AF-01B0,'
    '01CD-01DC,01E2-01E3,01E6-01EB,01F8-021B,0232-0233,0237,0244,'
    '1E0C-1E0F,1E20-1E21,1E24-1E25,1E2A-1E2B,1E30-1E31,1E36-1E3B,'
    '1E3E-1E4B,1E5A-1E63,1E6C-1E6F,1E80-1E85,1E8E-1E8F,1E92-1E93,1E97,'
    '1E9E,1EA0-1EF9,2000-200D,2010-2015,2018-201A,201C-201E,2020-2022,'
    '2026-2029,202F-2030,2032-2033,2039-203A,2042-2044,205F-2060,2063,'
    '20A1,20A4,20A6-20A7,20AA-20AC,20AE,20B1-20B2,20B4-20B5,20B8-20BA,20BD';
const _notoRequired =
    '0020-007E,00A0-00A3,00A5,00A7-00AB,00AD-00B0,00B4,00B6-00B8,00BA-00BB,'
    '00BF-0107,010A-0113,0116-011B,011E-0123,0126-0127,012A-012B,012E-0131,'
    '0136-0137,0139-013E,0141-0148,014A-014D,0150-015B,015E-0161,0164-0165,'
    '016A-017E,0218-021B,0237,0300-0304,0306-0308,030A-030C,0312,0326-0328,'
    '0951-0952,0964-0965,0C00-0C0C,0C0E-0C10,0C12-0C28,0C2A-0C39,0C3C-0C44,'
    '0C46-0C48,0C4A-0C4D,0C55-0C56,0C58-0C5A,0C5D,0C60-0C63,0C66-0C6F,'
    '0C77-0C7F,1CDA,1CF2,1E80-1E85,1E9E,1EF2-1EF3,200B-200D,2010,2013-2014,'
    '2018-201A,201C-201E,2022,2026,2039-203A,20AC,20B9,25CC';

Set<int> usedCodepoints() {
  final used = <int>{};
  void walk(Object? o) {
    if (o is String) {
      used.addAll(o.runes);
    } else if (o is Map) {
      o.values.forEach(walk);
    } else if (o is List) {
      o.forEach(walk);
    }
  }

  final files = <File>[
    File('lib/l10n/app_en.arb'),
    File('lib/l10n/app_te.arb'),
    File('assets/audio/manifest.json'),
    ...Directory('assets/packs')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.json')),
  ];
  for (final f in files) {
    walk(jsonDecode(f.readAsStringSync()));
  }
  return used;
}

String hexes(Iterable<int> cps) =>
    cps.map((c) => 'U+${c.toRadixString(16).toUpperCase().padLeft(4, '0')}').join(', ');

void main() {
  final cormorant = fontCoverage(File('assets/fonts/CormorantGaramond.ttf').readAsBytesSync());
  final notoSans = fontCoverage(File('assets/fonts/NotoSansTelugu.ttf').readAsBytesSync());
  final notoSerif = fontCoverage(File('assets/fonts/NotoSerifTelugu.ttf').readAsBytesSync());
  final used = usedCodepoints();

  test('bundled fonts parse and carry real cmaps', () {
    expect(cormorant.length, greaterThan(400));
    expect(notoSans.length, greaterThan(400));
    expect(notoSerif.length, greaterThan(400));
  });

  test('subsets keep every codepoint the originals offered in the kept zones', () {
    final cReq = parseRanges(_cormorantRequired);
    final nReq = parseRanges(_notoRequired);
    expect(cReq.difference(cormorant), isEmpty,
        reason: 'CormorantGaramond lost: ${hexes(cReq.difference(cormorant))}');
    expect(nReq.difference(notoSans), isEmpty,
        reason: 'NotoSansTelugu lost: ${hexes(nReq.difference(notoSans))}');
    expect(nReq.difference(notoSerif), isEmpty,
        reason: 'NotoSerifTelugu lost: ${hexes(nReq.difference(notoSerif))}');
  });

  test('every Telugu codepoint the app ships is in both Noto fonts', () {
    final telugu = used.where((cp) => cp >= 0x0C00 && cp <= 0x0C7F).toSet();
    expect(telugu, isNotEmpty);
    expect(telugu.difference(notoSans), isEmpty,
        reason: 'NotoSansTelugu missing used Telugu: ${hexes(telugu.difference(notoSans))}');
    expect(telugu.difference(notoSerif), isEmpty,
        reason: 'NotoSerifTelugu missing used Telugu: ${hexes(telugu.difference(notoSerif))}');
  });

  test('the Devanagari danda pair used by the mantras is in both Noto fonts', () {
    for (final cp in [0x0964, 0x0965]) {
      expect(notoSans, contains(cp), reason: 'NotoSansTelugu missing U+0${cp.toRadixString(16)}');
      expect(notoSerif, contains(cp), reason: 'NotoSerifTelugu missing U+0${cp.toRadixString(16)}');
    }
  });

  test('every Latin codepoint the app ships (incl. IAST) is in Cormorant', () {
    // Control characters (newline in the katha texts, etc.) are not glyphs:
    // no text font maps them — the text engine turns them into line breaks.
    bool isLatinZone(int cp) =>
        (cp >= 0x20 && cp != 0x7F && cp < 0x0250) || (cp >= 0x1E00 && cp <= 0x1EFF) || (cp >= 0x2000 && cp <= 0x206F) || (cp >= 0x20A0 && cp <= 0x20BF);
    final latin = used.where(isLatinZone).toSet();
    expect(latin, isNotEmpty);
    expect(latin.difference(cormorant), isEmpty,
        reason: 'CormorantGaramond missing used Latin: ${hexes(latin.difference(cormorant))}');
  });
}
