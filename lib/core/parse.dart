import 'package:cloud_firestore/cloud_firestore.dart';

/// Reads values from Firestore, where old records mix numbers and text.

int asInt(dynamic value) {
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

double asDouble(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? 0;
}

DateTime? asDate(dynamic value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  return null;
}

/// The maps inside a list field, or an empty list when it is missing.
List<Map<String, dynamic>> asMaps(dynamic value) {
  if (value is! Iterable) return [];
  return value
      .whereType<Map>()
      .map((entry) => Map<String, dynamic>.from(entry))
      .toList();
}
