import 'dart:convert';

import 'package:norbix/norbix_api.dart';
import 'package:test/test.dart';

import '../_fake_driver.dart';

/// Sign-in code: a project can ask every password sign-in for a 6-digit code
/// sent by e-mail (project setting `RequireSignInEmailCode`). The first
/// `POST /auth` (right password, no code) answers HTTP 401
/// `CM-ERRORS-MEMBERSHIP-USERS-055`; the same request with
/// `meta.signInCode` finishes the sign-in. Fake driver only: nothing leaves
/// the process.

/// The gateway's own 055 answer, byte for byte.
const _codeNeededBody =
    r'''{"responseStatus":{"errorCode":"CM-ERRORS-MEMBERSHIP-USERS-055","message":"A sign-in code was sent to to•••@bookclub.example. Enter it to finish signing in.","stackTrace":"\n","meta":{"method":"EmailCode","sentTo":"to•••@bookclub.example"}}}''';

const _userName = 'tom.baker@bookclub.example';
const _password = 'correct horse battery staple';

HttpDriverResponse _unauthorized(String body) => HttpDriverResponse(
      statusCode: 401,
      headers: const {'content-type': 'application/json'},
      body: body,
    );

String _refusal(String code, String message) => jsonEncode({
      'responseStatus': {
        'errorCode': code,
        'message': message,
        'stackTrace': '\n',
      }
    });

NorbixApi _client(FakeHttpDriver driver, {String? bearerToken}) => NorbixApi(
      config: NorbixConfig(
        baseUrl: 'https://api.example.test',
        projectId: 'proj_1',
        bearerToken: bearerToken,
      ),
      driver: driver,
    );

Future<NorbixError> _failure(Future<Object?> call) async {
  try {
    await call;
  } on NorbixError catch (e) {
    return e;
  }
  fail('the call did not throw');
}

