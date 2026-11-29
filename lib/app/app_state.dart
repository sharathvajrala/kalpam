import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/audio/music_bed.dart';
import '../core/content/localized.dart';
import '../core/content/models.dart';
import '../core/content/pack_repository.dart';
import '../core/flagship/flagship_engine.dart';
import '../core/panchangam/panchangam.dart';
import '../core/profile/family_profile.dart';
import '../core/rituals/daily_rituals.dart';
import '../core/sankalpam/sankalpam.dart';
import '../core/tracker/deeksha_tracker.dart';
import '../data/cities.dart';

/// App-wide state: user profile, settings, trackers. Everything persists
/// locally — no account needed.
class AppState extends ChangeNotifier {
  AppState({required this.repo, required SharedPreferences prefs, DateTime Function()? clock})
      : _prefs = prefs, // ignore: prefer_initializing_formals
        _clock = clock ?? DateTime.now {
    flagship = FlagshipEngine(repo.seasons);
    _load();
  }

  final PackRepository repo;
  final SharedPreferences _prefs;
  final DateTime Function() _clock;
  late final FlagshipEngine flagship;
  final _calc = const PanchangamCalculator();
  final Map<String, PanchangDay> _panchangCache = {};

  bool onboarded = false;
  String lang = 'te';
  bool elderMode = false;

  /// Music bed under spoken chanting (Settings): on by default, ~18%.
  bool bedEnabled = true;
  double bedVolume = MusicBed.defaultVolume;
  BedTrack bedTrack = BedTrack.drone;
  /// Family profiles; the active one's name/gotram are spoken in Sankalpam.
  final List<FamilyProfile> profiles = [];
  String? activeProfileId;

  /// Fixed clock defaults (founder, 28 Nov): 6:30 AM and 6:30 PM, editable.
  /// Sunrise/sunset is shown in the digest but never drives these.
  static const defaultMorning = ReminderTime(6, 30);
  static const defaultEvening = ReminderTime(18, 30);
  ReminderTime? _morningReminder;
  ReminderTime? _eveningReminder;
  ReminderTime get morningReminder => _morningReminder ?? defaultMorning;
  ReminderTime get eveningReminder => _eveningReminder ?? defaultEvening;
  /// null until the user picks a city; Hyderabad is only the fallback.
  String? cityId;
  /// A god id, or [dayGodId] for Day God mode (the weekday god leads).
  /// Day God is the default; a god is used only when the user pinned one
  /// ("Choose my god instead").
  String deityId = dayGodId;
  static const dayGodId = 'day';
  EveningAnchor eveningAnchor = EveningAnchor.time;
  bool groupsNotify = false;
  NotificationPrefs notificationPrefs = NotificationPrefs();
  final Map<String, DeekshaRecord> deekshas = {};

  /// ISO date -> recurring vratam ids joined that day.
  final Map<String, Set<String>> joinedRecurring = {};

