import 'dart:convert';

import 'package:norbix/norbix_api.dart';
import 'package:test/test.dart';

import '../_fake_driver.dart';

/// The merge step of a social sign-in: the e-mail the provider gave already
/// belongs to a password account. `mergeSocialSignIn` → POST
/// /v3/membership/auth/social/{provider}/merge; the return parser and
/// `completeSocialSignIn` read `error=merge_required&ticket=…`;
/// `socialMergeRequiredOf` reads the 409 the native / exchange calls throw.
/// Pure Dart, no network.
const _frankfurt = 'pr_89W9MJvt0StwxsEvyohlJ';
const _frankfurtHost =
    'https://pr-60d101b1938747659947d507192a5204.api.norbix.ai';
const _ticket = 'tk_7f3a9c1e';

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

/// The gateway's merge_required answer, as the wire carries it: 409 with the
/// code, the message and a PascalCase context inside `responseStatus.errors`.
HttpDriverResponse _mergeRequired(int _) => const HttpDriverResponse(
      statusCode: 409,
      headers: {'content-type': 'application/json'},
      body: '{"responseStatus":{"errorCode":"CM-ERRORS-MEMBERSHIP-068",'
          '"message":"This e-mail already has an account. Enter its password to continue.",'
          '"errors":[{"errorCode":"CM-ERRORS-MEMBERSHIP-068",'
          '"message":"This e-mail already has an account. Enter its password to continue.",'
          '"context":{"Reason":"merge_required",'
          '"NextStep":"Ask for the password and call the merge route.",'
          '"Provider":"google","Email":"o***@example.com","Ticket":"$_ticket"}}]}}',
    );

HttpDriverResponse _wrongPassword(String attemptsLeft) => HttpDriverResponse(
      statusCode: 401,
      headers: const {'content-type': 'application/json'},
      body: '{"responseStatus":{"errorCode":"CM-ERRORS-MEMBERSHIP-069",'
          '"message":"Wrong password.",'
          '"errors":[{"errorCode":"CM-ERRORS-MEMBERSHIP-069",'
          '"message":"Wrong password.",'
          '"context":{"Reason":"wrong_password","NextStep":"Try again.",'
          '"AttemptsLeft":"$attemptsLeft"}}]}}',
    );

