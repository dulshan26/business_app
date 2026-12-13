import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:own/api_handler/curfox_api_service.dart';

void main() {
  Future<String?> track(http.Response response) => http.runWithClient(
    () => CurfoxApiService.getCurrentStatus('CA1'),
    () => MockClient((request) async {
      expect(request.url.host, 'v1.api.curfox.com');
      expect(request.url.path, '/api/public/order/tracking-info');
      expect(jsonDecode(request.body), {'waybill_number': 'CA1'});
      return response;
    }),
  );

  http.Response timeline(List<Object> entries) => http.Response(
    jsonEncode({
      'data': {'timeline': entries},
    }),
    200,
  );

  test('getCurrentStatus reads the latest tracking status', () async {
    expect(
      await track(
        timeline([
          {
            'status': {'name': 'PICKED UP FROM MERCHANT'},
          },
          {
            'status': {'name': 'CONFIRMED'},
          },
        ]),
      ),
      'PICKED UP FROM MERCHANT',
    );
    expect(await track(timeline([])), isNull);
  });

  test('getCurrentStatus shows the reason Curfox gives', () {
    expect(
      track(http.Response('{"message":"The waybill does not exist"}', 400)),
      throwsA(
        isA<Exception>().having(
          (e) => '$e',
          'message',
          contains('The waybill does not exist'),
        ),
      ),
    );
  });

  test('errorMessage joins validation errors', () {
    expect(
      CurfoxApiService.errorMessage(
        422,
        '{"message":"m","errors":{"a":["One"],"b":["Two"]}}',
      ),
      'One\nTwo',
    );
    expect(CurfoxApiService.errorMessage(502, '<html>'), 'Curfox error 502');
  });
}
