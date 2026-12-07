// Build 1.2.0 verification captures (small phone, 375×667 @2x): the
// founder's phone is the judge of feel, never the first finder of
// facts — these frames are read by the builder before the build is
// reported. Written to captures/1.2.0/.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/app/app.dart';
import 'package:kalpam/app/app_state.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _feed = '''
{"version":1,"generated":"2026-12-06","temples":[
{"id":"tirumala","name":{"en":"Sri Venkateswara Swamy Temple, Tirumala","te":"శ్రీ వేంకటేశ్వర స్వామి ఆలయం, తిరుమల"},"deity":"Lord Venkateswara","deityTe":"శ్రీ వేంకటేశ్వర స్వామి","city":"Tirumala","cityTe":"తిరుమల","district":"Tirupati","districtTe":"తిరుపతి","state":"Andhra Pradesh","stateTe":"ఆంధ్రప్రదేశ్","famousFor":{"en":"The Lord of the Seven Hills","te":"ఏడుకొండల స్వామి"},"heroImage":null,"imageCredit":null,"imageLicense":null,"lastVerified":"2026-12-06","phone":"0877-2233333","mapsUrl":null,"darshanam":{"generalHours":[{"days":"Monday, Tuesday","daysTe":"సోమవారం, మంగళవారం","windows":["07:00–19:00","20:00–01:00"],"breaks":[{"window":"19:00–20:00","note":{"en":"Suddhi","te":"శుద్ధి"}}],"note":null}],"types":[{"name":{"en":"Sarva Darshanam (free darshan)","te":"సర్వ దర్శనం"},"mode":"walk-in","priceINR":null,"waitTime":{"typicalWeekday":"6–12 hours","typicalWeekdayTe":"6–12 గంటలు","typicalWeekendFestival":"12–24 hours","typicalWeekendFestivalTe":"12–24 గంటలు","basis":"Estimate.","basisTe":"అంచనా.","lastChecked":"2026-12-06"}},{"name":{"en":"Special Entry Darshanam","te":"ప్రత్యేక ప్రవేశ దర్శనం"},"mode":"online-booking","priceINR":300,"waitTime":{"typicalWeekday":"2–4 hours","typicalWeekdayTe":"2–4 గంటలు","typicalWeekendFestival":"3–6 hours","typicalWeekendFestivalTe":"3–6 గంటలు","basis":"Estimate.","basisTe":"అంచనా.","lastChecked":"2026-12-06"}}]},"sevas":[{"name":{"en":"Suprabhatam","te":"సుప్రభాతం"},"priceINR":120,"priceAsOf":"2019-09","per":"person","time":"03:00–03:30, daily","timeTe":"03:00–03:30, ప్రతిరోజూ","booking":"online","notes":null}],"prasadam":[{"name":"Srivari Laddu Prasadam","nameTe":"శ్రీవారి లడ్డూ ప్రసాదం","priceINR":null,"priceUnverified":true,"where":"Laddu counters","whereTe":"లడ్డూ కౌంటర్లు"}],"practical":{"dressCode":{"en":"Traditional dress code applies.","te":"సంప్రదాయ వస్త్రధారణ."},"bestTime":null,"crowdNote":null,"phonesLockers":null},"specialQuotas":[],"booking":{"officialUrl":"https://ttdevasthanams.ap.gov.in","releaseNote":null},"sources":[{"section":"darshanam","url":"https://www.tirumala.org/DailySevas.aspx"}]},
{"id":"sabarimala","name":{"en":"Sabarimala Sree Ayyappa Temple","te":"శబరిమల శ్రీ అయ్యప్ప ఆలయం"},"deity":"Lord Ayyappa","deityTe":"అయ్యప్ప స్వామి","city":"Sabarimala","cityTe":"శబరిమల","district":"Pathanamthitta","districtTe":"పతనంతిట్ట","state":"Kerala","stateTe":"కేరళ","famousFor":{"en":"The Mandala–Makaravilakku pilgrimage","te":"మండల–మకరవిళక్కు యాత్ర"},"heroImage":null,"imageCredit":"Ambannan007","imageLicense":"CC0 1.0","lastVerified":"2026-12-06","phone":"+91-4735-202026","mapsUrl":null,"darshanam":{"generalHours":[{"days":"Mandala–Makaravilakku season (open days)","daysTe":"మండల–మకరవిళక్కు సీజన్","windows":["03:00–13:00","15:00–23:00"],"breaks":[],"note":{"en":"SEASON — OPEN NOW (Mandala season). Mandala Pooja is on 27 December 2026.","te":"సీజన్ — ఇప్పుడు తెరిచి ఉంది. మండల పూజ 2026 డిసెంబర్ 27."}}],"types":[{"name":{"en":"Virtual Queue Darshanam (online booking)","te":"వర్చువల్ క్యూ దర్శనం"},"mode":"online-booking","priceINR":null}]},"sevas":[],"prasadam":[],"practical":{"dressCode":null,"bestTime":null,"crowdNote":null,"phonesLockers":null},"specialQuotas":[],"booking":{"officialUrl":"https://sabarimalaonline.org","releaseNote":null},"sources":[{"section":"season","url":"https://sabarimalaonline.org"}]}
]}''';

Future<void> _shot(WidgetTester t, GlobalKey key, String name) async {
  // toImage must run in the real-async zone: in the fake zone it wedges
  // every later pump of the test.
  await t.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2.0);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('captures/1.2.0')..createSync(recursive: true);
    File('${dir.path}/$name').writeAsBytesSync(bytes!.buffer.asUint8List());
    expect(File('${dir.path}/$name').lengthSync(), greaterThan(10000), reason: '$name is a real frame, not a blank');
  });
}

/// pumpAndSettle never returns once several tabs have run (perpetual
/// tickers elsewhere in the shell); captures use bounded pumps instead.
Future<void> _pumpN(WidgetTester t, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 120));
  }
}

Future<AppState> _boot(WidgetTester t) async {
  t.view.physicalSize = const Size(750, 1334);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues({
    'onboarded': true, 'lang': 'en', 'deity': 'ayyappa', 'godPinned': true, 'city': 'hyderabad',
    'profiles': '[{"id":"p1","name":"Sharath","gotra":"Bharadwaja"}]', 'activeProfile': 'p1',
    'notifPrefs': '{"permissionAsked":true}',
    'temples_feed_v1': _feed,
  });
  final repo = await t.runAsync(() => PackRepository.load((p) => File(p).readAsString()));
  final state = AppState(repo: repo!, prefs: await SharedPreferences.getInstance(), clock: () => DateTime.parse('2026-12-07T04:00:00+05:30'));
  return state;
}

void main() {
  testWidgets('small-screen captures: Today+Vratams, Temples list, Tirumala detail, Padi entry', (t) async {
    final capKey = GlobalKey();
    final state = await _boot(t);
    KalpamShell.tabIndex.value = 0;
    await t.pumpWidget(RepaintBoundary(key: capKey, child: KalpamApp(state: state)));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const ValueKey('today-vratams')), 100);
    await t.pumpAndSettle();
    await _shot(t, capKey, 'today-vratams-small.png');

    KalpamShell.go(4); // Temples: fifth tab since 1.1.1
    await _pumpN(t);
    await _shot(t, capKey, 'temples-list-small.png');

    await t.tap(find.byKey(const ValueKey('temple-card-tirumala')));
    await _pumpN(t);
    await _shot(t, capKey, 'temple-tirumala-detail-small.png');
    await t.pageBack();
    await t.pumpAndSettle();

    KalpamShell.go(1);
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('pooja-choice-padi')), 140);
    await _pumpN(t);
    await _shot(t, capKey, 'padi-entry-small.png');
  });
}
