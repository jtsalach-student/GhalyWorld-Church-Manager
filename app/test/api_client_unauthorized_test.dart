import 'package:church_manager/core/services/api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('an authenticated 401 invalidates the session before throwing', () async {
    var invalidations = 0;
    final client = ChurchApiClient(
      httpClient: MockClient(
        (_) async => http.Response(
          '{"error":{"code":"UNAUTHORIZED","message":"Authentication required."}}',
          401,
        ),
      ),
      baseUrlOverride: 'https://example.test',
      getIdToken: () async => 'expired-session-token',
      onUnauthorized: () async => invalidations++,
    );

    await expectLater(
      client.getJson('/today'),
      throwsA(
        isA<ApiException>()
            .having((error) => error.statusCode, 'statusCode', 401)
            .having((error) => error.code, 'code', 'UNAUTHORIZED'),
      ),
    );
    expect(invalidations, 1);
  });

  test('an unauthenticated 401 does not invalidate a session', () async {
    var invalidations = 0;
    final client = ChurchApiClient(
      httpClient: MockClient((_) async => http.Response('{}', 401)),
      baseUrlOverride: 'https://example.test',
      getIdToken: () async => null,
      onUnauthorized: () async => invalidations++,
    );

    await expectLater(
      client.postJson('/auth/login', body: {'email': 'member@example.test'}),
      throwsA(isA<ApiException>()),
    );
    expect(invalidations, 0);
  });
}
