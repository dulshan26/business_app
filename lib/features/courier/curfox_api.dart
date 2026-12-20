import 'dart:convert';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:http/http.dart' as http;
import 'package:own/core/parse.dart';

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
class CurfoxApi {
  static const region = 'asia-south1';
  static const _timeout = Duration(seconds: 60);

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

  static List<Map<String, dynamic>>? _cities;

  /// Every city as `id`, `name` and `state_name`, sorted by name. Asks the
  /// server once, then remembers the answer.
  static Future<List<Map<String, dynamic>>> cities() async {
    final known = _cities;
    if (known != null) return known;
    final result = await _call('curfoxCities');
    return _cities = asMaps(result['cities']);
  }

  static Future<Map<String, dynamic>> _call(
    String name, [
    Map<String, dynamic>? data,
  ]) async {
    try {
      final result = await FirebaseFunctions.instanceFor(region: region)
          .httpsCallable(name, options: HttpsCallableOptions(timeout: _timeout))
          .call<Map<Object?, Object?>>(data);
      return Map<String, dynamic>.from(result.data);
    } on FirebaseFunctionsException catch (error) {
      throw Exception(callError(name, error.code, error.message));
    }
  }

  /// Turns a failed call of the function [name] into words for staff.
  static String callError(String name, String code, String? message) {
    if (code == 'deadline-exceeded') {
      return 'The courier did not answer in time. The change may still have '
          'gone through, so check this order before trying again.';
    }
    final text = message?.trim() ?? '';
    // When the function never answered, the message is only the code and the
    // HTTP status, like 'internal [0]'. 0 means there was no connection.
    final isBare = RegExp(
      '^$code( \\[\\d+\\])?\$',
      caseSensitive: false,
    ).hasMatch(text);
    if (text.isNotEmpty && !isBare) return text;
    return text.endsWith('[0]') || code == 'unavailable'
        ? 'No connection to the courier service. Check the internet connection '
              'and try again.'
        : 'The courier service is not working right now. Try again later. '
              '($name: $code)';
  }

  /// Latest courier status of a waybill, or null when there is none yet.
  static Future<String?> trackingStatus(String waybill) async {
    final response = await http
        .post(
          Uri.parse(_trackingUrl),
          headers: const {
            'Accept': 'application/json',
            'Content-Type': 'application/json',
            'X-Tenant': _tenant,
          },
          body: jsonEncode({'waybill_number': waybill}),
        )
        .timeout(_timeout);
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
