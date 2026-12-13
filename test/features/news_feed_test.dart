// Build 1.2.4: the Temple News feed — parsing against the LIVE feed
// published 13 Dec 2026 (test/fixtures/news-feed-2026-12-13.json,
// copied byte-for-byte), the Ghanta Naadam `brief` block, the
// temple-matching rule and its known limits, the repository cache,
// the on-device freshness markers, and the brief player program.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/features/news/brief_program.dart';
import 'package:kalpam/features/news/news_freshness.dart';
import 'package:kalpam/features/news/news_repository.dart';
import 'package:kalpam/features/news/temple_news_item.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/audio/fakes.dart';

String liveBody() => File('test/fixtures/news-feed-2026-12-13.json').readAsStringSync();

/// The live edition plus a `brief` block in the documented shape
/// (Dwarapalak publishes the MP3s and links them from the feed).
String bodyWithBrief({Map<String, dynamic>? brief}) {
  final j = jsonDecode(liveBody()) as Map<String, dynamic>;
  j['brief'] = brief ??
      {
        'date': '2026-12-13',
        'telugu_url': 'https://kalpamapp.com/audio/news-briefs/2026-12-13-telugu.mp3',
        'english_url': 'https://kalpamapp.com/audio/news-briefs/2026-12-13-english.mp3',
        'telugu_duration': 131,
        'english_duration': 156,
      };
  return jsonEncode(j);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('live feed parse (13 Dec 2026 edition)', () {
    test('parses all six items, bilingual, newest first, feed order kept within a date', () {
      final feed = NewsFeed.tryParse(liveBody());
      expect(feed, isNotNull);
      expect(feed!.generated, '2026-12-13');
      expect(feed.items.length, 6);
      expect(
        [for (final n in feed.items) n.date],
        ['2026-12-13', '2026-12-13', '2026-12-12', '2026-12-11', '2026-12-10', '2026-12-04'],
      );
      // Within 13 Dec the feed's own order stands (Tiruchanoor first).
      expect(feed.items[0].temple, contains('Tiruchanoor'));
      expect(feed.items[1].temple, 'Tirupati (TTD)');
      expect(feed.newest, same(feed.items.first));
      for (final n in feed.items) {
        expect(n.headlineTe, isNotEmpty, reason: 'every live item carries its Telugu headline');
        expect(n.summaryEn, isNotEmpty);
        expect(n.sourceUrl, startsWith('http'));
      }
      expect(feed.items.last.headlineEn, contains('Kondagattu extends darshan hours'));
      expect(feed.newest!.identityKey, startsWith('2026-12-13|https://'));
    });

    test('the live edition carries no brief block yet — parsed as absent, not an error', () {
      final feed = NewsFeed.tryParse(liveBody())!;
      expect(feed.brief, isNull);
      expect(feed.editionKey, startsWith('2026-12-13||'));
    });

    test('malformed and empty feeds are refused (a bad download never replaces a good cache)', () {
      expect(NewsFeed.tryParse('not json'), isNull);
      expect(NewsFeed.tryParse('[]'), isNull);
      expect(NewsFeed.tryParse('{"version":1,"news":[]}'), isNull);
      expect(NewsFeed.tryParse('{"version":1,"news":[{"temple":"X"}]}'), isNull, reason: 'an item without an English headline is a malformed feed');
      expect(NewsFeed.tryParse('{"version":1,"news":[{"headline_en":"H"}]}'), isNull, reason: 'an item without a temple is a malformed feed');
    });
  });

  group('brief block', () {
    test('numeric durations become m:ss display strings; urls and date carried', () {
      final brief = NewsFeed.tryParse(bodyWithBrief())!.brief;
      expect(brief, isNotNull);
      expect(brief!.date, '2026-12-13');
      expect(brief.teluguUrl, endsWith('2026-12-13-telugu.mp3'));
      expect(brief.englishUrl, endsWith('2026-12-13-english.mp3'));
      expect(brief.teluguDuration, '2:11');
      expect(brief.englishDuration, '2:36');
      expect(brief.urlFor('te'), brief.teluguUrl);
      expect(brief.urlFor('en'), brief.englishUrl);
      expect(brief.durationFor('te'), '2:11');
    });

    test('string durations and a nested durations map are both honoured', () {
      final flat = NewsFeed.tryParse(bodyWithBrief(brief: {
        'date': '2026-12-13',
        'telugu_url': 'https://x/te.mp3',
        'english_url': 'https://x/en.mp3',
        'telugu_duration': '2:11',
        'english_duration': '2:36',
      }))!;
      expect(flat.brief!.teluguDuration, '2:11');
      final nested = NewsFeed.tryParse(bodyWithBrief(brief: {
        'date': '2026-12-13',
        'telugu_url': 'https://x/te.mp3',
        'english_url': 'https://x/en.mp3',
        'durations': {'telugu': 131, 'english': '2:36'},
      }))!;
      expect(nested.brief!.teluguDuration, '2:11');
      expect(nested.brief!.englishDuration, '2:36');
    });

    test('a brief block with no playable URL degrades to no brief — the news list still parses', () {
      final feed = NewsFeed.tryParse(bodyWithBrief(brief: {'date': '2026-12-13'}))!;
      expect(feed.brief, isNull);
      expect(feed.items.length, 6);
    });

    test('the edition key folds in the brief date', () {
      final withBrief = NewsFeed.tryParse(bodyWithBrief())!;
      final without = NewsFeed.tryParse(liveBody())!;
      expect(withBrief.editionKey, startsWith('2026-12-13|2026-12-13|'));
      expect(withBrief.editionKey, isNot(without.editionKey));
    });
  });

  group('temple matching (the feed names temples in prose, not slugs)', () {
    final feed = NewsFeed.tryParse(liveBody())!;

    test('Tirumala (TTD) items match the tirumala temple; Kondagattu matches kondagattu', () {
      final tirumala = newsForTemple(feed.items, 'tirumala');
      expect(tirumala.length, 3);
      expect(tirumala.every((n) => n.temple == 'Tirumala (TTD)'), isTrue);
      final kondagattu = newsForTemple(feed.items, 'kondagattu');
      expect(kondagattu.length, 1);
      expect(kondagattu.single.headlineEn, contains('Nijaroopa Darshanam'));
      expect(newsForTemple(feed.items, 'sabarimala'), isEmpty);
    });

    test('KNOWN MISMATCH: the Tiruchanoor and Tirupati items match no temple page', () {
      // The 76-temple feed has no Tiruchanoor temple and no temple
      // whose id is "tirupati" — so these two items live only in the
      // News sub-tab. Reported, never papered over with an invented
      // mapping.
      const realIds = ['tirumala', 'kondagattu', 'sabarimala', 'kanipakam', 'bhadrachalam', 'srisailam', 'vijayawada-kanaka-durga'];
      for (final n in feed.items.where((n) => n.temple.contains('Tiruchanoor') || n.temple == 'Tirupati (TTD)')) {
        for (final id in realIds) {
          expect(n.matchesTemple(id), isFalse, reason: '${n.temple} must not land on $id');
        }
      }
    });
  });

  group('repository cache', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('loadCached reads the seeded cache; refresh failure keeps it', () async {
      SharedPreferences.setMockInitialValues({'news_feed_v1': liveBody()});
      final repo = NewsRepository(clientFactory: () => _DeadClient());
      final cached = await repo.loadCached();
      expect(cached, isNotNull);
      expect(cached!.items.length, 6);
      expect(await repo.refresh(), isNull);
      expect((await repo.loadCached())!.items.length, 6, reason: 'a failed refresh never touches the cache');
    });

    test('a good refresh replaces the cache; a junk download does not', () async {
      SharedPreferences.setMockInitialValues({'news_feed_v1': liveBody()});
      final good = NewsRepository(clientFactory: () => _FakeClient(bodyWithBrief()));
      final fresh = await good.refresh();
      expect(fresh, isNotNull);
      expect(fresh!.brief, isNotNull);
      expect((await SharedPreferences.getInstance()).getString('news_feed_v1'), contains('"brief"'));
      final junk = NewsRepository(clientFactory: () => _FakeClient('{"version":1,"news":[]}'));
      expect(await junk.refresh(), isNull);
      expect((await junk.loadCached())!.brief, isNotNull, reason: 'the junk download left the good cache in place');
    });
  });

  group('freshness markers (on-device only)', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('the pure decision: null acknowledgement is never "new" (first open establishes silently)', () {
      expect(newsEditionIsNew(acknowledgedEdition: null, currentEdition: 'A'), isFalse);
      expect(newsEditionIsNew(acknowledgedEdition: 'A', currentEdition: 'A'), isFalse);
      expect(newsEditionIsNew(acknowledgedEdition: 'A', currentEdition: 'B'), isTrue);
    });

    test('first open establishes both surfaces; a later edition is new until heard AND read, independently', () async {
      final store = NewsFreshnessStore();
      expect(await store.establishIfFirstOpen('A'), isTrue);
      expect(await store.establishIfFirstOpen('A'), isFalse, reason: 'establishment happens once');
      expect(await store.briefIsNew('A'), isFalse);
      expect(await store.listIsNew('A'), isFalse);
      // A new edition lands.
      expect(await store.briefIsNew('B'), isTrue);
      expect(await store.listIsNew('B'), isTrue);
      // Hearing clears only the card's marker.
      await store.markHeard('B');
      expect(await store.briefIsNew('B'), isFalse);
      expect(await store.listIsNew('B'), isTrue);
      // Reading clears the sub-tab's.
      await store.markRead('B');
      expect(await store.listIsNew('B'), isFalse);
      // Establishment never re-fires once any marker exists.
      expect(await store.establishIfFirstOpen('C'), isFalse);
    });
  });

  group('brief program', () {
    test('plays the given URL through the track seam and finishes', () async {
      final track = _RecordingTrack(const Duration(seconds: 2));
      final p = BriefProgram(url: 'https://kalpamapp.com/audio/brief.mp3', title: 'Ghanta Naadam', artist: 'Kalpam — Temple News', player: () => track, tick: const Duration(milliseconds: 10));
      addTearDown(p.dispose);
      await p.play();
      expect(track.loadedPath, 'https://kalpamapp.com/audio/brief.mp3');
      expect(p.playing, isTrue);
      expect(p.duration, const Duration(seconds: 2));
      expect(p.queueTitles, ['Ghanta Naadam']);
      track.skipAhead(const Duration(seconds: 3));
      await until(() => p.finished);
      expect(p.playing, isFalse);
    });

    test('pause holds; a dead stream reports failure instead of throwing', () async {
      final track = FakeTrack(const Duration(seconds: 30));
      final p = BriefProgram(url: 'https://x/b.mp3', title: 't', artist: 'a', player: () => track, tick: const Duration(milliseconds: 10));
      addTearDown(p.dispose);
      await p.play();
      expect(p.playing, isTrue);
      await p.pause();
      expect(p.playing, isFalse);

      final dead = BriefProgram(url: 'https://x/dead.mp3', title: 't', artist: 'a', player: () => _DeadTrack(), tick: const Duration(milliseconds: 10));
      addTearDown(dead.dispose);
      await dead.play();
      expect(dead.failed, isTrue);
      expect(dead.playing, isFalse);
    });
  });
}

