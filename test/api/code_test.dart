import 'dart:convert';

import 'package:norbix/norbix_api.dart';
import 'package:test/test.dart';

import '../_fake_driver.dart';

/// `api.code` — the four workflow routes of the Api host (beta,
/// `Code.Workflows.md` §7) and the Marketplace function invoke
/// (`Code.Marketplace.md` §8, as in sdk-ts 4.90.0), against the fake driver:
/// the verb, the full path with the id substituted, and where the parameters
/// go (query / body). The two signed resume links also go out from a client
/// with no credentials; a 429 over a user's limit is one request and a
/// [NorbixRateLimitError] with the code and the seconds.
NorbixApi _client(FakeHttpDriver driver, {String? apiKey, String? bearer}) =>
    NorbixApi(
      config: NorbixConfig(
        baseUrl: 'https://api.norbix.ai',
        apiKey: apiKey,
        bearerToken: bearer,
      ),
      driver: driver,
    );

class _Route {
  const _Route(this.name, this.method, this.path, this.call,
      {this.query = const {}, this.body});
  final String name;
  final String method;
  final String path;
  final Future<Object?> Function(CodeResource code) call;
  final Map<String, String> query;
  final Map<String, Object?>? body;
}

final _routes = <_Route>[
  _Route(
      'getCodeWorkflowWaitingRuns',
      'GET',
      '/v3/code/workflows/runs',
      (c) => c.getCodeWorkflowWaitingRuns(query: {
            'status': 'waiting',
            'waitingKind': 'approval',
            'assignee': 'me',
            'workflowId': 'wf_1',
            'key': 'ord_1',
            'pageSize': 5,
          }),
      query: {
        'status': 'waiting',
        'waitingKind': 'approval',
        'assignee': 'me',
        'workflowId': 'wf_1',
        'key': 'ord_1',
        'pageSize': '5',
      }),
  _Route(
      'resumeCodeWorkflowRun',
      'POST',
      '/v3/code/workflows/runs/run_1/resume',
      (c) => c.resumeCodeWorkflowRun(runId: 'run_1', body: {
            'stepId': 'approve',
            'decision': 'approved',
            'payload': {'note': 'ok'},
          }),
      body: {
        'stepId': 'approve',
        'decision': 'approved',
        'payload': {'note': 'ok'},
      }),
  _Route(
      'openCodeWorkflowResumeLink',
      'GET',
      '/v3/code/workflows/resume/tok_abc',
      (c) => c.openCodeWorkflowResumeLink(token: 'tok_abc')),
  _Route(
      'useCodeWorkflowResumeLink',
      'POST',
      '/v3/code/workflows/resume/tok_abc',
      (c) => c.useCodeWorkflowResumeLink(
          token: 'tok_abc', body: {'decision': 'rejected'}),
      body: {'decision': 'rejected'}),
  _Route(
      'invokeMarketplaceFunction',
      'POST',
      '/v3/code/marketplace/functions/func_1/invoke',
      (c) => c.invokeMarketplaceFunction(functionViewId: 'func_1', body: {
            'payload': {'text': 'house', 'target': 'lt'},
          }),
      body: {
        'payload': {'text': 'house', 'target': 'lt'},
      }),
];

void main() {
  group('api.code — verb, path, query and body', () {
    test('5 routes, no duplicate names', () {
      expect(_routes.length, equals(5));
      expect(_routes.map((r) => r.name).toSet().length, equals(5));
    });

    for (final route in _routes) {
      test('${route.name} → ${route.method} ${route.path}', () async {
        final driver = FakeHttpDriver();
        await route.call(_client(driver, apiKey: 'k').code);

        final req = driver.lastRequest!;
        expect(req.method, equals(route.method));
        expect(req.url.path, equals(route.path));
        expect(req.url.queryParameters, equals(route.query));
        if (route.body == null) {
          expect(req.body, isNull);
        } else {
          expect(jsonDecode(req.body!), equals(route.body));
        }
      });
    }
  });

  // The signed resume link is its own key: a client with no credentials
  // still sends it, with no credential header and no error; a client with a
  // token still sends the token.
  group('api.code — signed resume links need no sign-in', () {
    final links = <String, Future<Object?> Function(CodeResource code)>{
      'openCodeWorkflowResumeLink': (c) =>
          c.openCodeWorkflowResumeLink(token: 'tok_abc'),
      'useCodeWorkflowResumeLink': (c) => c.useCodeWorkflowResumeLink(
          token: 'tok_abc', body: {'decision': 'approved'}),
    };

    for (final entry in links.entries) {
      test('${entry.key}: no credentials sends no auth and does not throw',
          () async {
        final driver = FakeHttpDriver();
        await entry.value(_client(driver).code);

        final req = driver.lastRequest!;
        expect(req.url.path, equals('/v3/code/workflows/resume/tok_abc'));
        expect(req.headers.containsKey('authorization'), isFalse);
        expect(req.headers.containsKey('x-api-key'), isFalse);
      });

      test('${entry.key}: a bearer token is sent as Authorization', () async {
        final driver = FakeHttpDriver();
        await entry.value(_client(driver, bearer: 'tok').code);

        expect(
            driver.lastRequest!.headers['authorization'], equals('Bearer tok'));
      });
    }
  });

  group("api.code — invokeMarketplaceFunction over a user's limit", () {
    const limit = 'One user may call this function 30 times a minute, and that '
        'is used up. Try again in 41 seconds.';

    test(
        'one request, a NorbixRateLimitError with 429, the code and when to '
        'try again', () async {
      final driver = FakeHttpDriver(
        (_) => HttpDriverResponse(
          statusCode: 429,
          headers: const {
            'content-type': 'application/json',
            'retry-after': '41',
          },
          body: jsonEncode({
            'isSuccess': false,
            'output': {'reason': 'limit', 'message': limit},
            'responseStatus': {
              'errorCode': 'CM-ERRORS-MARKETPLACE-055',
              'message': limit,
              'errors': [
                {
                  'errorCode': 'CM-ERRORS-MARKETPLACE-055',
                  'message': limit,
                  'context': {'Limit': 'perMinute', 'Max': '30'},
                },
              ],
            },
          }),
        ),
      );

      await expectLater(
        _client(driver, bearer: 'tok')
            .code
            .invokeMarketplaceFunction(functionViewId: 'func_1', body: {
          'payload': {'text': 'house', 'target': 'lt'},
        }),
        throwsA(isA<NorbixRateLimitError>()
            .having((e) => e.status, 'status', 429)
            .having((e) => e.code, 'code', 'CM-ERRORS-MARKETPLACE-055')
            .having((e) => e.retryAfterSeconds, 'retryAfterSeconds', 41)
            .having((e) => e.message, 'message', limit)),
      );
      // A POST is not resent: the call is not paid twice.
      expect(driver.requests, hasLength(1));
    });
  });
}
