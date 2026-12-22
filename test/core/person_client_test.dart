import 'dart:async';

import 'package:norbix/norbix_api.dart';
import 'package:norbix/norbix_hub.dart' show NorbixHub;
import 'package:test/test.dart';

import '../_fake_driver.dart';
import 'realtime_test.dart' show FakeConnector;

// A client that acts for a person must never fall back to the server's API
// key. A server app has NORBIX_API_KEY in its environment; when the person's
// token is gone (signed out) the next call has to go out with no credentials
// at all, not with the key that reads everybody's records. Every case uses a
// fake driver and a local address, and names every credential variable
// itself; nothing leaves the process.

const _local = 'http://localhost:5000';

Map<String, String> _env({String key = '', String bearer = ''}) => {
      'NORBIX_API_BASE_URL': _local,
      'NORBIX_API_KEY': key,
      'NORBIX_API_BEARER_TOKEN': bearer,
      'NORBIX_API_PROJECT_ID': '',
      'NORBIX_API_ACCOUNT_ID': '',
      'NORBIX_API_REGION': '',
      'NORBIX_API_ENV': '',
      'NORBIX_API_LANGUAGE': '',
      'NORBIX_API_VERSION': '',
      'NORBIX_API_TIMEOUT_MS': '',
      'NORBIX_API_MAX_RETRIES': '',
    };

/// The credential headers of the last request, whatever their case.
Map<String, String> _sent(FakeHttpDriver driver) => {
      for (final e in driver.lastRequest!.headers.entries)
        if (e.key.toLowerCase() == 'authorization' ||
            e.key.toLowerCase() == 'x-api-key')
          e.key.toLowerCase(): e.value,
    };

FakeHttpDriver _gateway() => FakeHttpDriver((_) => const HttpDriverResponse(
      statusCode: 200,
      headers: {'content-type': 'application/json'},
      body: '{"bearerToken":"jwt_signed_in","userId":"u_1"}',
    ));

/// A signed-out person: a call carries no token and no key, and the realtime
/// stream is refused before anything is opened.
Future<void> _expectNotSignedIn(NorbixApi api, FakeHttpDriver driver) async {
  await api.users.getUsers();
  expect(_sent(driver), isEmpty,
      reason: 'a signed-out person must not send the server key');

  final before = driver.requests.length;
  final connector = FakeConnector([]);
  await expectLater(
      api.realtime(connector: connector).connect(),
      throwsA(isA<NorbixError>()
          .having((e) => e.code, 'code', 'NORBIX_NOT_AUTHENTICATED')));
  expect(connector.opened, isEmpty);
  expect(driver.requests.length, before);
}

