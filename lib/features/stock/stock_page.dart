import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:own/core/money.dart';
import 'package:own/core/confirm.dart';
import 'package:own/core/live_view.dart';
import 'package:own/core/loading.dart';
import 'package:own/core/photo.dart';
import 'package:own/core/search_field.dart';
import 'package:own/core/theme.dart';
import 'package:own/features/stock/item_model.dart';
import 'package:own/features/stock/stock_controller.dart';
import 'package:own/features/stock/stock_edit_page.dart';
import 'package:own/features/stock/stock_history_page.dart';
import 'package:own/features/stock/stock_in_out_dialog.dart';

/// Every stock item. Tap one to see its variants and change its stock.
class StockPage extends StatefulWidget {
  const StockPage({super.key});

  static void open() => Get.to(() => const StockPage(), routeName: '/stock');

  @override
  State<StockPage> createState() => _StockPageState();
}

class _StockPageState extends State<StockPage> {
  final _stock = Get.find<StockController>();
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Stock'),
        actions: [
          TextButton.icon(
            onPressed: StockEditPage.open,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add item'),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(14),
                child: SearchField(
                  hint: 'Search name or ID',
                  onChanged: (text) => setState(() => _query = text),
                ),
              ),
              Expanded(
                child: LiveView(
                  controller: _stock,
                  builder: (_) {
                    final items = _stock.search(_query);
                    if (items.isEmpty) {
                      return const EmptyMessage(
                        icon: Icons.inventory_2_outlined,
                        message: 'No matching items',
                      );
                    }
                    return ListView.separated(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) => _StockCard(
                        key: ValueKey(items[index]['id']),
                        data: items[index],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StockCard extends StatelessWidget {
  final Map<String, dynamic> data;

  const _StockCard({super.key, required this.data});

  Future<void> _remove(BuildContext context, ItemModel item) async {
    final sure = await confirm(
      context,
      title: 'Remove this item?',
      message: '"${item.name}" is removed from stock for good.',
      action: 'Remove',
    );
    if (sure) {
      await Get.find<StockController>().delete(id: item.id, name: item.name);
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = ItemModel.fromMap(data);
    final mainPhoto = data['main_image']?.toString() ?? '';
    final photo = mainPhoto.isNotEmpty ? mainPhoto : item.images.firstOrNull;
    final isOut = item.stock <= 0;
    final stockColor = isOut ? AppColors.red : AppColors.blue;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        leading: GestureDetector(
          onTap: photo == null || photo.isEmpty
              ? null
              : () => showPhoto(context, url: photo, title: item.name),
          child: Photo(
            url: photo,
            width: 52,
            height: 52,
            emptyIcon: Icons.inventory_2_outlined,
          ),
        ),
        title: Text(
          item.name,
          style: const TextStyle(
            color: AppColors.navy,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(
          '${money(item.price)}\nID: ${item.id}',
          style: const TextStyle(color: AppColors.muted, fontSize: 12),
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: stockColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            isOut ? 'Out of stock' : '${item.stock} in stock',
            style: TextStyle(
              color: stockColor,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        children: [
          if (item.hasVariants) _Variants(item: item),
          const Divider(height: 18, color: AppColors.line),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.green,
                  ),
                  onPressed: () =>
                      showStockInOutDialog(context, item: item, isIn: true),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Stock in'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: AppColors.red),
                  onPressed: isOut
                      ? null
                      : () => showStockInOutDialog(
                          context,
                          item: item,
                          isIn: false,
                        ),
                  icon: const Icon(Icons.remove_rounded),
                  label: const Text('Stock out'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.center,
            children: [
              TextButton.icon(
                onPressed: () =>
                    StockHistoryPage.open(productId: item.id, name: item.name),
                icon: const Icon(Icons.history_rounded, size: 18),
                label: const Text('History'),
              ),
              TextButton.icon(
                onPressed: () => StockEditPage.open(data),
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Edit'),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: AppColors.red),
                onPressed: () => _remove(context, item),
                icon: const Icon(Icons.delete_outline, size: 18),
                label: const Text('Remove'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Variants extends StatelessWidget {
  final ItemModel item;

  const _Variants({required this.item});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final option in item.options)
          for (final variant in option.variants)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${option.name}: ${variant.name}',
                      style: const TextStyle(color: AppColors.navy),
                    ),
                  ),
                  Text(
                    '${variant.stock} in stock',
                    style: TextStyle(
                      color: variant.stock > 0 ? AppColors.body : AppColors.red,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Text(
                    money(variant.price ?? item.price),
                    style: const TextStyle(
                      color: AppColors.navy,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
      ],
    );
  }
}
