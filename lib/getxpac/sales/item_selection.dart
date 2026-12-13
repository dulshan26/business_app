/// The option and variant a customer chose for a sales item, as text.
///
/// Items saved by the admin sales page use `optionName` / `variantName`
/// (or the snake_case forms); online orders use `selectedAttributes`.
/// Returns an empty string for an item with no selection.
String itemSelectionLabel(
  Map<String, dynamic> item, {
  String separator = ' · ',
}) {
  String? clean(dynamic value) {
    final text = value?.toString().trim();
    return text == null || text.isEmpty ? null : text;
  }

  final optionName = clean(item['optionName'] ?? item['option_name']);
  final variantName = clean(item['variantName'] ?? item['variant_name']);
  if (optionName != null || variantName != null) {
    return [
      if (optionName != null) 'Option: $optionName',
      if (variantName != null) 'Variant: $variantName',
    ].join(separator);
  }

  final attributes = item['selectedAttributes'] ?? item['attributes'];
  if (attributes is Map && attributes.isNotEmpty) {
    return attributes.entries
        .where((entry) => clean(entry.value) != null)
        .map((entry) => '${entry.key}: ${clean(entry.value)}')
        .join(separator);
  }
  return '';
}
