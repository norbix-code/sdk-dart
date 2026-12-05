import 'dart:convert';

import 'package:norbix/norbix_api.dart' show NorbixApi;
import 'package:test/test.dart';

import '../_fake_driver.dart';

/// `marketingOptIn` on the email, user-name and phone sign-up calls (gateway
/// `SaveNewUser.MarketingOptIn`): true when the person agreed to news and
/// offers. Leave it out and the person starts with marketing off, so the SDK
/// sends `marketingOptIn` only when it is given (`false` is sent too).
typedef _SignUp = Future<Object?> Function(
  NorbixApi client,
  Object? body,
  bool? marketingOptIn,
);

void main() {
  final cases = <(String, String, Map<String, Object?>, _SignUp)>[
    (
      'saveEmailUser',
      '/v3/membership/auth/register/email',
      {'email': 'ada@example.test', 'password': 'pw-1'},
      (c, b, m) => c.users.saveEmailUser(body: b, marketingOptIn: m),
    ),
    (
      'saveUserNameUser',
      '/v3/membership/auth/register/user-name',
      {'userName': 'ada', 'password': 'pw-1'},
      (c, b, m) => c.users.saveUserNameUser(body: b, marketingOptIn: m),
    ),
    (
      'savePhoneUser',
      '/v3/membership/auth/register/phone',
      {'phone': '+15550000000', 'password': 'pw-1'},
      (c, b, m) => c.users.savePhoneUser(body: b, marketingOptIn: m),
    ),
  ];

  for (final (name, path, fields, call) in cases) {
    for (final choice in <bool?>[true, false, null]) {
      final label = choice == null ? 'left out: not sent' : 'sent as $choice';
      test('$name → POST $path, marketingOptIn $label', () async {
        final driver = FakeHttpDriver();
        final client = NorbixApi(driver: driver, projectId: 'prj_1');

        await call(client, fields, choice);

        expect(driver.requests, hasLength(1));
        expect(driver.lastRequest!.method, 'POST');
        expect(driver.lastRequest!.url.path, path);
        final sent = jsonDecode(driver.lastRequest!.body as String);
        expect(
          sent,
          choice == null
              ? fields
              : <String, Object?>{...fields, 'marketingOptIn': choice},
        );
      });
    }
  }

  test('saveEmailUser with only marketingOptIn: a body with just it', () async {
    final driver = FakeHttpDriver();
    final client = NorbixApi(driver: driver, projectId: 'prj_1');

    await client.users.saveEmailUser(marketingOptIn: true);

    expect(jsonDecode(driver.lastRequest!.body as String), {
      'marketingOptIn': true,
    });
  });

  test(
    'saveEmailUser with a body that is not a map and a choice: refused',
    () async {
      final driver = FakeHttpDriver();
      final client = NorbixApi(driver: driver, projectId: 'prj_1');

      expect(
        () => client.users.saveEmailUser(body: 'raw', marketingOptIn: true),
        throwsArgumentError,
      );
      expect(driver.requests, isEmpty);
    },
  );
}
