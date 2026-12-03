import 'dart:convert';

import 'package:norbix/norbix_hub.dart';
import 'package:test/test.dart';

import '../_fake_driver.dart';

/// Review batch 5 routes: this month's account costs and the signed-in
/// person's own e-mail preferences. Exact-route checks against the fake
/// driver.
NorbixHub _hub(FakeHttpDriver driver) => NorbixHub(
      config: NorbixConfig(baseUrl: 'https://hub.norbix.ai', apiKey: 'k'),
      driver: driver,
    );

void main() {
  test(
      'accounts.getAccountCurrentMonthCosts → '
      'GET /v3/account/costs/current-month', () async {
    final driver = FakeHttpDriver();
    await _hub(driver).accounts.getAccountCurrentMonthCosts();
    expect(driver.lastRequest!.method, 'GET');
    expect(driver.lastRequest!.url.toString(),
        'https://hub.norbix.ai/v3/account/costs/current-month');
    expect(driver.lastRequest!.body, isNull);
  });

  test(
      'accounts.getMyEmailPreferences → '
      'GET /v3/account/me/email-preferences', () async {
    final driver = FakeHttpDriver();
    await _hub(driver).accounts.getMyEmailPreferences();
    expect(driver.lastRequest!.method, 'GET');
    expect(driver.lastRequest!.url.toString(),
        'https://hub.norbix.ai/v3/account/me/email-preferences');
    expect(driver.lastRequest!.body, isNull);
  });

  test(
      'accounts.updateMyEmailPreferences → '
      'PUT /v3/account/me/email-preferences with only the sent fields',
      () async {
    final driver = FakeHttpDriver();
    await _hub(driver)
        .accounts
        .updateMyEmailPreferences(body: {'newsAndOffers': false});
    expect(driver.lastRequest!.method, 'PUT');
    expect(driver.lastRequest!.url.toString(),
        'https://hub.norbix.ai/v3/account/me/email-preferences');
    expect(jsonDecode(driver.lastRequest!.body as String),
        {'newsAndOffers': false});
  });
}
