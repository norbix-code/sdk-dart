import 'dart:convert';

import 'package:norbix/norbix_api.dart';
import 'package:test/test.dart';

import '../_fake_driver.dart';

/// The native sign-in with a provider ID token
/// (`POST /v3/membership/auth/social/{provider}/id-token`) and the nonce
/// helper. Pure Dart: no Flutter, no provider package.
const _frankfurt = 'pr_89W9MJvt0StwxsEvyohlJ';
const _frankfurtHost =
    'https://pr-60d101b1938747659947d507192a5204.api.norbix.ai';

NorbixApi _client(FakeHttpDriver driver, {String env = 'PROD'}) => NorbixApi(
      config: NorbixConfig(
        baseUrl: 'https://api.test',
        bearerToken: 'old-jwt',
        projectId: 'pr_1',
        env: env,
      ),
      driver: driver,
    );

HttpDriverResponse _tokenAnswer(int _) => const HttpDriverResponse(
      statusCode: 200,
      headers: {'content-type': 'application/json'},
      body: '{"bearerToken":"jwt-new","userId":"usr_1","displayName":"Ada",'
          '"expiresAt":"2026-12-16T10:00:00Z","meta":{"credentialVersion":"3"}}',
    );

void main() {
  group('users.signInWithIdToken', () {
    test(
        'posts the ID token and the raw nonce, no credentials, as SocialSignedIn',
        () async {
      final driver = FakeHttpDriver(_tokenAnswer);
      final result = await _client(driver).users.signInWithIdToken('google',
          idToken: 'eyJ.id.token', rawNonce: 'raw-1');

      final req = driver.lastRequest!;
      expect(req.method, 'POST');
      expect(req.url.toString(),
          'https://api.test/v3/membership/auth/social/google/id-token');
      expect(jsonDecode(req.body!),
          {'idToken': 'eyJ.id.token', 'rawNonce': 'raw-1'});
      expect(req.headers['authorization'], isNull);
      expect(req.headers['norbix-project-id'], 'pr_1');
      expect(result.provider, 'google');
      expect(result.bearerToken, 'jwt-new');
      expect(result.userId, 'usr_1');
      expect(result.displayName, 'Ada');
      expect(result.expiresAt, '2026-12-16T10:00:00Z');
      expect(result.credentialVersion, '3');
    });

    test('Apple: the name (trimmed) and an env', () async {
      final driver = FakeHttpDriver(_tokenAnswer);
      await _client(driver).users.signInWithIdToken('apple',
          idToken: 'jwt',
          rawNonce: 'n',
          givenName: ' Ada ',
          familyName: 'Lovelace',
          env: 'TEST');
      expect(jsonDecode(driver.lastRequest!.body!), {
        'idToken': 'jwt',
        'rawNonce': 'n',
        'givenName': 'Ada',
        'familyName': 'Lovelace',
      });
      expect(driver.lastRequest!.headers['norbix-env'], 'TEST');
    });

    test('Facebook on Android: the access token; blank values left out',
        () async {
      final driver = FakeHttpDriver(_tokenAnswer);
      await _client(driver).users.signInWithIdToken('facebook',
          accessToken: 'EAAB', idToken: '', rawNonce: ' ', givenName: '');
      expect(driver.lastRequest!.url.path,
          '/v3/membership/auth/social/facebook/id-token');
      expect(jsonDecode(driver.lastRequest!.body!), {'accessToken': 'EAAB'});
    });

    test('on the project host for a Norbix project id', () async {
      final driver = FakeHttpDriver(_tokenAnswer);
      await NorbixApi(projectId: _frankfurt, driver: driver)
          .users
          .signInWithIdToken('google', idToken: 'jwt');
      expect(driver.lastRequest!.url.toString(),
          '$_frankfurtHost/v3/membership/auth/social/google/id-token');
    });

    test('no token: refused before a call', () async {
      final driver = FakeHttpDriver(_tokenAnswer);
      final users = _client(driver).users;
      await expectLater(users.signInWithIdToken('google'), throwsArgumentError);
      await expectLater(users.signInWithIdToken('google', idToken: '  '),
          throwsArgumentError);
      expect(driver.lastRequest, isNull);
    });

    test('a refused token throws the gateway error', () async {
      final driver = FakeHttpDriver((_) => const HttpDriverResponse(
            statusCode: 400,
            headers: {'content-type': 'application/json'},
            body: '{"responseStatus":{"errorCode":"CM-ERRORS-MEMBERSHIP-063",'
                '"message":"The ID token is not valid.","meta":{"Reason":"audience"}}}',
          ));
      await expectLater(
          _client(driver).users.signInWithIdToken('google', idToken: 'jwt'),
          throwsA(isA<NorbixError>().having((e) => e.status, 'status', 400)));
    });

    test('an answer without a bearerToken is a FormatException', () async {
      final driver = FakeHttpDriver();
      await expectLater(
          _client(driver).users.signInWithIdToken('google', idToken: 'jwt'),
          throwsFormatException);
    });
  });

  group('NorbixNonce', () {
    test('fresh raw value and its SHA-256 hex', () {
      final a = NorbixNonce.make();
      final b = NorbixNonce.make();
      expect(a.raw, matches(RegExp(r'^[A-Za-z0-9_-]{43}$')));
      expect(a.raw, isNot(b.raw));
      expect(a.sha256, NorbixNonce.sha256Hex(a.raw));
      expect(a.sha256, matches(RegExp(r'^[0-9a-f]{64}$')));
      expect(a.toString(), isNot(contains(a.raw)));
    });

    test('sha256Hex matches the NIST vector for "abc"', () {
      expect(NorbixNonce.sha256Hex('abc'),
          'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad');
    });
  });
}
