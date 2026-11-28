import '../content/pack_repository.dart';

/// "Shiva" / "Ayyappa & Shiva" for the lock screen subtitle.
String godLabel(PackRepository repo, List<String> deityIds, String lang, {String fallback = 'Kalpam'}) {
  final names = [for (final id in deityIds) if (repo.deities[id] != null) repo.deities[id]!.name.of(lang)];
  if (names.isEmpty) return fallback;
  return names.take(2).join(' & ');
}
