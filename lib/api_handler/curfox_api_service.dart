import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:own/api_handler/curfox_config.dart';
import 'package:own/api_handler/royal.dart';

class CurfoxSingleOrderPayload {
  final int merchantBusinessId;
  final String originCityName;
  final String originStateName;
  final String? waybillNumber;
  final String orderNo;
  final String customerName;
  final String customerAddress;
  final String customerPhone;
  final String? customerSecondaryPhone;
  final String destinationCityName;
  final String destinationStateName;
  final num cod;
  final String? description;
  final num weight;
  final String? remark;

  CurfoxSingleOrderPayload({
    required this.merchantBusinessId,
    required this.originCityName,
    required this.originStateName,
    this.waybillNumber,
    required this.orderNo,
    required this.customerName,
    required this.customerAddress,
    required this.customerPhone,
    this.customerSecondaryPhone,
    required this.destinationCityName,
    required this.destinationStateName,
    required this.cod,
    this.description,
    required this.weight,
    this.remark,
  });

  Map<String, dynamic> toJson() {
    final trimmedWaybill = waybillNumber?.trim();
    final trimmedSecondaryPhone = customerSecondaryPhone?.trim();
    final trimmedDescription = description?.trim();
    final trimmedRemark = remark?.trim();

    return {
      'general_data': {
        'merchant_business_id': merchantBusinessId,
        'origin_city_name': originCityName.trim(),
        'origin_state_name': originStateName.trim(),
      },
      'order_data': [
        {
          if (trimmedWaybill != null && trimmedWaybill.isNotEmpty)
            'waybill_number': trimmedWaybill,
          'order_no': orderNo.trim(),
          'customer_name': customerName.trim(),
          'customer_address': customerAddress.trim(),
          'customer_phone': customerPhone.trim(),
          if (trimmedSecondaryPhone != null && trimmedSecondaryPhone.isNotEmpty)
            'customer_secondary_phone': trimmedSecondaryPhone,
          'destination_city_name': destinationCityName.trim(),
          'destination_state_name': destinationStateName.trim(),
          'cod': cod,
          'weight': weight,
          if (trimmedDescription != null && trimmedDescription.isNotEmpty)
            'description': trimmedDescription,
          if (trimmedRemark != null && trimmedRemark.isNotEmpty)
            'remark': trimmedRemark,
        },
      ],
    };
  }
}

/// The order statuses a merchant can set on a Curfox order.
///
/// Curfox accepts CANCELLED only while an order is CONFIRMED (before pickup),
/// and RECEIVED FAILED ORDER only after it is returned to the merchant.
/// CONFIRMED is left out: it is only reachable from DRAFT.
enum CurfoxMerchantStatus {
  cancelled('key_3', 'CANCELLED'),
  receivedFailedOrder('key_21', 'RECEIVED FAILED ORDER');

  const CurfoxMerchantStatus(this.key, this.label);

  final String key;
  final String label;
}

