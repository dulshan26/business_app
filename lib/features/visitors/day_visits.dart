import 'package:own/core/parse.dart';

/// The online shop's visitors on one day.
class DayVisits {
  /// Midnight of that day, in UTC so that days can be counted safely.
  final DateTime date;

  /// People who came that day, each counted once.
  final int visitors;

  /// Pages they opened.
  final int views;

  /// How many of the visitors came from each place, such as `google`.
  final Map<String, int> sources;

  const DayVisits({
    required this.date,
    this.visitors = 0,
    this.views = 0,
    this.sources = const {},
  });

  /// Reads `site_stats/{day}`, where the day is written like 2026-12-20.
  factory DayVisits.fromDocument(String day, Map<String, dynamic> data) {
    final sources = data['sources'];
    return DayVisits(
      date: DateTime.parse('${day}T00:00:00Z'),
      visitors: asInt(data['visitors']),
      views: asInt(data['views']),
      sources: {
        if (sources is Map)
          for (final entry in sources.entries)
            '${entry.key}': asInt(entry.value),
      },
    );
  }
}

/// Today in Sri Lanka, whose days the server counts by.
DateTime shopToday() {
  final now = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
  return DateTime.utc(now.year, now.month, now.day);
}

/// Totals over several days.
extension VisitTotals on Iterable<DayVisits> {
  int get visitors => fold(0, (sum, day) => sum + day.visitors);

  int get views => fold(0, (sum, day) => sum + day.views);

  /// Visitors per place, the biggest first.
  List<MapEntry<String, int>> get sources {
    final totals = <String, int>{};
    for (final day in this) {
      for (final MapEntry(:key, :value) in day.sources.entries) {
        totals.update(key, (sum) => sum + value, ifAbsent: () => value);
      }
    }
    return totals.entries.toList()..sort((a, b) => b.value - a.value);
  }
}
