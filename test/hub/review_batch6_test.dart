import 'package:norbix/norbix_hub.dart';
import 'package:test/test.dart';

import '../_fake_driver.dart';

/// Review batch 6: the contacts list looks contacts up by exact ids —
/// contact ids (`ct_…`) or login ids (`usr_…`), at most 200 — so a screen can
/// name the `usr_…` ids it shows in one call. Each id is its own query entry.
/// Exact-route check against the fake driver.
NorbixHub _hub(FakeHttpDriver driver) => NorbixHub(
      config: NorbixConfig(baseUrl: 'https://hub.norbix.ai', apiKey: 'k'),
      driver: driver,
    );

void main() {
  test(
      'contacts.getAllContacts(ids) → '
      'GET /v3/membership/users?ids=…&ids=…', () async {
    final driver = FakeHttpDriver();
    const ids = ['ct_3dmq99Q8Qqk93jitChgNGW', 'usr_2R5So1Lbfc7MNr5lkY522S'];
    await _hub(driver)
        .contacts
        .getAllContacts(query: {'ids': ids, 'pageSize': ids.length});
    final url = driver.lastRequest!.url;
    expect(driver.lastRequest!.method, 'GET');
    expect(url.path, '/v3/membership/users');
    expect(url.queryParametersAll, {
      'ids': ids,
      'pageSize': ['2'],
    });
  });
}