class CurfoxApiService {
  static Future<Map<String, dynamic>> createSingleOrder({
    required CurfoxSingleOrderPayload payload,
    String? token,
    String? tenant,
  }) async {
    final useTenant = (tenant ?? CurfoxService.tenantId).trim();
    final normalizedToken = token?.trim();
    if (normalizedToken != null && normalizedToken.isNotEmpty) {
      CurfoxService.setSessionCredentials(
        token: normalizedToken,
        merchantBusinessId: payload.merchantBusinessId.toString(),
      );
    } else {
      await CurfoxService.ensureAuthToken(tenant: useTenant);
    }

    final response = await _send(
      'POST',
      Uri.parse('${CurfoxConfig.baseUrl}${CurfoxConfig.singleOrderPath}'),
      tenant: useTenant,
      body: payload.toJson(),
    );

    // The order exists by now, so an unexpected body must not look like a
    // failure: retrying would book a second delivery.
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) return decoded;
      return {'data': decoded};
    } on FormatException {
      return const {'data': null};
    }
  }

  /// Sets the courier status of the given waybills on Curfox.
  static Future<void> updateOrderStatus({
    required List<String> waybillNumbers,
    required CurfoxMerchantStatus status,
  }) async {
    final waybills = waybillNumbers
        .map((waybill) => waybill.trim())
        .where((waybill) => waybill.isNotEmpty)
        .toList();
    if (waybills.isEmpty) {
      throw ArgumentError('At least one waybill number is required.');
    }
    await CurfoxService.ensureAuthToken();
    await _send(
      'POST',
      Uri.parse('${CurfoxConfig.baseUrl}${CurfoxConfig.statusUpdatePath}'),
      body: {
        'waybill_numbers': waybills,
        'status_key': status.key,
        'other_details': <String, dynamic>{},
      },
    );
  }

  /// Fetches every city with its state, sorted by city name.
  ///
  /// The state endpoint embeds each state's cities, so this takes a couple of
  /// requests. The city endpoint is fixed at 15 rows a page (about 195 pages).
  static Future<List<Map<String, dynamic>>> fetchCities() async {
    await CurfoxService.ensureAuthToken();
    final cities = <Map<String, dynamic>>[];
    var page = 1;
    var lastPage = 1;

    do {
      final response = await _send(
        'GET',
        Uri.parse(
          '${CurfoxConfig.baseUrl}${CurfoxConfig.statePath}?page=$page',
        ),
      );
      final decoded = jsonDecode(response.body);
      if (decoded is! Map || decoded['data'] is! List) {
        throw const FormatException('Invalid Curfox state list response.');
      }
      for (final state in (decoded['data'] as List).whereType<Map>()) {
        final stateName = state['name']?.toString() ?? '';
        final stateCities = state['cities'];
        if (stateName.isEmpty || stateCities is! List) continue;
        for (final city in stateCities.whereType<Map>()) {
          final cityName = city['name']?.toString() ?? '';
          if (cityName.isEmpty || city['is_active'] == false) continue;
          cities.add({
            'id': city['id'],
            'name': cityName,
            'state_name': stateName,
          });
        }
      }
      final meta = decoded['meta'];
      if (meta is Map) {
        lastPage = int.tryParse(meta['last_page'].toString()) ?? lastPage;
      }
      page++;
    } while (page <= lastPage);

    if (cities.isEmpty) {
      throw const FormatException('Curfox returned no cities.');
    }
    cities.sort((a, b) => (a['name'] as String).compareTo(b['name'] as String));
    return cities;
  }

  /// Sends an authenticated request, renewing an expired token once.
  static Future<http.Response> _send(
    String method,
    Uri uri, {
    String? tenant,
    Map<String, dynamic>? body,
  }) async {
    final encodedBody = body == null ? null : jsonEncode(body);

    Future<http.Response> attempt() {
      final headers = CurfoxService.headers(tenant: tenant);
      CurfoxService.logRequest(
        method: method,
        uri: uri,
        headers: headers,
        body: encodedBody,
      );
      return method == 'GET'
          ? http.get(uri, headers: headers)
          : http.post(uri, headers: headers, body: encodedBody);
    }

    var response = await attempt();
    if (response.statusCode == 401) {
      await CurfoxService.generateToken(tenant: tenant);
      response = await attempt();
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(errorMessage(response.statusCode, response.body));
    }
    return response;
  }

  static String? extractWaybill(Map<String, dynamic> response) {
    final found = _findWaybill(response);
    if (found != null) return found;

    final data = response['data'];
    final first = data is List && data.isNotEmpty ? data.first : data;
    return first is String && first.trim().isNotEmpty ? first.trim() : null;
  }

  static String? _findWaybill(dynamic node) {
    if (node is Map) {
      for (final key in const ['waybill_number', 'waybill_no', 'waybill']) {
        final value = node[key];
        if ((value is String || value is num) &&
            value.toString().trim().isNotEmpty) {
          return value.toString().trim();
        }
      }
    }
    final children = node is Map
        ? node.values
        : node is List
        ? node
        : const [];
    for (final child in children) {
      final found = _findWaybill(child);
      if (found != null) return found;
    }
    return null;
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