  void _load() {
    onboarded = _prefs.getBool('onboarded') ?? false;
    lang = _prefs.getString('lang') ?? 'te';
    elderMode = _prefs.getBool('elder') ?? false;
    bedEnabled = _prefs.getBool('bedOn') ?? true;
    bedVolume = (_prefs.getDouble('bedVolume') ?? MusicBed.defaultVolume).clamp(0, MusicBed.maxVolume);
    bedTrack = _prefs.getString('bedTrack') == 'om' ? BedTrack.om : BedTrack.drone;
    MusicBed.instance.configure(enabled: bedEnabled, volume: bedVolume, track: bedTrack);
    final rawProfiles = _prefs.getString('profiles');
    if (rawProfiles != null) {
      try {
        profiles.addAll(FamilyProfile.decodeAll(rawProfiles));
      } catch (_) {/* corrupted: start empty */}
    }
    activeProfileId = _prefs.getString('activeProfile');
    if (profiles.isNotEmpty && !profiles.any((p) => p.id == activeProfileId)) activeProfileId = profiles.first.id;
    _morningReminder = ReminderTime.parse(_prefs.getString('remindMorning'));
    _eveningReminder = ReminderTime.parse(_prefs.getString('remindEvening'));
    cityId = _prefs.getString('city');
    for (final k in const ['gpsLat', 'gpsLon', 'gpsOffset', 'gpsNear', 'name', 'gotra']) {
      _prefs.remove(k); // pre-approval keys: coordinates are never kept
    }
    if (cityId != null && !cities.any((c) => c.id == cityId)) cityId = null;
    // Only a god the user pinned overrides Day God. Before 28 Nov the god
    // step was mandatory, so a saved god without the pin flag is not a choice.
    final saved = _prefs.getString('deity');
    final pinned = _prefs.getBool('godPinned') ?? false;
    deityId = pinned && saved != null && repo.deities.containsKey(saved) ? saved : dayGodId;
    eveningAnchor = _prefs.getString('eveningAnchor') == 'sunset' ? EveningAnchor.sunset : EveningAnchor.time;
    groupsNotify = _prefs.getBool('groupsNotify') ?? false;
    notificationPrefs = NotificationPrefs.decode(_prefs.getString('notifPrefs'));
    for (final key in _prefs.getKeys().where((k) => k.startsWith('deeksha:'))) {
      try {
        final r = DeekshaRecord.decode(_prefs.getString(key)!);
        deekshas[r.vratamId] = r;
      } catch (_) {/* corrupted record: ignore */}
    }
    for (final s in _prefs.getStringList('joinedRecurring') ?? const <String>[]) {
      final parts = s.split('|');
      if (parts.length == 2) joinedRecurring.putIfAbsent(parts[0], () => {}).add(parts[1]);
    }
  }

  // ------------------------------------------------------------ getters
  DateTime get now => _clock();
  bool get hasCity => cityId != null;
  City get city => cityById(cityId);

  FamilyProfile? get activeProfile {
    for (final p in profiles) {
      if (p.id == activeProfileId) return p;
    }
    return profiles.isEmpty ? null : profiles.first;
  }

  String get devoteeName => activeProfile?.name ?? '';
  String get gotra => activeProfile?.gotra ?? '';
  bool get dayGodMode => deityId == dayGodId;

  /// The god who leads today: the chosen god, or in Day God mode the
  /// weekday god (founder map), falling back to Ayyappa.
  DeityPack get deity => dayGodMode ? (weekdayGod ?? repo.deities['ayyappa']!) : repo.deities[deityId]!;

  /// Today's civil date in the user's city.
  DateTime get today {
    final l = city.local(now.toUtc());
    return DateTime.utc(l.year, l.month, l.day);
  }

  PanchangDay panchangFor(DateTime civil) {
    final key = '$cityId:${DeekshaRecord.iso(civil)}';
    return _panchangCache.putIfAbsent(key, () => _calc.compute(city, civil.year, civil.month, civil.day));
  }

  PanchangDay get panchang => panchangFor(today);
  FlagshipState? get hero => flagship.heroFor(today);
  List<FlagshipSeason> get secondary => flagship.secondaryFor(today);

  /// Weekday god for today (the first listed that has a pack).
  DeityPack? get weekdayGod => weekdayGodOn(today);

  DeityPack? weekdayGodOn(DateTime day) {
    for (final id in repo.weeklyGods[day.weekday] ?? const <String>[]) {
      final d = repo.deities[id];
      if (d != null) return d;
    }
    return null;
  }

  /// The god who leads on [day] (Day God mode follows that day's weekday).
  DeityPack deityOn(DateTime day) =>
      dayGodMode ? (weekdayGodOn(day) ?? repo.deities['ayyappa']!) : repo.deities[deityId]!;

  /// Checklist ids that make a mala day "kept" (morning "m:", evening "e:").
  List<String> requiredChecks(VratamPack v) => [
        for (final c in v.morningChecklist.where((c) => !c.optional)) 'm:${c.id}',
        for (final c in v.eveningChecklist.where((c) => !c.optional)) 'e:${c.id}',
      ];

