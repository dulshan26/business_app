import 'dart:convert';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:http/http.dart' as http;

/// The order statuses a merchant can set on a Curfox order.
///
/// Curfox accepts CANCELLED only while an order is CONFIRMED (before pickup),
/// and RECEIVED FAILED ORDER only after it is returned to the merchant.
enum CurfoxMerchantStatus {
  cancelled('CANCELLED'),
  receivedFailedOrder('RECEIVED FAILED ORDER');

  const CurfoxMerchantStatus(this.label);

  final String label;
}

/// Courier calls. Everything that needs the merchant hash runs in Firebase
/// Functions (functions/curfox.js); only public tracking is called directly.
class CurfoxApiService {
  // v1 on purpose: the v2 host answers 500 when tracking real waybills.
  static const _trackingUrl =
      'https://v1.api.curfox.com/api/public/order/tracking-info';
  static const _tenant = 'royalexpress';

  /// Books the sale and saves the result on it. Returns `waybill`,
  /// `courierStatus`, and `reply` (Curfox's answer when no waybill was found).
  static Future<Map<String, dynamic>> createOrder({
    required String saleId,
    required String destinationCity,
    required String destinationState,
  }) => _call('curfoxCreateOrder', {
    'saleId': saleId,
    'destinationCity': destinationCity,
    'destinationState': destinationState,
  });

  /// Sets the courier status on Curfox and on the sale.
  static Future<void> updateOrderStatus({
    required String saleId,
    required CurfoxMerchantStatus status,
  }) => _call('curfoxSetStatus', {'saleId': saleId, 'status': status.label});

  /// Every city as `id`, `name` and `state_name`, sorted by name.
  static Future<List<Map<String, dynamic>>> fetchCities() async {
    final result = await _call('curfoxCities');
    return (result['cities'] as List)
        .map((city) => Map<String, dynamic>.from(city as Map))
        .toList();
  }

  static Future<Map<String, dynamic>> _call(
    String name, [
    Map<String, dynamic>? data,
  ]) async {
    try {
      final result = await FirebaseFunctions.instanceFor(
        region: 'asia-south1',
      ).httpsCallable(name).call<Map<Object?, Object?>>(data);
      return Map<String, dynamic>.from(result.data);
    } on FirebaseFunctionsException catch (e) {
      // A function that is missing or crashed only reports its bare code.
      final message = e.message?.trim() ?? '';
      throw Exception(
        message.isEmpty || message.toLowerCase() == e.code
            ? 'The courier service ($name) is not available (${e.code}). '
                  'Check that Firebase Functions are deployed.'
            : message,
      );
    }
  }

  /// Latest courier status of a waybill, or null when there is none yet.
  static Future<String?> getCurrentStatus(String waybill) async {
    final response = await http.post(
      Uri.parse(_trackingUrl),
      headers: const {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'X-Tenant': _tenant,
      },
      body: jsonEncode({'waybill_number': waybill}),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(errorMessage(response.statusCode, response.body));
    }

    final decoded = jsonDecode(response.body);
    final data = decoded is Map ? decoded['data'] : null;
    final timeline = data is Map ? data['timeline'] : null;
    if (timeline is! List) {
      throw const FormatException(
        'Curfox returned an invalid tracking response.',
      );
    }
    final latest = timeline.isEmpty ? null : timeline.first;
    final status = latest is Map ? latest['status'] : null;
    return status is Map ? status['name']?.toString() : null;
  }

  /// Turns a Curfox error body into one readable message.
  static String errorMessage(int statusCode, String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map) {
        final errors = decoded['errors'];
        if (errors is Map && errors.isNotEmpty) {
          return errors.values
              .expand((value) => value is List ? value : [value])
              .join('\n');
        }
        if (decoded['message'] != null) return decoded['message'].toString();
      }
    } on FormatException {
      // Not JSON: fall through to the generic message.
    }
    return 'Curfox error $statusCode';
  }
}
