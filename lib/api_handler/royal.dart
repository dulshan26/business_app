import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:own/api_handler/curfox_config.dart';

class CurfoxService {
  static String? _authToken;
  static String? _merchantBusinessId;

  static String get tenantId {
    return CurfoxConfig.tenant;
  }

  static String get merchantHashCode {
    return CurfoxConfig.hash.trim();
  }

  static String get authToken {
    final token = _authToken?.trim();
    if (token == null || token.isEmpty) {
      throw StateError('Curfox authentication token has not been generated.');
    }
    return _withoutBearerPrefix(token);
  }

  static String? get merchantBusinessId => _merchantBusinessId;

  static void setSessionCredentials({
    required String token,
    String? merchantBusinessId,
  }) {
    final normalizedToken = _withoutBearerPrefix(token);
    if (normalizedToken.isEmpty) {
      throw ArgumentError('Curfox token cannot be empty.');
    }

    _authToken = normalizedToken;
    final normalizedBusinessId = merchantBusinessId?.trim();
    if (normalizedBusinessId != null && normalizedBusinessId.isNotEmpty) {
      _merchantBusinessId = normalizedBusinessId;
    }
  }

  static Map<String, String> headers({String? token, String? tenant}) {
    final normalizedToken = _withoutBearerPrefix(token ?? authToken);
    final normalizedTenant = (tenant ?? tenantId).trim();
    if (normalizedToken.isEmpty || normalizedTenant.isEmpty) {
      throw StateError('Curfox authentication configuration is incomplete.');
    }
    return {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      'X-Tenant': normalizedTenant,
      'Authorization': 'Bearer $normalizedToken',
    };
  }

  static Map<String, String> tenantHeaders({String? tenant}) {
    final normalizedTenant = (tenant ?? tenantId).trim();
    if (normalizedTenant.isEmpty) {
      throw StateError('Curfox tenant ID is missing.');
    }
    return {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      'X-Tenant': normalizedTenant,
    };
  }

  static void logRequest({
    required String method,
    required Uri uri,
    required Map<String, String> headers,
    String? body,
  }) {
    if (!kDebugMode) return;

    final safeHeaders = <String, String>{
      for (final entry in headers.entries)
        entry.key: entry.key.toLowerCase() == 'authorization'
            ? 'Bearer [REDACTED]'
            : entry.value,
    };
    final queryParameters = uri.queryParameters;
    final safeUri = queryParameters.containsKey('hash')
        ? uri.replace(
            queryParameters: {...queryParameters, 'hash': '[REDACTED]'},
          )
        : uri;

    debugPrint(
      'Curfox request\n'
      '$method $safeUri\n'
      'Headers: $safeHeaders\n'
      'Body: ${body ?? '<none>'}',
    );
  }

  static String _withoutBearerPrefix(String token) {
    return token.trim().replaceFirst(
      RegExp(r'^Bearer\s+', caseSensitive: false),
      '',
    );
  }

  static Future<Map<String, dynamic>> ensureAuthToken({String? tenant}) async {
    final token = _authToken?.trim();
    final businessId = _merchantBusinessId?.trim();
    if (token != null &&
        token.isNotEmpty &&
        businessId != null &&
        businessId.isNotEmpty) {
      return {'auth_secret_18sb': token, 'merchant_business_id': businessId};
    }
    return generateToken(tenant: tenant);
  }

  /// Calls the Curfox Generate Token endpoint using the merchant hash code.
  static Future<Map<String, dynamic>> generateToken({
    String? hash,
    String? tenant,
  }) async {
    final useHash = (hash ?? merchantHashCode).trim();
    final useTenant = (tenant ?? tenantId).trim();
    final tokenUri = Uri.parse(
      '${CurfoxConfig.baseUrl}${CurfoxConfig.generateTokenPath}',
    ).replace(queryParameters: {'hash': useHash});

    final headers = {'Accept': 'application/json', 'X-Tenant': useTenant};
    logRequest(method: 'GET', uri: tokenUri, headers: headers);
    final response = await http.get(tokenUri, headers: headers);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        'Curfox token generation failed (${response.statusCode}): ${response.body}',
      );
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid token response from Curfox.');
    }

    final data = decoded['data'] is Map
        ? Map<String, dynamic>.from(decoded['data'] as Map)
        : decoded;
    final newToken =
        data['auth_secret_18sb']?.toString() ??
        data['token']?.toString() ??
        decoded['auth_secret_18sb']?.toString() ??
        decoded['token']?.toString();
    final merchantBusinessId =
        data['merchant_business_id']?.toString() ??
        decoded['merchant_business_id']?.toString();
    if (newToken == null ||
        newToken.isEmpty ||
        merchantBusinessId == null ||
        merchantBusinessId.isEmpty) {
      throw const FormatException(
        'Curfox token response is missing its token or merchant business ID.',
      );
    }
    setSessionCredentials(
      token: newToken,
      merchantBusinessId: merchantBusinessId,
    );
    return decoded;
  }

  Future<String?> getCurrentStatus(String waybill) async {
    final trackingUri = Uri.parse(
      '${CurfoxConfig.baseUrl}${CurfoxConfig.trackingInfoPath}',
    );
    final headers = {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      'X-Tenant': tenantId,
    };
    final body = jsonEncode({'waybill_number': waybill});
    logRequest(method: 'POST', uri: trackingUri, headers: headers, body: body);
    final response = await http.post(trackingUri, headers: headers, body: body);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        'Curfox tracking failed (${response.statusCode}): ${response.body}',
      );
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map ||
        decoded['data'] is! Map ||
        (decoded['data'] as Map)['timeline'] is! List) {
      throw const FormatException(
        'Curfox returned an invalid tracking response.',
      );
    }
    final timeline = (decoded['data'] as Map)['timeline'] as List;
    if (timeline.isEmpty ||
        timeline.first is! Map ||
        (timeline.first as Map)['status'] is! Map) {
      return null;
    }
    return ((timeline.first as Map)['status'] as Map)['name']?.toString();
  }
}