class _RecordingTrack extends FakeTrack {
  _RecordingTrack(super.length);
  String? loadedPath;
  @override
  Future<Duration?> load(String assetPath) {
    loadedPath = assetPath;
    return super.load(assetPath);
  }
}

class _DeadTrack extends FakeTrack {
  _DeadTrack() : super(Duration.zero);
  @override
  Future<Duration?> load(String assetPath) async => throw StateError('offline');
}

/// A minimal in-memory HTTP client serving [body] with a 200, for the
/// repository's refresh path (the codebase has no HTTP fakes; the
/// widget tests exercise the failure path through the test zone's
/// default client instead).
class _FakeClient implements HttpClient {
  _FakeClient(this.body);
  final String body;
  @override
  Future<HttpClientRequest> getUrl(Uri url) async => _FakeRequest(_FakeResponse(body));
  @override
  void close({bool force = false}) {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _DeadClient implements HttpClient {
  @override
  Future<HttpClientRequest> getUrl(Uri url) async => throw const SocketException('offline');
  @override
  void close({bool force = false}) {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeRequest implements HttpClientRequest {
  _FakeRequest(this.response);
  final HttpClientResponse response;
  @override
  Future<HttpClientResponse> close() async => response;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeResponse extends Stream<List<int>> implements HttpClientResponse {
  _FakeResponse(this.body);
  final String body;
  @override
  int get statusCode => 200;
  @override
  StreamSubscription<List<int>> listen(void Function(List<int>)? onData, {Function? onError, void Function()? onDone, bool? cancelOnError}) =>
      Stream.value(utf8.encode(body)).listen(onData, onError: onError, onDone: onDone, cancelOnError: cancelOnError);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