void main() {
  group('a signed-out person does not use the server API key', () {
    test('key and token from the environment, token set to empty', () async {
      final driver = _gateway();
      final api = NorbixApi.fromEnv(
          overrides: _env(key: 'sk_server', bearer: 'jwt_ada'), driver: driver);

      await api.users.getUsers();
      expect(_sent(driver), {'authorization': 'Bearer jwt_ada'});

      api.setBearerToken('');
      await _expectNotSignedIn(api, driver);
      api.close();
    });

    test('setBearerToken(null) signs the person out too', () async {
      final driver = _gateway();
      final api = NorbixApi.fromEnv(
          overrides: _env(key: 'sk_server', bearer: 'jwt_ada'), driver: driver);

      api.setBearerToken(null);
      expect(api.config.bearerToken ?? '', isEmpty);
      await _expectNotSignedIn(api, driver);
      api.close();
    });

    test('key in the config, signed in with signIn, then signed out', () async {
      final driver = _gateway();
      final api = NorbixApi(
        config: NorbixConfig(baseUrl: _local, apiKey: 'sk_server'),
        driver: driver,
      );
      await api.auth.signIn(userName: 'ada', password: 'secret');
      await api.users.getUsers();
      expect(_sent(driver), {'authorization': 'Bearer jwt_signed_in'});

      api.setBearerToken('');
      await _expectNotSignedIn(api, driver);

      // A second person on the same client: the same rule.
      api.setBearerToken('jwt_grace');
      await api.users.getUsers();
      expect(_sent(driver), {'authorization': 'Bearer jwt_grace'});
      api.setBearerToken('');
      await _expectNotSignedIn(api, driver);
      api.close();
    });

    test('other setters do not bring the key back', () async {
      final driver = _gateway();
      final api = NorbixApi(
        config: NorbixConfig(
            baseUrl: _local, apiKey: 'sk_server', bearerToken: 'jwt_ada'),
        driver: driver,
      );
      api.setBearerToken('');
      api.setEnv('TEST');
      api.setRegion('nb-eu-germany');
      api.setLanguage('en');
      api.setAccountId('acc_1');
      await _expectNotSignedIn(api, driver);
      api.close();
    });

    test('setConfig that drops the token and keeps the key is a sign-out',
        () async {
      final driver = _gateway();
      final api = NorbixApi(
        config: NorbixConfig(
            baseUrl: _local, apiKey: 'sk_server', bearerToken: 'jwt_ada'),
        driver: driver,
      );
      api.setConfig(api.config.copyWith(bearerToken: ''));
      await _expectNotSignedIn(api, driver);

      api.setConfig(NorbixConfig(baseUrl: _local, apiKey: 'sk_server'));
      await _expectNotSignedIn(api, driver);
      api.close();
    });

    test('an open call still goes out, with no credentials', () async {
      final driver = _gateway();
      final api = NorbixApi(
        config: NorbixConfig(
            baseUrl: _local, apiKey: 'sk_server', bearerToken: 'jwt_ada'),
        driver: driver,
      );
      api.setBearerToken('');
      await api.auth.signIn(userName: 'ada', password: 'secret');
      expect(driver.requests, hasLength(1));
      expect(_sent(driver), isEmpty);

      // Signed in again by that call: the token is used as before.
      await api.users.getUsers();
      expect(_sent(driver), {'authorization': 'Bearer jwt_signed_in'});
      api.close();
    });

    test('the Hub client follows the same rule', () async {
      final driver = _gateway();
      final hub = NorbixHub(
        config: NorbixConfig(
            baseUrl: _local, apiKey: 'sk_server', bearerToken: 'jwt_ada'),
        driver: driver,
      );
      await hub.echo.echo();
      expect(_sent(driver), {'authorization': 'Bearer jwt_ada'});

      hub.setBearerToken('');
      await hub.echo.echo();
      expect(_sent(driver), isEmpty);

      hub.setApiKey('sk_server');
      await hub.echo.echo();
      expect(_sent(driver), {'x-api-key': 'sk_server'});
      hub.close();
    });
  });

  group('a key is used again when the app sets one', () {
    test('setApiKey after the sign-out uses that key', () async {
      final driver = _gateway();
      final api = NorbixApi.fromEnv(
          overrides: _env(key: 'sk_env', bearer: 'jwt_ada'), driver: driver);
      api.setBearerToken('');
      api.setApiKey('sk_chosen');
      await api.users.getUsers();
      expect(_sent(driver), {'x-api-key': 'sk_chosen'});
      api.close();
    });

    test('setApiKey with the same key allows it again', () async {
      final driver = _gateway();
      final api = NorbixApi.fromEnv(
          overrides: _env(key: 'sk_env', bearer: 'jwt_ada'), driver: driver);
      api.setBearerToken('');
      api.setApiKey('sk_env');
      await api.users.getUsers();
      expect(_sent(driver), {'x-api-key': 'sk_env'});
      api.close();
    });

    test('setConfig with another key uses that key', () async {
      final driver = _gateway();
      final api = NorbixApi(
        config: NorbixConfig(
            baseUrl: _local, apiKey: 'sk_server', bearerToken: 'jwt_ada'),
        driver: driver,
      );
      api.setConfig(NorbixConfig(baseUrl: _local, apiKey: 'sk_other'));
      await api.users.getUsers();
      expect(_sent(driver), {'x-api-key': 'sk_other'});
      api.close();
    });
  });

  group('a key client that never held a token stays a key client', () {
    test('clearing a token that was never there changes nothing', () async {
      final driver = _gateway();
      final api =
          NorbixApi.fromEnv(overrides: _env(key: 'sk_server'), driver: driver);
      api.setBearerToken('');
      api.setBearerToken(null);
      await api.users.getUsers();
      expect(_sent(driver), {'x-api-key': 'sk_server'});

      // The key still opens the stream: the request is built, not refused.
      final connector = FakeConnector([]);
      final realtime = api.realtime(connector: connector);
      unawaited(realtime.connect().catchError((Object _) {}));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(connector.opened, hasLength(1));
      expect(connector.opened.single.headers['x-api-key'], 'sk_server');
      await realtime.close();
      api.close();
    });
  });
}