  /// Active (not finished) mala / vratam records on [day].
  List<DeekshaRecord> activeDeekshasOn(DateTime day) => [
        for (final r in deekshas.values)
          if (repo.vratams.containsKey(r.vratamId) && r.completedAt == null && r.dayNumber(day) >= 1 && r.dayNumber(day) <= r.totalDays) r,
      ];

  List<RecurringVratam> get recurringToday => repo.recurringOn(panchang.tithisInDay);
  bool isRecurringJoined(String id) => joinedRecurring[DeekshaRecord.iso(today)]?.contains(id) ?? false;

  /// The Sankalpam in [inLang] (the voice reads the English one when the
  /// device has no Telugu voice).
  SankalpamText sankalpamIn(String inLang, {required DeityPack deity, required VratamPack? vratam}) =>
      const SankalpamGenerator().generate(
        SankalpamInput(
          day: panchang,
          devoteeName: devoteeName,
          gotra: gotra,
          deityName: deity.name,
          purpose: vratam?.sankalpaPurpose ?? deity.rituals.purpose ?? dailyPurpose,
        ),
        inLang,
      );

  SankalpamText sankalpam({required DeityPack deity, required VratamPack? vratam}) =>
      const SankalpamGenerator().generate(
        SankalpamInput(
          day: panchang,
          devoteeName: devoteeName,
          gotra: gotra,
          deityName: deity.name,
          purpose: vratam?.sankalpaPurpose ?? deity.rituals.purpose ?? dailyPurpose,
        ),
        lang,
      );

  // ------------------------------------------------------------ mutations
  Future<void> completeOnboarding() async {
    onboarded = true;
    await _prefs.setBool('onboarded', true);
    notifyListeners();
  }

  Future<void> setLang(String v) async {
    lang = v;
    await _prefs.setString('lang', v);
    notifyListeners();
  }

  Future<void> setBed({bool? enabled, double? volume, BedTrack? track}) async {
    if (enabled != null) bedEnabled = enabled;
    if (volume != null) bedVolume = volume.clamp(0, MusicBed.maxVolume);
    if (track != null) bedTrack = track;
    MusicBed.instance.configure(enabled: bedEnabled, volume: bedVolume, track: bedTrack);
    await _prefs.setBool('bedOn', bedEnabled);
    await _prefs.setDouble('bedVolume', bedVolume);
    await _prefs.setString('bedTrack', bedTrack.name);
    notifyListeners();
  }

  Future<void> setElderMode(bool v) async {
    elderMode = v;
    await _prefs.setBool('elder', v);
    notifyListeners();
  }

  Future<void> setProfile({String? city, String? deity}) async {
    if (city != null) {
      cityId = city;
      _panchangCache.clear();
    }
    if (deity != null) deityId = deity;
    await Future.wait([
      if (cityId != null) _prefs.setString('city', cityId!),
      _prefs.setString('deity', deityId),
      _prefs.setBool('godPinned', deityId != dayGodId),
    ]);
    notifyListeners();
  }

  // ------------------------------------------------------------ family profiles
  Future<void> _saveProfiles() async {
    await _prefs.setString('profiles', FamilyProfile.encodeAll(profiles));
    if (activeProfileId != null) await _prefs.setString('activeProfile', activeProfileId!);
    notifyListeners();
  }

  /// Adds (or, with an existing id, updates) a profile. Returns its id.
  Future<String> saveFamilyProfile({String? id, required String name, required String gotra, int? janmaNakshatra}) async {
    final i = id == null ? -1 : profiles.indexWhere((p) => p.id == id);
    var pid = id ?? '';
    if (i < 0) {
      var n = profiles.length + 1;
      while (profiles.any((p) => p.id == 'p$n')) {
        n++;
      }
      pid = 'p$n';
    }
    final p = FamilyProfile(id: pid, name: name.trim(), gotra: gotra.trim(), janmaNakshatra: janmaNakshatra);
    if (i >= 0) {
      profiles[i] = p;
    } else {
      profiles.add(p);
    }
    activeProfileId ??= pid;
    await _saveProfiles();
    return pid;
  }

  Future<void> switchProfile(String id) async {
    if (!profiles.any((p) => p.id == id)) return;
    activeProfileId = id;
    await _saveProfiles();
  }

