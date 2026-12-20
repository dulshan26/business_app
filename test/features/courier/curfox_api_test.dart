import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:own/features/courier/curfox_api.dart';

void main() {
  Future<String?> track(http.Response response) => http.runWithClient(
    () => CurfoxApi.trackingStatus('CA1'),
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

  test('trackingStatus reads the latest tracking status', () async {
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

  test('trackingStatus shows the reason Curfox gives', () {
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
      CurfoxApi.errorMessage(
        422,
        '{"message":"m","errors":{"a":["One"],"b":["Two"]}}',
      ),
      'One\nTwo',
    );
    expect(CurfoxApi.errorMessage(502, '<html>'), 'Curfox error 502');
  });

  test('callError says in plain words why a call failed', () {
    String reason(String code, [String? message]) =>
        CurfoxApi.callError('curfoxCities', code, message);

    expect(reason('internal', 'internal [0]'), startsWith('No connection'));
    expect(reason('unavailable'), startsWith('No connection'));
    expect(reason('internal', 'INTERNAL'), contains('curfoxCities: internal'));
    expect(reason('not-found', 'not-found [404]'), contains('not-found'));
    expect(reason('deadline-exceeded'), contains('check this order'));
    // What the courier or our own server says is shown as it is.
    expect(
      reason('already-exists', 'Already booked. Tracking number: CA1'),
      'Already booked. Tracking number: CA1',
    );
  });
}
