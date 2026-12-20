import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:own/core/live_view.dart';
import 'package:own/core/loading.dart';
import 'package:own/core/theme.dart';
import 'package:own/features/visitors/day_visits.dart';
import 'package:own/features/visitors/visitors_chart.dart';
import 'package:own/features/visitors/visitors_controller.dart';

/// How many people visited the online shop, and where they came from.
class VisitorsPage extends StatelessWidget {
  const VisitorsPage({super.key});

  static void open() =>
      Get.to(() => const VisitorsPage(), routeName: '/visitors');

  @override
  Widget build(BuildContext context) {
    final visitors = Get.find<VisitorsController>();
    return Scaffold(
      appBar: AppBar(title: const Text('Website visitors')),
      body: LiveView(
        controller: visitors,
        builder: (counted) {
          if (counted.isEmpty) {
            return const EmptyMessage(
              icon: Icons.travel_explore_rounded,
              message: 'No visits counted yet',
            );
          }
          final month = visitors.last(VisitorsController.days);
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        _Total('Today', [visitors.today]),
                        const SizedBox(width: 12),
                        _Total('Last 7 days', visitors.last(7)),
                        const SizedBox(width: 12),
                        _Total('Last 30 days', month),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _DailyVisitors(days: month),
                    const SizedBox(height: 16),
                    _Sources(sources: month.sources),
                    const SizedBox(height: 14),
                    Text(
                      'A person counts once a day in each browser. Counting '
                      'since ${_longDate(counted.first.date)}.',
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  static String _longDate(DateTime date) =>
      DateFormat('d MMMM yyyy').format(date);
}

final _number = NumberFormat.decimalPattern();

class _Total extends StatelessWidget {
  final String title;
  final List<DayVisits> days;

  const _Total(this.title, this.days);

  @override
  Widget build(BuildContext context) {
    const small = TextStyle(color: AppColors.muted, fontSize: 12);
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, maxLines: 1, style: small),
              const SizedBox(height: 4),
              Text(
                _number.format(days.visitors),
                style: const TextStyle(
                  color: AppColors.navy,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text('${_number.format(days.views)} pages', style: small),
            ],
          ),
        ),
      ),
    );
  }
}

/// The daily numbers, as a chart or as a table.
class _DailyVisitors extends StatefulWidget {
  final List<DayVisits> days;

  const _DailyVisitors({required this.days});

  @override
  State<_DailyVisitors> createState() => _DailyVisitorsState();
}

class _DailyVisitorsState extends State<_DailyVisitors> {
  bool _isTable = false;

  @override
  Widget build(BuildContext context) {
    return _Section(
      title: 'Visitors per day',
      action: TextButton(
        onPressed: () => setState(() => _isTable = !_isTable),
        child: Text(_isTable ? 'Show chart' : 'Show table'),
      ),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        child: _isTable
            ? _DaysTable(days: widget.days)
            : VisitorsChart(days: widget.days),
      ),
    );
  }
}

class _DaysTable extends StatelessWidget {
  final List<DayVisits> days;

  const _DaysTable({required this.days});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: DataTable(
        headingRowHeight: 36,
        dataRowMinHeight: 32,
        dataRowMaxHeight: 32,
        columnSpacing: 20,
        horizontalMargin: 4,
        columns: const [
          DataColumn(label: Text('Day')),
          DataColumn(label: Text('Visitors'), numeric: true),
          DataColumn(label: Text('Pages'), numeric: true),
        ],
        rows: [
          for (final day in days.reversed)
            DataRow(
              cells: [
                DataCell(Text(DateFormat('EEE d MMM').format(day.date))),
                DataCell(Text(_number.format(day.visitors))),
                DataCell(Text(_number.format(day.views))),
              ],
            ),
        ],
      ),
    );
  }
}

class _Sources extends StatelessWidget {
  final List<MapEntry<String, int>> sources;

  const _Sources({required this.sources});

  static const _names = {
    'google': 'Google',
    'facebook': 'Facebook',
    'instagram': 'Instagram',
    'tiktok': 'TikTok',
    'whatsapp': 'WhatsApp',
    'direct': 'Typed the address or used a saved link',
    'other': 'Other websites',
  };

  @override
  Widget build(BuildContext context) {
    return _Section(
      title: 'Where they came from, last 30 days',
      child: Column(
        children: [
          for (final MapEntry(key: source, value: visitors) in sources)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _names[source] ?? source,
                          style: const TextStyle(color: AppColors.navy),
                        ),
                      ),
                      Text(
                        _number.format(visitors),
                        style: const TextStyle(
                          color: AppColors.navy,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  FractionallySizedBox(
                    // Next to the biggest, which is first.
                    widthFactor: visitors / sources.first.value,
                    child: Container(
                      height: 8,
                      decoration: const BoxDecoration(
                        color: AppColors.blue,
                        borderRadius: BorderRadius.horizontal(
                          right: Radius.circular(4),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final Widget? action;
  final Widget child;

  const _Section({required this.title, required this.child, this.action});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      color: AppColors.navy,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                ?action,
              ],
            ),
            const SizedBox(height: 14),
            child,
          ],
        ),
      ),
    );
  }
}
