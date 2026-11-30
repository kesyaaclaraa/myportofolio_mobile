import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:myportofolio_mobile/models/education.dart';
import 'package:myportofolio_mobile/services/api_client.dart';

void main() {
  late List<http.Request> requests;

  ApiClient clientReturning(int status, [Object? body]) {
    requests = [];
    return ApiClient(
      baseUrl: 'http://api.test',
      client: MockClient((request) async {
        requests.add(request);
        return http.Response(body == null ? '' : jsonEncode(body), status);
      }),
    );
  }

  const education = Education(
    institution: 'UI',
    program: 'Ilmu Komputer',
    startYear: 2025,
    endYear: 2025,
  );

  test('getEducations sends no token and parses the list', () async {
    final api = clientReturning(200, [
      {
        'id': 'e1',
        'institution': 'UI',
        'program': 'Ilmu Komputer',
        'start_year': 2025,
        'end_year': 2025,
      },
    ]);
    final result = await api.getEducations();
    expect(result.single.id, 'e1');
    expect(result.single.program, 'Ilmu Komputer');
    expect(requests.single.url.toString(), 'http://api.test/api/v1/education/');
    expect(requests.single.headers['Authorization'], isNull);
  });

  test('createEducation POSTs JSON with the token', () async {
    final api = clientReturning(201, {'id': 'new', ...education.toJson()});
    final created = await api.createEducation(education, token: 'abc');
    expect(created.id, 'new');
    final request = requests.single;
    expect(request.method, 'POST');
    expect(request.headers['Authorization'], 'Token abc');
    expect(request.headers['Content-Type'], startsWith('application/json'));
    expect(jsonDecode(request.body), education.toJson());
  });

  test('deleteEducation sends DELETE to the detail URL', () async {
    final api = clientReturning(204);
    await api.deleteEducation('e1', token: 'abc');
    expect(requests.single.method, 'DELETE');
    expect(requests.single.url.path, '/api/v1/education/e1/');
    expect(requests.single.headers['Authorization'], 'Token abc');
  });

  test('non-2xx responses throw ApiException with the status code', () async {
    final api = clientReturning(401, {'detail': 'Invalid token.'});
    await expectLater(
      api.createEducation(education, token: 'bad'),
      throwsA(
        isA<ApiException>()
            .having((e) => e.statusCode, 'statusCode', 401)
            .having((e) => e.message, 'message', contains('Invalid token')),
      ),
    );
    final failing = clientReturning(500, 'boom');
    await expectLater(
      failing.getEducations(),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 's', 500)),
    );
  });

  test('obtainToken returns the token or throws on 400', () async {
    expect(
      await clientReturning(200, {'token': 't0k'}).obtainToken('a', 'b'),
      't0k',
    );
    await expectLater(
      clientReturning(400, {'non_field_errors': []}).obtainToken('a', 'x'),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 's', 400)),
    );
  });
}
