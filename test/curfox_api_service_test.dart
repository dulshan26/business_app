import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:own/api_handler/curfox_api_service.dart';
import 'package:own/api_handler/curfox_config.dart';
import 'package:own/api_handler/royal.dart';

void main() {
  test('Curfox endpoint paths append the API prefix only once', () {
    expect(
      Uri.parse('${CurfoxConfig.baseUrl}${CurfoxConfig.singleOrderPath}').path,
      '/api/public/merchant/order/single',
    );
    expect(
      Uri.parse('${CurfoxConfig.baseUrl}${CurfoxConfig.bulkOrderPath}').path,
      '/api/public/merchant/order/bulk',
    );
    expect(
      Uri.parse('${CurfoxConfig.baseUrl}${CurfoxConfig.trackingInfoPath}').path,
      '/api/public/order/tracking-info',
    );
    expect(
      Uri.parse(
        '${CurfoxConfig.baseUrl}${CurfoxConfig.generateTokenPath}',
      ).path,
      '/api/staff/merchant/business/test-intergration',
    );
  });

  test('request diagnostics redact tokens and token-query hashes', () {
    final loggedMessages = <String>[];
    final previousDebugPrint = debugPrint;
    debugPrint = (message, {wrapWidth}) {
      loggedMessages.add(message ?? '');
    };

    try {
      CurfoxService.logRequest(
        method: 'GET',
        uri: Uri.parse('https://api.example.test/api/token?hash=secret-hash'),
        headers: {
          'Authorization': 'Bearer secret-token',
          'X-Tenant': 'test-tenant',
        },
        body: '{"sample":"value"}',
      );
    } finally {
      debugPrint = previousDebugPrint;
    }

    final log = loggedMessages.join('\n');
    expect(log, contains('GET https://api.example.test/api/token'));
    expect(log, contains('Bearer [REDACTED]'));
    expect(log, contains('hash=%5BREDACTED%5D'));
    expect(log, contains('{"sample":"value"}'));
    expect(log, isNot(contains('secret-token')));
    expect(log, isNot(contains('secret-hash')));
  });

  group('CurfoxSingleOrderPayload', () {
    test(
      'serializes a flat single-order payload and omits blank optionals',
      () {
        final payload = CurfoxSingleOrderPayload(
          merchantBusinessId: 42,
          originCityName: ' Kotte ',
          originStateName: ' Colombo ',
          waybillNumber: ' ',
          orderNo: ' ORD-1 ',
          customerName: ' Customer ',
          customerAddress: ' Address ',
          customerPhone: ' 0770000000 ',
          customerSecondaryPhone: ' ',
          destinationCityName: ' City ',
          destinationStateName: ' State ',
          cod: 1200,
          description: ' ',
          weight: 1,
          remark: ' ',
        );

        expect(payload.toJson(), {
          'general_data': {
            'merchant_business_id': 42,
            'origin_city_name': 'Kotte',
            'origin_state_name': 'Colombo',
          },
          'order_data': [
            {
              'order_no': 'ORD-1',
              'customer_name': 'Customer',
              'customer_address': 'Address',
              'customer_phone': '0770000000',
              'destination_city_name': 'City',
              'destination_state_name': 'State',
              'cod': 1200,
              'weight': 1,
            },
          ],
        });
      },
    );

    test('trims and includes populated optional fields', () {
      final payload = CurfoxSingleOrderPayload(
        merchantBusinessId: 42,
        originCityName: 'Kotte',
        originStateName: 'Colombo',
        waybillNumber: ' WB-1 ',
        orderNo: 'ORD-1',
        customerName: 'Customer',
        customerAddress: 'Address',
        customerPhone: '0770000000',
        customerSecondaryPhone: ' 0710000000 ',
        destinationCityName: 'City',
        destinationStateName: 'State',
        cod: 1200,
        description: ' Fragile ',
        weight: 1,
        remark: ' Call first ',
      );

      final order = (payload.toJson()['order_data'] as List).single as Map;
      expect(order, containsPair('waybill_number', 'WB-1'));
      expect(order, containsPair('customer_secondary_phone', '0710000000'));
      expect(order, containsPair('description', 'Fragile'));
      expect(order, containsPair('remark', 'Call first'));
    });
  });

  test('token request sends the provided hash', () async {
    late http.Request sent;
    await http.runWithClient(
      () => CurfoxService.generateToken(hash: 'test-merchant-hash'),
      () => MockClient((request) async {
        sent = request;
        return http.Response('{"token":"t","merchant_business_id":"42"}', 200);
      }),
    );
    expect(sent.url.queryParameters['hash'], 'test-merchant-hash');
    expect(CurfoxService.merchantBusinessId, '42');
  });

  test('fetchCities reads every state page', () async {
    CurfoxService.setSessionCredentials(token: 't', merchantBusinessId: '42');
    final cities = await http.runWithClient(
      CurfoxApiService.fetchCities,
      () => MockClient((request) async {
        final page = request.url.queryParameters['page'];
        return http.Response(
          jsonEncode({
            'data': [
              {
                'name': 'State $page',
                'cities': [
                  {'id': int.parse(page!), 'name': 'City $page'},
                  {'id': 99, 'name': 'Closed', 'is_active': false},
                ],
              },
            ],
            'meta': {'last_page': 2},
          }),
          200,
        );
      }),
    );
    expect(cities, [
      {'id': 1, 'name': 'City 1', 'state_name': 'State 1'},
      {'id': 2, 'name': 'City 2', 'state_name': 'State 2'},
    ]);
  });

  test('updateOrderStatus renews an expired token and sends the key', () async {
    CurfoxService.setSessionCredentials(token: 'old', merchantBusinessId: '42');
    final posts = <http.Request>[];
    await http.runWithClient(
      () => CurfoxApiService.updateOrderStatus(
        waybillNumbers: [' WB1 '],
        status: CurfoxMerchantStatus.cancelled,
      ),
      () => MockClient((request) async {
        if (request.method == 'GET') {
          return http.Response(
            '{"token":"new","merchant_business_id":"42"}',
            200,
          );
        }
        posts.add(request);
        return http.Response('{}', posts.length == 1 ? 401 : 200);
      }),
    );
    expect(posts, hasLength(2));
    expect(posts.last.headers['Authorization'], 'Bearer new');
    expect(posts.last.url.path, '/api/merchant/order/status-update');
    expect(jsonDecode(posts.last.body), {
      'waybill_numbers': ['WB1'],
      'status_key': 'key_3',
      'other_details': {},
    });
  });

  test('extractWaybill handles the plausible response shapes', () {
    for (final response in <Map<String, dynamic>>[
      {
        'data': [
          {'waybill_number': 'CA1'},
        ],
      },
      {
        'data': {'waybill_number': 'CA1'},
      },
      {
        'data': ['CA1'],
      },
      {'data': 'CA1'},
      {
        'data': {
          'order': {'waybill_number': 'CA1'},
        },
      },
      {'waybill_number': 'CA1'},
    ]) {
      expect(CurfoxApiService.extractWaybill(response), 'CA1');
    }
    expect(CurfoxApiService.extractWaybill({'message': 'ok'}), isNull);
  });

  test('errorMessage shows Curfox validation messages', () {
    expect(
      CurfoxApiService.errorMessage(
        422,
        '{"message":"m","errors":{"a":["One"],"b":["Two"]}}',
      ),
      'One\nTwo',
    );
    expect(
      CurfoxApiService.errorMessage(
        422,
        '{"message":"Invalid waybill number"}',
      ),
      'Invalid waybill number',
    );
    expect(CurfoxApiService.errorMessage(502, '<html>'), 'Curfox error 502');
  });

  test('getCurrentStatus reads the latest tracking status', () async {
    Future<String?> track(Object timeline) => http.runWithClient(
      () => CurfoxService().getCurrentStatus('CA1'),
      () => MockClient((request) async {
        expect(jsonDecode(request.body), {'waybill_number': 'CA1'});
        return http.Response(
          jsonEncode({
            'data': {'timeline': timeline},
          }),
          200,
        );
      }),
    );
    expect(
      await track([
        {
          'status': {'name': 'PICKED UP FROM MERCHANT'},
        },
        {
          'status': {'name': 'CONFIRMED'},
        },
      ]),
      'PICKED UP FROM MERCHANT',
    );
    expect(await track([]), isNull);
  });
}