  Future<void> removeFamilyProfile(String id) async {
    if (profiles.length <= 1) return; // the device always keeps one profile
    profiles.removeWhere((p) => p.id == id);
    if (activeProfileId == id) activeProfileId = profiles.first.id;
    await _saveProfiles();
  }

  // ------------------------------------------------------------ reminders
  Future<void> setReminders({ReminderTime? morning, ReminderTime? evening}) async {
    if (morning != null) {
      _morningReminder = morning;
      await _prefs.setString('remindMorning', morning.hhmm);
    }
    if (evening != null) {
      _eveningReminder = evening;
      await _prefs.setString('remindEvening', evening.hhmm);
    }
    notifyListeners();
  }

  // ------------------------------------------------------------ export / delete
  /// Everything Kalpam stores on this device, as JSON (one-tap export).
  String exportAll() {
    final data = <String, Object?>{
      'app': 'Kalpam',
      'exportedAt': now.toUtc().toIso8601String(),
      'language': lang,
      'city': cityId == null ? null : city.name.en,
      'god': deityId,
      'eveningAnchor': eveningAnchor.name,
      'notifications': notificationPrefs.toJson(),
      'japa': {
        for (final k in _prefs.getKeys().where((k) => k.startsWith('japa:'))) k.substring(5): _prefs.getInt(k),
      },
      'rituals': {
        for (final k in _prefs.getKeys().where((k) => k.startsWith('ritual:'))) k.substring(7): _prefs.getStringList(k),
      },
      'elderMode': elderMode,
      'reminders': {'morning': morningReminder.hhmm, 'evening': eveningReminder.hhmm},
      'profiles': [for (final p in profiles) p.toJson()],
      'activeProfile': activeProfileId,
      'deekshas': [for (final d in deekshas.values) d.toJson()],
      'joinedRecurring': {for (final e in joinedRecurring.entries) e.key: e.value.toList()},
      'checklists': {
        for (final k in _prefs.getKeys().where((k) => k.startsWith('cl:'))) k.substring(3): _prefs.getStringList(k),
      },
    };
    return const JsonEncoder.withIndent('  ').convert(data);
  }

  /// Deletes every piece of data on this device and returns to onboarding.
  Future<void> deleteAll() async {
    await _prefs.clear();
    onboarded = false;
    lang = 'te';
    elderMode = false;
    bedEnabled = true;
    bedVolume = MusicBed.defaultVolume;
    bedTrack = BedTrack.drone;
    MusicBed.instance.configure(enabled: true, volume: MusicBed.defaultVolume, track: BedTrack.drone);
    profiles.clear();
    activeProfileId = null;
    _morningReminder = null;
    _eveningReminder = null;
    cityId = null;
    deityId = dayGodId;
    eveningAnchor = EveningAnchor.time;
    groupsNotify = false;
    notificationPrefs = NotificationPrefs();
    deekshas.clear();
    joinedRecurring.clear();
    _panchangCache.clear();
    notifyListeners();
  }

  Future<void> setGroupsNotify(bool v) async {
    groupsNotify = v;
    await _prefs.setBool('groupsNotify', v);
    notifyListeners();
  }

  Future<void> setNotificationPrefs(NotificationPrefs p) async {
    notificationPrefs = p;
    await _prefs.setString('notifPrefs', p.encode());
    notifyListeners();
  }

  /// Joins a mala / vratam for [days] days (1-90, the pack's standard count
  /// prefilled) with an optional daily check-in time.
  Future<void> startDeeksha(String vratamId, DateTime start, int days, {ReminderTime? reminder}) async {
    final r = DeekshaRecord(
        vratamId: vratamId, startDate: DeekshaRecord.civil(start), totalDays: days.clamp(1, 90), reminder: reminder?.hhmm);
    deekshas[vratamId] = r;
    await _saveDeeksha(r);
  }

  Future<void> toggleCheck(String vratamId, String itemId, {DateTime? day}) async {
    final r = deekshas[vratamId];
    if (r == null) return;
    r.toggle(day ?? today, itemId);
    await _saveDeeksha(r);
  }