void main() {
  group('the 401 answers of the second sign-in step', () {
    test('055: codeNeeded with the method and the masked address', () async {
      final driver = FakeHttpDriver((_) => _unauthorized(_codeNeededBody));
      final api = _client(driver);

      final error = await _failure(
          api.auth.signIn(userName: _userName, password: _password));

      expect(error, isA<NorbixSignInCodeError>());
      // Still the SDK's auth error, so older catch blocks keep working.
      expect(error, isA<NorbixAuthError>());
      expect(isSignInCodeError(error), isTrue);
      final codeError = error as NorbixSignInCodeError;
      expect(codeError.kind, SignInCodeKind.codeNeeded);
      expect(codeError.method, 'EmailCode');
      expect(codeError.sentTo, 'to•••@bookclub.example');
      expect(codeError.code, kSignInCodeNeededErrorCode);
      expect(codeError.errorCode, 'CM-ERRORS-MEMBERSHIP-USERS-055');
      expect(codeError.status, 401);
      expect(codeError.httpStatus, 401);
      expect(
          codeError.message,
          'A sign-in code was sent to to•••@bookclub.example. '
          'Enter it to finish signing in.');
      expect(codeError.body, jsonDecode(_codeNeededBody));
      // Nobody is signed in.
      expect(api.config.bearerToken, isNull);
    });

    const others = {
      kSignInCodeWrongErrorCode: SignInCodeKind.wrongCode,
      kSignInCodeLockedErrorCode: SignInCodeKind.locked,
      kSignInCodeTooManyErrorCode: SignInCodeKind.tooManyCodes,
      kSignInCodeCannotSendErrorCode: SignInCodeKind.cannotSend,
    };
    for (final entry in others.entries) {
      test('${entry.key}: ${entry.value.name}', () async {
        final driver = FakeHttpDriver(
            (_) => _unauthorized(_refusal(entry.key, 'Refused.')));
        final api = _client(driver);

        final error = await _failure(api.auth.signIn(
            userName: _userName, password: _password, signInCode: '000000'));

        expect(error, isA<NorbixSignInCodeError>());
        final codeError = error as NorbixSignInCodeError;
        expect(codeError.kind, entry.value);
        expect(codeError.code, entry.key);
        expect(codeError.status, 401);
        expect(codeError.message, 'Refused.');
        expect(codeError.method, isNull);
        expect(codeError.sentTo, isNull);
      });
    }

    test('the five codes are the gateway\'s 055 to 059', () {
      expect(kSignInCodeNeededErrorCode, 'CM-ERRORS-MEMBERSHIP-USERS-055');
      expect(kSignInCodeWrongErrorCode, 'CM-ERRORS-MEMBERSHIP-USERS-056');
      expect(kSignInCodeLockedErrorCode, 'CM-ERRORS-MEMBERSHIP-USERS-057');
      expect(kSignInCodeTooManyErrorCode, 'CM-ERRORS-MEMBERSHIP-USERS-058');
      expect(kSignInCodeCannotSendErrorCode, 'CM-ERRORS-MEMBERSHIP-USERS-059');
    });

    test('a code inside responseStatus.errors[] is read too', () {
      final error = NorbixError.fromBody(status: 401, body: {
        'responseStatus': {
          'errors': [
            {
              'errorCode': kSignInCodeNeededErrorCode,
              'message': 'A sign-in code was sent.',
              'context': {'method': 'EmailCode', 'sentTo': 'an•••@example.com'},
            }
          ],
        }
      });

      expect(error, isA<NorbixSignInCodeError>());
      final codeError = error as NorbixSignInCodeError;
      expect(codeError.kind, SignInCodeKind.codeNeeded);
      expect(codeError.method, 'EmailCode');
      expect(codeError.sentTo, 'an•••@example.com');
    });

    test('a wrong password stays the plain auth error', () async {
      final driver = FakeHttpDriver((_) => _unauthorized(
          _refusal('CM-ERRORS-MEMBERSHIP-USERS-012', 'Invalid credentials.')));
      final api = _client(driver);

      final error = await _failure(
          api.auth.signIn(userName: _userName, password: 'wrong'));

      expect(error, isA<NorbixAuthError>());
      expect(error, isNot(isA<NorbixSignInCodeError>()));
      expect(isSignInCodeError(error), isFalse);
      expect(error.code, 'CM-ERRORS-MEMBERSHIP-USERS-012');
      expect(error.status, 401);
    });

    test('the same code on another status is not a sign-in code error', () {
      final error =
          NorbixError.fromBody(status: 400, body: jsonDecode(_codeNeededBody));

      expect(error, isNot(isA<NorbixSignInCodeError>()));
      expect(error.code, kSignInCodeNeededErrorCode);
    });
  });

  group('signIn with signInCode', () {
    test('the second request carries meta.signInCode and signs in', () async {
      final driver = FakeHttpDriver((attempt) => attempt == 0
          ? _unauthorized(_codeNeededBody)
          : const HttpDriverResponse(
              statusCode: 200,
              headers: {'content-type': 'application/json'},
              body: '{"bearerToken":"jwt_1","userId":"usr_1"}',
            ));
      final api = _client(driver);

      final first = await _failure(api.auth
          .signIn(userName: _userName, password: _password, rememberMe: true));
      expect((first as NorbixSignInCodeError).kind, SignInCodeKind.codeNeeded);

      final answer = await api.auth.signIn(
          userName: _userName,
          password: _password,
          rememberMe: true,
          signInCode: '123456') as Map<String, Object?>;

      expect(driver.requests, hasLength(2));
      expect(jsonDecode(driver.requests[1].body!), {
        'provider': 'credentials',
        'userName': _userName,
        'password': _password,
        'rememberMe': true,
        'meta': {'signInCode': '123456'},
      });
      expect(driver.requests[1].method, 'POST');
      expect(driver.requests[1].url.path, endsWith('/auth'));
      expect(answer['userId'], 'usr_1');
      expect(api.config.bearerToken, 'jwt_1');
    });

    test('no code: the body is the same as before', () async {
      final expected = jsonEncode(<String, Object?>{
        'provider': 'credentials',
        'userName': _userName,
        'password': _password,
        'rememberMe': false,
      });

      for (final code in <String?>[null, '']) {
        final driver = FakeHttpDriver();
        await _client(driver)
            .auth
            .signIn(userName: _userName, password: _password, signInCode: code);
        expect(driver.lastRequest!.body, expected);
      }
    });

    test('a 401 is sent once: no retry, no second code', () async {
      final driver = FakeHttpDriver((_) => _unauthorized(_codeNeededBody));
      // A stored token must not be refreshed or sent along either.
      final api = _client(driver, bearerToken: 'jwt_old');

      final error = await _failure(
          api.auth.signIn(userName: _userName, password: _password));

      expect(error, isA<NorbixSignInCodeError>());
      expect(driver.requests, hasLength(1));
      expect(driver.lastRequest!.headers.containsKey('authorization'), isFalse);
      expect(api.config.bearerToken, 'jwt_old');
    });
  });
}