void main() {
  group('users.mergeSocialSignIn', () {
    test(
        'posts ticket, password and the verifier, no credentials, as SocialSignedIn',
        () async {
      final driver = FakeHttpDriver(_tokenAnswer);
      final api = _client(driver);

      final result = await api.users.mergeSocialSignIn('google',
          ticket: _ticket, password: 'pa ss ', codeVerifier: 'v' * 43);

      final req = driver.lastRequest!;
      expect(req.method, 'POST');
      expect(req.url.toString(),
          'https://api.test/v3/membership/auth/social/google/merge');
      // The password goes as typed: never trimmed.
      expect(jsonDecode(req.body!),
          {'ticket': _ticket, 'password': 'pa ss ', 'codeVerifier': 'v' * 43});
      expect(req.headers['authorization'], isNull);
      expect(req.headers['x-api-key'], isNull);
      expect(req.headers['norbix-project-id'], 'pr_1');
      expect(req.headers.containsKey('norbix-env'), isFalse);

      expect(result.provider, 'google');
      expect(result.bearerToken, 'jwt-new');
      expect(result.userId, 'usr_1');
      expect(result.displayName, 'Ada');
      expect(result.expiresAt, '2026-12-16T10:00:00Z');
      expect(result.credentialVersion, '3');
      // The SDK does not store the token.
      expect(api.config.bearerToken, 'old-jwt');
    });

    test('no verifier (native sign-in): the body has no codeVerifier key',
        () async {
      final driver = FakeHttpDriver(_tokenAnswer);
      await _client(driver)
          .users
          .mergeSocialSignIn('apple', ticket: _ticket, password: 'pw');
      expect(jsonDecode(driver.lastRequest!.body!),
          {'ticket': _ticket, 'password': 'pw'});
      expect(driver.lastRequest!.url.path,
          '/v3/membership/auth/social/apple/merge');
    });

    test('a blank verifier is left out too', () async {
      final driver = FakeHttpDriver(_tokenAnswer);
      await _client(driver).users.mergeSocialSignIn('github',
          ticket: _ticket, password: 'pw', codeVerifier: '  ');
      expect(jsonDecode(driver.lastRequest!.body!),
          {'ticket': _ticket, 'password': 'pw'});
    });

    test('env goes out as norbix-env; on the project host for a project id',
        () async {
      final driver = FakeHttpDriver(_tokenAnswer);
      await NorbixApi(projectId: _frankfurt, driver: driver)
          .users
          .mergeSocialSignIn('facebook',
              ticket: _ticket, password: 'pw', env: 'TEST');
      expect(driver.lastRequest!.url.toString(),
          '$_frankfurtHost/v3/membership/auth/social/facebook/merge');
      expect(driver.lastRequest!.headers['norbix-env'], 'TEST');
    });

    test('a blank ticket or an empty password is refused before a call',
        () async {
      final driver = FakeHttpDriver(_tokenAnswer);
      final users = _client(driver).users;
      await expectLater(
          users.mergeSocialSignIn('google', ticket: ' ', password: 'pw'),
          throwsArgumentError);
      await expectLater(
          users.mergeSocialSignIn('google', ticket: _ticket, password: ''),
          throwsArgumentError);
      expect(driver.lastRequest, isNull);
    });

    test('a wrong password throws a NorbixAuthError that carries AttemptsLeft',
        () async {
      final driver = FakeHttpDriver((_) => _wrongPassword('4'));
      Object? thrown;
      try {
        await _client(driver)
            .users
            .mergeSocialSignIn('google', ticket: _ticket, password: 'nope');
      } catch (e) {
        thrown = e;
      }
      expect(thrown, isA<NorbixAuthError>());
      final error = thrown as NorbixAuthError;
      expect(error.status, 401);
      expect(error.code, kSocialMergeWrongPasswordErrorCode);
      expect(error.errors.first.context['AttemptsLeft'], '4');
      expect(error.errors.first.context['Reason'], 'wrong_password');
      expect(socialMergeAttemptsLeft(error), 4);
      expect(socialMergeRequiredOf(error), isNull);
      // One try spent, not two: a 401 is never retried.
      expect(driver.requests, hasLength(1));
    });

    test('socialMergeAttemptsLeft: 0 when the ticket is spent, null otherwise',
        () async {
      final driver = FakeHttpDriver((_) => _wrongPassword('0'));
      await expectLater(
          _client(driver)
              .users
              .mergeSocialSignIn('google', ticket: _ticket, password: 'nope'),
          throwsA(predicate((e) => socialMergeAttemptsLeft(e) == 0)));
      expect(socialMergeAttemptsLeft(const NorbixError(message: 'x')), isNull);
      expect(socialMergeAttemptsLeft(ArgumentError('x')), isNull);
      expect(socialMergeAttemptsLeft(null), isNull);
    });

    test('a spent or unknown ticket throws the gateway error (400, -070)',
        () async {
      final driver = FakeHttpDriver((_) => const HttpDriverResponse(
            statusCode: 400,
            headers: {'content-type': 'application/json'},
            body: '{"responseStatus":{"errorCode":"CM-ERRORS-MEMBERSHIP-070",'
                '"message":"The ticket is not valid. Start the sign-in again.",'
                '"errors":[{"errorCode":"CM-ERRORS-MEMBERSHIP-070",'
                '"message":"The ticket is not valid. Start the sign-in again.",'
                '"context":{"Reason":"ticket_invalid","NextStep":"Start the sign-in again."}}]}}',
          ));
      await expectLater(
          _client(driver)
              .users
              .mergeSocialSignIn('google', ticket: _ticket, password: 'pw'),
          throwsA(isA<NorbixClientError>()
              .having((e) => e.status, 'status', 400)
              .having(
                  (e) => e.code, 'code', kSocialMergeTicketInvalidErrorCode)));
      expect(driver.requests, hasLength(1));
    });

    test('an older gateway answers 404 — thrown as NorbixNotFoundError',
        () async {
      final driver = FakeHttpDriver((_) => const HttpDriverResponse(
            statusCode: 404,
            headers: {'content-type': 'text/html'},
            body: 'Not Found',
          ));
      await expectLater(
          _client(driver)
              .users
              .mergeSocialSignIn('google', ticket: _ticket, password: 'pw'),
          throwsA(isA<NorbixNotFoundError>()));
    });

    test('an answer without a bearerToken is a FormatException', () async {
      final driver = FakeHttpDriver();
      await expectLater(
          _client(driver)
              .users
              .mergeSocialSignIn('google', ticket: _ticket, password: 'pw'),
          throwsFormatException);
    });
  });

  group('parseSocialReturn: merge_required', () {
    test('error=merge_required with a ticket → SocialMergeRequired', () {
      final r = parseSocialReturn(
          'com.example.app://auth/callback?error=merge_required&provider=google'
          '&ticket=$_ticket&email=o%2A%2A%2A%40example.com');
      expect(r, isA<SocialMergeRequired>());
      r as SocialMergeRequired;
      expect(r.provider, 'google');
      expect(r.ticket, _ticket);
      expect(r.email, 'o***@example.com');
      expect(r.codeVerifier, isNull);
      expect(r.env, isNull);
      expect(r.message, isNull);
      expect(r.nextStep, isNull);
      // It is still a SocialSignInError, so an older switch keeps working.
      expect(r, isA<SocialSignInError>());
      expect(r.error, 'merge_required');
      expect(r.toString(), isNot(contains(_ticket)));
    });

    test('no e-mail: email is null; a bare query works', () {
      final r = parseSocialReturn(
          '?error=merge_required&provider=apple&ticket=$_ticket');
      expect((r as SocialMergeRequired).email, isNull);
      expect(r.provider, 'apple');
    });

    test('merge_required without a ticket or a provider stays a plain error',
        () {
      final noTicket = parseSocialReturn(
          'https://app.test/cb?error=merge_required&provider=google');
      expect(noTicket, isA<SocialSignInError>());
      expect(noTicket, isNot(isA<SocialMergeRequired>()));
      expect((noTicket as SocialSignInError).error, 'merge_required');
      expect(noTicket.provider, 'google');

      final noProvider = parseSocialReturn(
          'https://app.test/cb?error=merge_required&ticket=$_ticket');
      expect(noProvider, isA<SocialSignInError>());
      expect(noProvider, isNot(isA<SocialMergeRequired>()));
      expect((noProvider as SocialSignInError).provider, isNull);
    });

    test('other errors are not a merge', () {
      final r = parseSocialReturn(
          '?error=email_in_use&provider=google&ticket=$_ticket');
      expect(r, isA<SocialSignInError>());
      expect(r, isNot(isA<SocialMergeRequired>()));
    });
  });

  group('users.completeSocialSignIn: merge_required', () {
    test('hands the kept verifier and env back, nothing sent', () async {
      final driver = FakeHttpDriver(_tokenAnswer);
      final api = _client(driver);
      final start = api.users
          .beginSocialSignIn('google', returnUrl: 'app://cb', env: 'TEST');

      final result = await api.users.completeSocialSignIn(
          'app://cb?error=merge_required&provider=google&ticket=$_ticket'
          '&email=o%2A%2A%2A%40example.com',
          codeVerifier: start.codeVerifier,
          env: start.env);

      expect(driver.requests, isEmpty);
      expect(result, isA<SocialMergeRequired>());
      result as SocialMergeRequired;
      expect(result.ticket, _ticket);
      expect(result.provider, 'google');
      expect(result.email, 'o***@example.com');
      expect(result.codeVerifier, start.codeVerifier);
      expect(result.env, 'TEST');

      // The merge, with what came back.
      final signedIn = await api.users.mergeSocialSignIn(result.provider,
          ticket: result.ticket,
          password: 'pw',
          codeVerifier: result.codeVerifier,
          env: result.env);
      expect(signedIn.bearerToken, 'jwt-new');
      expect(driver.lastRequest!.url.path,
          '/v3/membership/auth/social/google/merge');
      expect(jsonDecode(driver.lastRequest!.body!), {
        'ticket': _ticket,
        'password': 'pw',
        'codeVerifier': start.codeVerifier,
      });
      expect(driver.lastRequest!.headers['norbix-env'], 'TEST');
    });

    test('without a verifier: codeVerifier stays null', () async {
      final result = await _client(FakeHttpDriver()).users.completeSocialSignIn(
          '?error=merge_required&provider=github&ticket=$_ticket');
      expect((result as SocialMergeRequired).codeVerifier, isNull);
      expect(result.env, isNull);
    });

    test('a switch can match the merge before the plain error', () async {
      final result = await _client(FakeHttpDriver()).users.completeSocialSignIn(
          '?error=merge_required&provider=github&ticket=$_ticket',
          codeVerifier: 'v' * 43);
      final String seen;
      switch (result) {
        case SocialSignedIn():
          seen = 'signed-in';
        case SocialMergeRequired(:final ticket, :final codeVerifier):
          seen = 'merge $ticket $codeVerifier';
        case SocialSignInError(:final error):
          seen = 'error $error';
        case SocialLinkCode() || SocialNoReturn():
          seen = 'other';
      }
      expect(seen, 'merge $_ticket ${'v' * 43}');
    });

    test('a 409 merge_required from the exchange still throws; read it',
        () async {
      final driver = FakeHttpDriver(_mergeRequired);
      Object? thrown;
      try {
        await _client(driver).users.completeSocialSignIn(
            '?code=c&provider=google',
            codeVerifier: 'v' * 43);
      } catch (e) {
        thrown = e;
      }
      expect(thrown, isA<NorbixClientError>());
      final merge = socialMergeRequiredOf(thrown);
      expect(merge, isNotNull);
      expect(merge!.ticket, _ticket);
      expect(merge.provider, 'google');
    });
  });

  group('socialMergeRequiredOf', () {
    test('reads the 409 of a native id-token sign-in', () async {
      final driver = FakeHttpDriver(_mergeRequired);
      Object? thrown;
      try {
        await _client(driver)
            .users
            .signInWithIdToken('google', idToken: 'jwt', rawNonce: 'n');
      } catch (e) {
        thrown = e;
      }
      expect(thrown, isA<NorbixError>());
      expect((thrown as NorbixError).status, 409);
      expect(thrown.code, kSocialMergeRequiredErrorCode);

      final merge = socialMergeRequiredOf(thrown);
      expect(merge, isNotNull);
      merge!;
      expect(merge.provider, 'google');
      expect(merge.ticket, _ticket);
      expect(merge.email, 'o***@example.com');
      expect(merge.message,
          'This e-mail already has an account. Enter its password to continue.');
      expect(merge.nextStep, 'Ask for the password and call the merge route.');
      expect(merge.codeVerifier, isNull);
      expect(merge.error, 'merge_required');
    });

    test('camelCase context keys and a later entry are read too', () {
      final error = NorbixError.fromBody(status: 409, body: <String, dynamic>{
        'responseStatus': <String, dynamic>{
          'errors': <Object?>[
            <String, dynamic>{
              'errorCode': 'CM-ERRORS-MEMBERSHIP-001',
              'message': 'Something else first.',
            },
            <String, dynamic>{
              'errorCode': 'CM-ERRORS-MEMBERSHIP-068',
              'message': 'Merge.',
              'context': <String, dynamic>{
                'reason': 'merge_required',
                'provider': 'apple',
                'ticket': 't2',
                'email': 'a***@b.c',
                'nextStep': 'Password.',
              },
            },
          ],
        },
      });
      final merge = socialMergeRequiredOf(error)!;
      expect(merge.provider, 'apple');
      expect(merge.ticket, 't2');
      expect(merge.email, 'a***@b.c');
      expect(merge.message, 'Merge.');
      expect(merge.nextStep, 'Password.');
    });

    test('null for another refusal, a merge without a ticket, or no error', () {
      final emailInUse =
          NorbixError.fromBody(status: 400, body: <String, dynamic>{
        'responseStatus': <String, dynamic>{
          'errors': <Object?>[
            <String, dynamic>{
              'errorCode': 'CM-ERRORS-MEMBERSHIP-054',
              'message': 'Refused.',
              'context': <String, dynamic>{'Reason': 'email_in_use'},
            },
          ],
        },
      });
      expect(socialMergeRequiredOf(emailInUse), isNull);

      final noTicket =
          NorbixError.fromBody(status: 409, body: <String, dynamic>{
        'responseStatus': <String, dynamic>{
          'errors': <Object?>[
            <String, dynamic>{
              'errorCode': 'CM-ERRORS-MEMBERSHIP-068',
              'message': 'Merge.',
              'context': <String, dynamic>{
                'Reason': 'merge_required',
                'Provider': 'google',
              },
            },
          ],
        },
      });
      expect(socialMergeRequiredOf(noTicket), isNull);

      expect(socialMergeRequiredOf(const NorbixError(message: 'x')), isNull);
      expect(socialMergeRequiredOf(FormatException('x')), isNull);
      expect(socialMergeRequiredOf(null), isNull);
    });
  });
}