  Future<void> completeDeeksha(String vratamId) async {
    final r = deekshas[vratamId];
    if (r == null) return;
    r.completedAt = now;
    await _saveDeeksha(r);
  }

  Future<void> cancelDeeksha(String vratamId) async {
    deekshas.remove(vratamId);
    await _prefs.remove('deeksha:$vratamId');
    notifyListeners();
  }

  Future<void> _saveDeeksha(DeekshaRecord r) async {
    await _prefs.setString('deeksha:${r.vratamId}', r.encode());
    notifyListeners();
  }

  /// Free-standing checklists that work without starting a vratam
  /// (samagri, irumudi…), keyed e.g. "ayyappa_mandala:samagri".
  Set<String> checklist(String key) => (_prefs.getStringList('cl:$key') ?? const <String>[]).toSet();

  Future<void> toggleChecklist(String key, String id) async {
    final s = checklist(key);
    if (!s.remove(id)) s.add(id);
    await _prefs.setStringList('cl:$key', s.toList());
    notifyListeners();
  }

  Future<void> toggleRecurring(String id) async {
    final k = DeekshaRecord.iso(today);
    final s = joinedRecurring.putIfAbsent(k, () => {});
    if (!s.remove(id)) s.add(id);
    await _prefs.setStringList('joinedRecurring',
        [for (final e in joinedRecurring.entries) for (final v in e.value) '${e.key}|$v']);
    notifyListeners();
  }

  // ------------------------------------------------------------ daily rituals
  DailyRitualPlanner get ritualPlanner => DailyRitualPlanner(repo);

  RitualPlan ritualPlan(RitualSlot slot, {DateTime? day}) =>
      ritualPlanner.plan(deity, slot, form: archanaFormFor(day ?? today));

  bool ritualDone(RitualSlot slot, [DateTime? day]) =>
      (_prefs.getStringList('ritual:${DeekshaRecord.iso(day ?? today)}') ?? const []).contains(slot.name);

  Future<void> setRitualDone(RitualSlot slot, bool done) async {
    final k = 'ritual:${DeekshaRecord.iso(today)}';
    final s = (_prefs.getStringList(k) ?? const <String>[]).toSet();
    done ? s.add(slot.name) : s.remove(slot.name);
    await _prefs.setStringList(k, s.toList());
    notifyListeners();
  }

  /// Consecutive days the ritual was kept, ending today (or yesterday when
  /// today's is still ahead). Lives on Today only, never in the sanctum.
  int ritualStreak(RitualSlot slot) {
    var d = today;
    if (!ritualDone(slot, d)) d = d.subtract(const Duration(days: 1));
    var n = 0;
    while (ritualDone(slot, d)) {
      n++;
      d = d.subtract(const Duration(days: 1));
    }
    return n;
  }

  /// Full (108) or short (16) archana: chosen per day, the last choice is
  /// remembered as the next day's default.
  ArchanaForm archanaFormFor(DateTime day) {
    final v = _prefs.getString('archanaForm:${DeekshaRecord.iso(day)}') ?? _prefs.getString('archanaFormLast');
    return v == 'short' ? ArchanaForm.short : ArchanaForm.full;
  }

  Future<void> setArchanaForm(ArchanaForm f) async {
    await _prefs.setString('archanaForm:${DeekshaRecord.iso(today)}', f.name);
    await _prefs.setString('archanaFormLast', f.name);
    notifyListeners();
  }

  Future<void> setEveningAnchor(EveningAnchor a) async {
    eveningAnchor = a;
    await _prefs.setString('eveningAnchor', a.name);
    notifyListeners();
  }

  /// When the ritual's reminder fires today (UTC): the morning time, and the
  /// evening time or local sunset (Settings choice).
  DateTime ritualReminderAt(RitualSlot slot, [DateTime? day]) {
    final d = day ?? today;
    if (slot == RitualSlot.evening && eveningAnchor == EveningAnchor.sunset) return panchangFor(d).sunset;
    final t = slot == RitualSlot.morning ? morningReminder : eveningReminder;
    return DateTime.utc(d.year, d.month, d.day, t.hour, t.minute).subtract(Duration(minutes: city.utcOffsetMin));
  }

