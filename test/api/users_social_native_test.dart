import 'dart:convert';

import 'package:norbix/norbix_api.dart';
import 'package:test/test.dart';

import '../_fake_driver.dart';

/// The native-app pair (sup_5mQE): beginSocialSignIn → the start link with
/// PKCE and the app link as returnUrl; completeSocialSignIn → reads the app's callback URL and
/// exchanges a sign-in code. Pure Dart: no Flutter, no browser.
const _frankfurt = 'pr_89W9MJvt0StwxsEvyohlJ';
const _frankfurtHost =
    'https://pr-60d101b1938747659947d507192a5204.api.norbix.ai';
const _app = 'com.example.app://auth/callback';
const _appEncoded = 'com.example.app%3A%2F%2Fauth%2Fcallback';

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
  group('users.beginSocialSignIn', () {
    test(
        'the start link: project host, project id, env, returnUrl and the challenge of the verifier',
        () {
      final driver = FakeHttpDriver();
      final api = NorbixApi(
          projectId: _frankfurt, region: 'nb-eu-germany', driver: driver);

      final start = api.users.beginSocialSignIn('google', returnUrl: _app);

      expect(start.provider, 'google');
      expect(start.env, isNull);
      expect(start.codeVerifier, matches(RegExp(r'^[A-Za-z0-9_-]{43}$')));
      expect(
          start.url.toString(),
          '$_frankfurtHost/v3/membership/auth/social/google'
          '?projectId=$_frankfurt&returnUrl=$_appEncoded'
          '&codeChallenge=${pkceChallenge(start.codeVerifier)}');
      expect(start.url.toString(), isNot(contains(start.codeVerifier)));
      expect(driver.lastRequest, isNull);
    });

    test('env wins over the client env and is kept on the start', () {
      final start = _client(FakeHttpDriver())
          .users
          .beginSocialSignIn('apple', returnUrl: _app, env: 'TEST');
      expect(start.env, 'TEST');
      expect(start.url.queryParameters['env'], 'TEST');
      expect(start.url.queryParameters['returnUrl'], _app);
      expect(start.url.queryParameters.containsKey('mode'), isFalse);
    });

    test('a fresh verifier each time', () {
      final users = _client(FakeHttpDriver()).users;
      final a = users.beginSocialSignIn('google', returnUrl: _app);
      final b = users.beginSocialSignIn('google', returnUrl: _app);
      expect(a.codeVerifier, isNot(b.codeVerifier));
      expect(a.url, isNot(b.url));
    });

    test('a blank returnUrl is refused before anything is built', () {
      final users = _client(FakeHttpDriver()).users;
      expect(() => users.beginSocialSignIn('google', returnUrl: ' '),
          throwsArgumentError);
    });
  });

  group('parseSocialReturn', () {
    test('an app-scheme callback with a sign-in code', () {
      final r = parseSocialReturn(Uri.parse(
          'com.example.app://auth/callback?code=abc%2B1&provider=google'));
      expect(r, isA<SocialSignInCode>());
      r as SocialSignInCode;
      expect(r.code, 'abc+1');
      expect(r.provider, 'google');
    });

    test('a link code', () {
      final r = parseSocialReturn(
          'https://app.example.com/cb?code=l1&provider=github&intent=link');
      expect(r, isA<SocialLinkCode>());
      expect((r as SocialLinkCode).code, 'l1');
    });

    test('an error wins over a code; provider may be missing', () {
      final r = parseSocialReturn(
          'com.example.app://auth/callback?error=email_in_use&code=x&provider=apple');
      expect(r, isA<SocialSignInError>());
      r as SocialSignInError;
      expect(r.error, 'email_in_use');
      expect(r.provider, 'apple');
      final bare = parseSocialReturn('?error=state_mismatch');
      expect((bare as SocialSignInError).provider, isNull);
    });

    test('a bare query, a fragment ignored, the first repeated value wins', () {
      final r = parseSocialReturn('code=c1&provider=okta&code=c2#code=c3');
      expect((r as SocialSignInCode).code, 'c1');
    });

    test('nothing to read → SocialNoReturn, never throws', () {
      for (final url in <Object?>[
        null,
        '',
        'com.example.app://auth/callback',
        'com.example.app://auth/callback?code=c',
        'com.example.app://auth/callback?provider=google',
        'https://app.test/cb?code=&provider=google',
        'https://app.test/cb?code=%E0%A4%A&provider=google',
      ]) {
        expect(parseSocialReturn(url), isA<SocialNoReturn>(), reason: '$url');
      }
    });
  });

  group('users.completeSocialSignIn', () {
    test(
        'exchanges a sign-in code with the verifier, no credentials, the provider from the callback',
        () async {
      final driver = FakeHttpDriver(_tokenAnswer);
      final api = _client(driver);

      final result = await api.users.completeSocialSignIn(
          Uri.parse(
              'com.example.app://auth/callback?code=one-time&provider=apple'),
          codeVerifier: 'v' * 43);

      final req = driver.lastRequest!;
      expect(req.method, 'POST');
      expect(req.url.toString(),
          'https://api.test/v3/membership/auth/social/apple/exchange');
      expect(jsonDecode(req.body!),
          {'code': 'one-time', 'codeVerifier': 'v' * 43});
      expect(req.headers['authorization'], isNull);
      expect(req.headers['x-api-key'], isNull);
      expect(req.headers['norbix-project-id'], 'pr_1');
      expect(req.headers.containsKey('norbix-env'), isFalse);

      expect(result, isA<SocialSignedIn>());
      result as SocialSignedIn;
      expect(result.provider, 'apple');
      expect(result.bearerToken, 'jwt-new');
      expect(result.userId, 'usr_1');
      expect(result.displayName, 'Ada');
      expect(result.expiresAt, '2026-12-16T10:00:00Z');
      expect(result.credentialVersion, '3');
      expect(result.response['userId'], 'usr_1');
      // The SDK does not store the token.
      expect(api.config.bearerToken, 'old-jwt');
    });

    test('no verifier → the body has no codeVerifier key', () async {
      final driver = FakeHttpDriver(_tokenAnswer);
      await _client(driver)
          .users
          .completeSocialSignIn('https://app.test/cb?code=c&provider=google');
      expect(jsonDecode(driver.lastRequest!.body!), {'code': 'c'});
    });

    test('env goes to the exchange as norbix-env', () async {
      final driver = FakeHttpDriver(_tokenAnswer);
      await _client(driver).users.completeSocialSignIn(
          '?code=c&provider=google',
          codeVerifier: 'v' * 43,
          env: 'TEST');
      expect(driver.lastRequest!.headers['norbix-env'], 'TEST');
    });

    test('begin then complete on the project host, same env', () async {
      final driver = FakeHttpDriver(_tokenAnswer);
      final api = NorbixApi(projectId: _frankfurt, driver: driver);
      final start =
          api.users.beginSocialSignIn('google', returnUrl: _app, env: 'TEST');

      await api.users.completeSocialSignIn(
          'com.example.app://auth/callback?code=c&provider=google',
          codeVerifier: start.codeVerifier,
          env: start.env);

      expect(driver.lastRequest!.url.toString(),
          '$_frankfurtHost/v3/membership/auth/social/google/exchange');
      expect(driver.lastRequest!.headers['norbix-env'], 'TEST');
      expect(jsonDecode(driver.lastRequest!.body!)['codeVerifier'],
          start.codeVerifier);
      expect(pkceChallenge(start.codeVerifier),
          start.url.queryParameters['codeChallenge']);
    });

    test('an error, a link code or no answer: returned as is, nothing sent',
        () async {
      final driver = FakeHttpDriver(_tokenAnswer);
      final users = _client(driver).users;

      final error = await users.completeSocialSignIn(
          'com.example.app://auth/callback?error=access_denied&provider=google',
          codeVerifier: 'v' * 43);
      expect(error, isA<SocialSignInError>());
      expect((error as SocialSignInError).error, 'access_denied');

      final link = await users.completeSocialSignIn(
          'com.example.app://auth/callback?code=l&provider=github&intent=link');
      expect(link, isA<SocialLinkCode>());
      expect((link as SocialLinkCode).code, 'l');

      final none =
          await users.completeSocialSignIn('com.example.app://auth/callback');
      expect(none, isA<SocialNoReturn>());

      expect(driver.requests, isEmpty);
    });

    test('a refused exchange throws (code used up)', () async {
      final driver = FakeHttpDriver((_) => const HttpDriverResponse(
            statusCode: 400,
            headers: {'content-type': 'application/json'},
            body: '{"responseStatus":{"errorCode":"CM-ERRORS-MEMBERSHIP-051",'
                '"message":"The code is used, expired or unknown."}}',
          ));
      await expectLater(
          _client(driver).users.completeSocialSignIn('?code=c&provider=google'),
          throwsA(isA<NorbixError>()));
      expect(driver.requests, hasLength(1));
    });

    test('an answer with no bearerToken is a FormatException', () async {
      final driver = FakeHttpDriver();
      await expectLater(
          _client(driver).users.completeSocialSignIn('?code=c&provider=google'),
          throwsFormatException);
    });
  });
}
