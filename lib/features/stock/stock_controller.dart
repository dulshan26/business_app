import 'package:own/core/background_save.dart';
import 'package:own/core/live_controller.dart';
import 'package:own/features/stock/stock_service.dart';

/// The live stock list, and what staff can do to an item.
class StockController extends LiveController<List<Map<String, dynamic>>> {
  StockController({StockService? service})
    : service = service ?? StockService(),
      super(const []);

  final StockService service;

  @override
  Stream<List<Map<String, dynamic>>> watch() => service.watchItems();

  /// The items whose name or ID contains [query].
  List<Map<String, dynamic>> search(String query) {
    final text = query.trim().toLowerCase();
    if (text.isEmpty) return value;
    return value
        .where(
          (item) =>
              item['item_name'].toString().toLowerCase().contains(text) ||
              item['id'].toString().toLowerCase().contains(text),
        )
        .toList();
  }

  Future<void> delete({required String id, required String name}) =>
      saveInBackground(
        () => service.deleteItem(id),
        saving: 'Removing item…',
        saved: '$name removed',
        failed: '$name not removed',
      );
}
