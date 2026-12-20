import 'dart:math';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:own/core/theme.dart';
import 'package:own/features/visitors/day_visits.dart';

/// One bar per day. Point at a bar, or tap it, for its numbers.
class VisitorsChart extends StatelessWidget {
  final List<DayVisits> days;

  const VisitorsChart({super.key, required this.days});

  static const _labels = TextStyle(color: AppColors.muted, fontSize: 11);
  static const double _labelHeight = 16;
  static const double _axisWidth = 40;

  /// The numbers on the left axis: round steps from 0 to above [highest].
  static List<int> ticksFor(int highest) {
    var step = 1;
    while (step * 4 < highest) {
      final digits = '$step';
      // 1, 2, 5, 10, 20, 50, 100…
      step = digits.startsWith('2') ? step ~/ 2 * 5 : step * 2;
    }
    final count = max(1, (highest / step).ceil());
    return [for (var i = 0; i <= count; i++) i * step];
  }

  @override
  Widget build(BuildContext context) {
    final ticks = ticksFor(days.map((day) => day.visitors).reduce(max));
    final number = NumberFormat.decimalPattern();
    final date = DateFormat('d MMM');
    return Column(
      children: [
        SizedBox(
          height: 200,
          child: Stack(
            children: [
              Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (final tick in ticks.reversed)
                    SizedBox(
                      height: _labelHeight,
                      child: Row(
                        children: [
                          SizedBox(
                            width: _axisWidth,
                            child: Text(number.format(tick), style: _labels),
                          ),
                          const Expanded(
                            child: Divider(height: 1, color: AppColors.line),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              Padding(
                // The bars stand between the top line and the bottom line.
                padding: const EdgeInsets.only(
                  left: _axisWidth,
                  top: _labelHeight / 2,
                  bottom: _labelHeight / 2,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final day in days)
                      Expanded(
                        child: _DayBar(
                          day: day,
                          height: day.visitors / ticks.last,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: _axisWidth, top: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(date.format(days.first.date), style: _labels),
              Text(date.format(days[days.length ~/ 2].date), style: _labels),
              const Text('Today', style: _labels),
            ],
          ),
        ),
      ],
    );
  }
}

class _DayBar extends StatefulWidget {
  final DayVisits day;

  /// From 0 to 1, where 1 reaches the top line.
  final double height;

  const _DayBar({required this.day, required this.height});

  @override
  State<_DayBar> createState() => _DayBarState();
}

class _DayBarState extends State<_DayBar> {
  bool _isPointedAt = false;

  @override
  Widget build(BuildContext context) {
    final day = widget.day;
    final number = NumberFormat.decimalPattern();
    return Tooltip(
      triggerMode: TooltipTriggerMode.tap,
      waitDuration: Duration.zero,
      verticalOffset: 12,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.navy,
        borderRadius: BorderRadius.circular(8),
      ),
      richMessage: TextSpan(
        text: '${number.format(day.visitors)} visitors\n',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 14,
          fontWeight: FontWeight.w800,
        ),
        children: [
          TextSpan(
            text:
                '${number.format(day.views)} pages opened\n'
                '${DateFormat('EEEE d MMMM').format(day.date)}',
            style: const TextStyle(
              color: Color(0xFFC7D3E5),
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
      child: MouseRegion(
        onEnter: (_) => setState(() => _isPointedAt = true),
        onExit: (_) => setState(() => _isPointedAt = false),
        child: ColoredBox(
          color: _isPointedAt ? const Color(0x0F4269B2) : Colors.transparent,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: FractionallySizedBox(
              heightFactor: widget.height,
              child: Container(
                constraints: const BoxConstraints(maxWidth: 24),
                margin: const EdgeInsets.symmetric(horizontal: 1.5),
                decoration: const BoxDecoration(
                  color: AppColors.blue,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(4)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