  // ------------------------------------------------------------ japa
  int japaCount(String stotraId) => _prefs.getInt('japa:$stotraId') ?? 0;
  int japaTarget(String stotraId) => _prefs.getInt('japaTarget:$stotraId') ?? 108;

  Future<void> saveJapa(String stotraId, int count, int target) async {
    await _prefs.setInt('japa:$stotraId', count);
    await _prefs.setInt('japaTarget:$stotraId', target);
  }
}

enum EveningAnchor { time, sunset }

/// Notification types the user can switch off one by one (Settings).
enum NotifType { subhodayam, morningRitual, eveningRitual, festivals, vratam }

/// Per-type toggles, quiet hours and the Subhodayam offset. Stored locally.
class NotificationPrefs {
  NotificationPrefs({
    Set<NotifType>? off,
    this.quietFrom = const ReminderTime(22, 0),
    this.quietTo = const ReminderTime(5, 0),
    this.sunriseOffsetMin = 0,
    this.exactExplained = false,
    this.permissionAsked = false,
  }) : off = off ?? {};

  final Set<NotifType> off;
  final ReminderTime quietFrom, quietTo;

  /// Minutes after sunrise for the Subhodayam digest (0 = at sunrise).
  final int sunriseOffsetMin;

  /// The one-time Android exact-alarm / battery explanation was dismissed.
  final bool exactExplained;

  /// The system notification permission was requested once already.
  final bool permissionAsked;

  static const offsetChoices = [0, 15, 30, 60];

  bool enabled(NotifType t) => !off.contains(t);

  NotificationPrefs copyWith({Set<NotifType>? off, ReminderTime? quietFrom, ReminderTime? quietTo, int? sunriseOffsetMin, bool? exactExplained, bool? permissionAsked}) =>
      NotificationPrefs(
        off: off ?? this.off,
        quietFrom: quietFrom ?? this.quietFrom,
        quietTo: quietTo ?? this.quietTo,
        sunriseOffsetMin: sunriseOffsetMin ?? this.sunriseOffsetMin,
        exactExplained: exactExplained ?? this.exactExplained,
        permissionAsked: permissionAsked ?? this.permissionAsked,
      );

  NotificationPrefs toggled(NotifType t, bool on) => copyWith(off: on ? ({...off}..remove(t)) : {...off, t});

  Map<String, Object?> toJson() => {
        'off': [for (final t in off) t.name],
        'quietFrom': quietFrom.hhmm,
        'quietTo': quietTo.hhmm,
        'sunriseOffsetMin': sunriseOffsetMin,
        'exactExplained': exactExplained,
        'permissionAsked': permissionAsked,
      };

  String encode() => jsonEncode(toJson());

  static NotificationPrefs decode(String? s) {
    if (s == null) return NotificationPrefs();
    try {
      final j = jsonDecode(s) as Map<String, dynamic>;
      return NotificationPrefs(
        off: {
          for (final n in (j['off'] as List? ?? const []))
            for (final t in NotifType.values)
              if (t.name == n) t,
        },
        quietFrom: ReminderTime.parse(j['quietFrom'] as String?) ?? const ReminderTime(22, 0),
        quietTo: ReminderTime.parse(j['quietTo'] as String?) ?? const ReminderTime(5, 0),
        sunriseOffsetMin: (j['sunriseOffsetMin'] as num?)?.toInt() ?? 0,
        exactExplained: j['exactExplained'] as bool? ?? false,
        permissionAsked: j['permissionAsked'] as bool? ?? false,
      );
    } catch (_) {
      return NotificationPrefs();
    }
  }
}

/// Default Sankalpam purpose for daily poojas.
const dailyPurpose = LocalizedText.bi(
  'for the grace of the Lord upon me and my family',
  'మమ సకుటుంబస్య శ్రీ స్వామి అనుగ్రహ సిద్ధ్యర్థం',
);
