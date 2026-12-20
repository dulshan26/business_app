import 'package:own/features/stock/item_model.dart';

/// One product, or one of its variants, in a sale.
class SaleLine {
  final String productId;
  final String name;
  final String? optionName;
  final String? variantName;
  final double price;

  /// How many were in stock when it was picked.
  final int inStock;
  int quantity;

  SaleLine({
    required this.productId,
    required this.name,
    required this.price,
    required this.inStock,
    this.optionName,
    this.variantName,
    this.quantity = 1,
  });

  /// A line for [item], or for one [variant] of its [option].
  factory SaleLine.of(
    ItemModel item, {
    StockOptionModel? option,
    ProductOptionVariantModel? variant,
  }) => SaleLine(
    productId: item.id,
    name: item.name,
    optionName: option?.name,
    variantName: variant?.name,
    price: variant?.price ?? item.price,
    inStock: variant?.stock ?? item.stock,
  );

  double get total => price * quantity;

  bool isSameProduct(SaleLine other) =>
      productId == other.productId &&
      optionName == other.optionName &&
      variantName == other.variantName;

  /// The fields stored in an order's `items` list.
  Map<String, dynamic> toItem() => {
    'id': productId,
    'name': name,
    'quantity': quantity,
    'price': price,
    'optionName': optionName,
    'variantName': variantName,
  };
}

/// The items of a sale that is being made.
class SaleCart {
  final List<SaleLine> lines = [];

  bool get isEmpty => lines.isEmpty;

  double get total => lines.fold(0, (sum, line) => sum + line.total);

  List<Map<String, dynamic>> toItems() =>
      lines.map((line) => line.toItem()).toList();

  /// Adds [line], or one more of it when it is already in the cart.
  void add(SaleLine line) {
    final same = lines.where(line.isSameProduct).firstOrNull;
    if (same == null) {
      lines.add(line);
    } else {
      same.quantity++;
    }
  }

  /// Takes one away, and drops the line when none are left.
  void removeOne(SaleLine line) {
    line.quantity--;
    if (line.quantity <= 0) lines.remove(line);
  }
}
