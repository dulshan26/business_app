import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:own/features/visitors/day_visits.dart';
import 'package:own/features/visitors/visitors_chart.dart';
import 'package:own/features/visitors/visitors_controller.dart';

void main() {
  test('reads the counted days and fills the empty ones with zero', () async {
    final db = FakeFirebaseFirestore();
    String day(int daysAgo) => DateFormat(
      'yyyy-MM-dd',
    ).format(shopToday().subtract(Duration(days: daysAgo)));
    await db.doc('site_stats/${day(0)}').set({
      'visitors': 3,
      'views': 9,
      'sources': {'google': 2, 'direct': 1},
    });
    await db.doc('site_stats/${day(2)}').set({
      'visitors': 4,
      'views': 5,
      'sources': {'direct': 4},
    });
    await db.doc('site_stats/${day(45)}').set({'visitors': 100, 'views': 100});

    final visitors = VisitorsController(firestore: db)..onInit();
    await pumpEventQueue();

    expect(visitors.today.visitors, 3);
    expect(visitors.last(3).map((day) => day.visitors), [4, 0, 3]);
    expect(visitors.last(30), hasLength(30));
    expect(visitors.last(30).visitors, 7);
    expect(visitors.last(30).views, 14);
    expect(
      visitors
          .last(30)
          .sources
          .map((source) => '${source.key} ${source.value}'),
      ['direct 5', 'google 2'],
    );
    visitors.onClose();
  });

  test('the chart axis uses round numbers', () {
    expect(VisitorsChart.ticksFor(0), [0, 1]);
    expect(VisitorsChart.ticksFor(3), [0, 1, 2, 3]);
    expect(VisitorsChart.ticksFor(7), [0, 2, 4, 6, 8]);
    expect(VisitorsChart.ticksFor(45), [0, 20, 40, 60]);
    expect(VisitorsChart.ticksFor(180), [0, 50, 100, 150, 200]);
    expect(VisitorsChart.ticksFor(1234), [0, 500, 1000, 1500]);
  });
}
