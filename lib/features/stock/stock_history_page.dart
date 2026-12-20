import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:own/core/live_controller.dart';
import 'package:own/core/live_view.dart';
import 'package:own/core/loading.dart';
import 'package:own/core/parse.dart';
import 'package:own/core/theme.dart';
import 'package:own/features/stock/stock_controller.dart';

/// The stock moves of one item. Closed again when its page closes.
class StockHistoryController
    extends LiveController<List<Map<String, dynamic>>> {
  StockHistoryController(this.productId) : super(const []);

  final String productId;

  @override
  Stream<List<Map<String, dynamic>>> watch() =>
      Get.find<StockController>().service.watchHistory(productId);
}

class StockHistoryPage extends StatelessWidget {
  final String productId;
  final String name;

  const StockHistoryPage({
    super.key,
    required this.productId,
    required this.name,
  });

  static void open({required String productId, required String name}) => Get.to(
    () => StockHistoryPage(productId: productId, name: name),
    routeName: '/stock/history',
  );

  @override
  Widget build(BuildContext context) {
    final history = Get.put(StockHistoryController(productId), tag: productId);
    return Scaffold(
      appBar: AppBar(title: Text('$name history')),
      body: LiveView(
        controller: history,
        builder: (moves) => moves.isEmpty
            ? const EmptyMessage(
                icon: Icons.history_rounded,
                message: 'No stock changes yet',
              )
            : Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: ListView.separated(
                    padding: const EdgeInsets.all(14),
                    itemCount: moves.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, index) => _MoveCard(move: moves[index]),
                  ),
                ),
              ),
      ),
    );
  }
}

class _MoveCard extends StatelessWidget {
  final Map<String, dynamic> move;

  const _MoveCard({required this.move});

  @override
  Widget build(BuildContext context) {
    final (title, sign, icon, color) = switch (move['type']) {
      'in' => ('Stock in', '+', Icons.south_rounded, AppColors.green),
      'out' => ('Stock out', '−', Icons.north_rounded, AppColors.red),
      _ => ('Details edited', '', Icons.edit_outlined, AppColors.blue),
    };
    final note = move['note']?.toString().trim() ?? '';
    final variant = move['variant_name'];
    final time = asDate(move['timestamp']);
    const small = TextStyle(color: AppColors.muted, fontSize: 12);
    // Not a ListTile: that one cuts off what is taller than two lines.
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: color.withValues(alpha: 0.1),
              foregroundColor: color,
              child: Icon(icon, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    variant == null
                        ? title
                        : '$title · ${move['option_name']}: $variant',
                    style: const TextStyle(
                      color: AppColors.navy,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      if (note.isNotEmpty) note,
                      if (time != null)
                        DateFormat('d MMM yyyy, h:mm a').format(time),
                    ].join('\n'),
                    style: small,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (sign.isNotEmpty)
                  Text(
                    // Old sales were logged with a negative quantity.
                    '$sign${asInt(move['quantity']).abs()}',
                    style: TextStyle(
                      color: color,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                if (variant != null)
                  Text(
                    'Variant: ${move['variant_balance_after']}',
                    style: small,
                  ),
                // Some old entries did not store what was left.
                if (move['balance_after'] != null)
                  Text('Left: ${move['balance_after']}', style: small),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
