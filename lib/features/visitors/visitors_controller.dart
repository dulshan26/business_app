import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:own/core/live_controller.dart';
import 'package:own/features/visitors/day_visits.dart';

/// The online shop's visitor counts of the last 30 days. The `recordVisit`
/// function writes them, one document per day.
class VisitorsController extends LiveController<List<DayVisits>> {
  VisitorsController({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance,
      super(const []);

  static const days = 30;

  final FirebaseFirestore _db;

  @override
  Stream<List<DayVisits>> watch() {
    final first = shopToday().subtract(const Duration(days: days - 1));
    return _db
        .collection('site_stats')
        .where(
          FieldPath.documentId,
          isGreaterThanOrEqualTo: DateFormat('yyyy-MM-dd').format(first),
        )
        .snapshots()
        .fromServer
        .map(
          (list) => [
            for (final day in list.docs)
              DayVisits.fromDocument(day.id, day.data()),
          ],
        );
  }

  DayVisits get today => _on(shopToday());

  /// The last [count] days, today last. A day without visits counts zero.
  List<DayVisits> last(int count) => [
    for (var ago = count - 1; ago >= 0; ago--)
      _on(shopToday().subtract(Duration(days: ago))),
  ];

  DayVisits _on(DateTime date) => value.firstWhere(
    (day) => day.date == date,
    orElse: () => DayVisits(date: date),
  );
}
