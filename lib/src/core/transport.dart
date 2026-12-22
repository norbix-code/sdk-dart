import 'dart:convert';
import 'dart:io' show SocketException;

import 'config.dart';
import 'errors.dart';
import 'http_driver.dart';
import 'realtime.dart' show RealtimeRequest;

/// The response header that carries a renewed bearer token (sessions).
const String kNorbixSessionTokenHeader = 'norbix-session-token';

/// Internal HTTP transport used by every resource. You should not construct
/// this directly — the per-host clients (`NorbixApi`, `NorbixHub`) own one.
class Transport {
  Transport({
    required NorbixConfig config,
    HttpDriver? driver,
    Map<String, Object?>? defaultPathParams,
    this.projectHosts = true,
  })  : _config = config,
        _driver = driver ?? HttpClientDriver(),
        defaultPathParams = {...?defaultPathParams};

  /// Whether a project's calls go to its own host ([projectApiBaseUrl]). On
  /// for the API client, off for the Hub, whose URL is never rewritten for a
  /// project.
  final bool projectHosts;

  /// Mutable so credentials can be rotated at runtime via
  /// `client.setApiKey(...)` without rebuilding the Transport.
  ///
  /// A new config that drops a bearer token the client held is a sign-out:
  /// from then on the API key is not sent either (a signed-out person must
  /// not go on with the server's key), until [setApiKey] gives a key again
  /// or the new config carries another key. A client that never held a token
  /// is not changed.
  NorbixConfig get config => _config;
  set config(NorbixConfig next) {
    final nextKey = next.apiKey ?? '';
    if (_hasText(_config.bearerToken) && !_hasText(next.bearerToken)) {
      _keyBlocked = true;
    }
    if (nextKey.isNotEmpty && nextKey != (_config.apiKey ?? '')) {
      _keyBlocked = false;
    }
    _config = next;
  }

  NorbixConfig _config;

  /// True after a sign-out: the API key does not stand in for the missing
  /// bearer token. Cleared by [setApiKey] and by a config with another key.
  bool _keyBlocked = false;

  /// Replace the bearer token. Null or empty clears it; clearing a token the
  /// client held is a sign-out (see [config]).
  void setBearerToken(String? token) =>
      config = _config.copyWith(bearerToken: token ?? '');

  /// Replace the API key (null or empty clears it) and allow a key again
  /// after a sign-out.
  void setApiKey(String? key) {
    _config = _config.copyWith(apiKey: key ?? '');
    _keyBlocked = false;
  }

  /// The API key a call may send when there is no bearer token: none for a
  /// signed-out person.
  String? get _usableApiKey =>
      !_keyBlocked && _hasText(_config.apiKey) ? _config.apiKey : null;

  static bool _hasText(String? value) => value != null && value.isNotEmpty;

  final HttpDriver _driver;
  final Map<String, Object?> defaultPathParams;

  /// Send a request and return the parsed JSON body (Map, List, or null).
  ///
  /// Throws a typed [NorbixError] subclass on non-2xx responses or transport
  /// failures.
  ///
  /// Set [authenticated] to false for the handful of endpoints that must go
  /// out with no credentials at all — the public file link is the only one in
  /// the Files module. A public link has to work in an e-mail or in a browser
  /// on a stranger's phone, so sending a key would be wrong, not merely
  /// unnecessary.
  ///
  /// With [authenticated] true (the default) auth is sent when the client has
  /// a token, never required: a client with no key and no bearer token sends
  /// no credential header and does not throw — the gateway decides. The
  /// signed notification preview links rely on this.
  Future<Object?> send({
    required String route,
    String method = 'GET',
    Map<String, Object?>? query,
    Object? body,
    Map<String, String>? headers,
    Map<String, Object?>? pathParams,
    String? env,
    String? region,
    String? language,
    bool authenticated = true,
  }) async {
    final response = await _execute(
      route: route,
      method: method,
      query: query,
      body: body,
      headers: headers,
      pathParams: pathParams,
      env: env,
      region: region,
      language: language,
      authenticated: authenticated,
    );
    return _parseResponse(response);
  }

  /// Send a request and return the raw response body.
  ///
  /// Same pipeline as [send] — same retries, same typed errors — but the
  /// success body is handed back untouched instead of being parsed as JSON.
  /// Use it for file content: a PDF or a PNG put through [jsonDecode] is
  /// either an exception or silently corrupt text.
  Future<List<int>> sendBytes({
    required String route,
    String method = 'GET',
    Map<String, Object?>? query,
    Object? body,
    Map<String, String>? headers,
    Map<String, Object?>? pathParams,
    String? env,
    String? region,
    String? language,
    bool authenticated = true,
  }) async {
    final response = await _execute(
      route: route,
      method: method,
      query: query,
      body: body,
      headers: headers,
      pathParams: pathParams,
      env: env,
      region: region,
      language: language,
      authenticated: authenticated,
      accept: '*/*',
    );
    if (response.statusCode >= 400) {
      // Reuse the error mapping; on a failure the body is JSON, not a file.
      _parseResponse(response);
    }
    return response.bytes ?? utf8.encode(response.body);
  }

  /// Send a request and return the whole answer — status, headers and the
  /// untouched body.
  ///
  /// Same pipeline as [send] — same retries, same typed [NorbixError] for any
  /// status of 400 or more — but nothing is parsed. Use it when a header of
  /// the answer matters, like the `Mcp-Session-Id` the MCP endpoint issues on
  /// `initialize`, or when the body may be an SSE stream instead of JSON.
  Future<HttpDriverResponse> sendRaw({
    required String route,
    String method = 'GET',
    Map<String, Object?>? query,
    Object? body,
    Map<String, String>? headers,
    Map<String, Object?>? pathParams,
    String? env,
    String? region,
    String? language,
    bool authenticated = true,
    String? accept,
  }) async {
    final response = await _execute(
      route: route,
      method: method,
      query: query,
      body: body,
      headers: headers,
      pathParams: pathParams,
      env: env,
      region: region,
      language: language,
      authenticated: authenticated,
      accept: accept,
    );
    if (response.statusCode >= 400) {
      // Reuse the error mapping: it throws the typed error for the status.
      _parseResponse(response);
    }
    return response;
  }

  Future<HttpDriverResponse> _execute({
    required String route,
    required String method,
    Map<String, Object?>? query,
    Object? body,
    Map<String, String>? headers,
    Map<String, Object?>? pathParams,
    String? env,
    String? region,
    String? language,
    bool authenticated = true,
    String? accept,
  }) async {
    final allHeaders = _buildHeaders(
      headers,
      env,
      region,
      language,
      authenticated: authenticated,
      accept: accept,
    );
    // The host names the project the header names: both are read from the
    // same value, at the time of the call.
    final url = _resolveUrl(
      route: route,
      query: query,
      pathParams: pathParams,
      projectId: _headerValue(allHeaders, 'norbix-project-id'),
    );
    final encodedBody = (body == null || method.toUpperCase() == 'GET')
        ? null
        : jsonEncode(body);

    final request = HttpDriverRequest(
      method: method,
      url: url,
      headers: allHeaders,
      body: encodedBody,
      timeout: config.timeout,
    );

    // Only a call that is safe to send twice is ever sent again. A POST or a
    // PATCH that failed may already have done its work on the server — a 500
    // now really means the server failed part-way — so resending it could
    // create the record twice. The SDK sends no idempotency key, so nothing
    // makes a write safe to repeat.
    final retries = _isIdempotent(method) ? config.maxRetries : 0;

    // The token this request carries, to tell later whether it was the
    // stored bearer token (the only one a renewal may replace).
    final storedToken = config.bearerToken;
    final sentToken = storedToken != null &&
            storedToken.isNotEmpty &&
            _headerValue(allHeaders, 'authorization') == 'Bearer $storedToken'
        ? storedToken
        : null;

    final response = await _sendWithRetries(request, retries);
    // Outside the retry loop: a callback that throws must reach the caller
    // as it is, not as a transport failure that is sent again.
    _takeSessionToken(response, sentToken);
    return response;
  }

  /// Sessions: an answer to a request that carried the stored bearer token
  /// may bring a renewed one in `norbix-session-token`. Swap it in and tell
  /// the app. Never for an API key, a token in per-call headers, a call with
  /// no credentials, an empty value, or a token replaced while the request
  /// was in flight.
  void _takeSessionToken(HttpDriverResponse response, String? sentToken) {
    if (sentToken == null || config.bearerToken != sentToken) return;
    final renewed =
        _headerValue(response.headers, kNorbixSessionTokenHeader)?.trim();
    if (renewed == null || renewed.isEmpty || renewed == sentToken) return;
    config = config.copyWith(bearerToken: renewed);
    config.onSessionToken?.call(renewed);
  }

  Future<HttpDriverResponse> _sendWithRetries(
    HttpDriverRequest request,
    int retries,
  ) async {
    Object? lastError;
    for (var attempt = 0; attempt <= retries; attempt++) {
      try {
        final response = await _driver.send(request);
        if (response.statusCode >= 500 || response.statusCode == 429) {
          if (attempt < retries) {
            await Future<void>.delayed(_backoff(attempt));
            continue;
          }
        }
        return response;
      } on NorbixError {
        rethrow;
      } on SocketException catch (e) {
        lastError = NorbixTransportError(
          message: 'Network error: ${e.message}',
          details: {'osError': e.osError?.message},
        );
        if (attempt < retries) {
          await Future<void>.delayed(_backoff(attempt));
          continue;
        }
        throw lastError;
      } catch (e) {
        lastError = NorbixTransportError(
          message: 'Transport failure: $e',
          details: const {},
        );
        if (attempt < retries) {
          await Future<void>.delayed(_backoff(attempt));
          continue;
        }
        throw lastError;
      }
    }
    throw lastError as Object;
  }

  static const _idempotentMethods = {
    'GET',
    'HEAD',
    'OPTIONS',
    'PUT',
    'DELETE',
  };

  /// `true` for the HTTP methods that may be sent again after a failure.
  static bool _isIdempotent(String method) =>
      _idempotentMethods.contains(method.toUpperCase());

  Duration _backoff(int attempt) {
    // 100ms, 200ms, 400ms, ... — capped at 5s.
    final ms = (100 << attempt).clamp(100, 5000);
    return Duration(milliseconds: ms);
  }

  /// The full URL of a `GET` route that a browser navigates to (a link or a
  /// redirect, not a call). A navigation carries no headers, so the project id
  /// and a non-PROD env go into the query (`?projectId=…&env=…`), followed by
  /// [query] in order; null values are left out.
  ///
  /// The link is built on the same host as the API calls — the project's own
  /// (`https://pr-<32 hex>.api.norbix.ai`, or the template / pasted project
  /// host filled with its label) when the address serves one. The gateway's
  /// provider callback comes back to that host, so its short sign-in cookie
  /// does too; the shared host would refuse a project of another region
  /// (CM-ERRORS-PROJECTS-040) before the start runs. [env] wins over the
  /// client's env for this link.
  Uri navigationUrl({
    required String route,
    Map<String, Object?>? pathParams,
    Map<String, Object?>? query,
    String? env,
  }) {
    final projectId = config.projectId ?? _pathDefault('projectId');
    env ??= config.env;
    return _resolveUrl(
      route: route,
      pathParams: pathParams,
      projectId: projectId,
      query: <String, Object?>{
        'projectId': projectId,
        if (env.isNotEmpty && env != 'PROD') 'env': env,
        ...?query,
      },
    );
  }

  /// A request for one of the realtime routes (`/event-stream`,
  /// `/event-heartbeat`, `/event-unregister`; not versioned). Host,
  /// credentials and the project / env / region headers come from the
  /// config as it is NOW, like every call, so a renewed token is used on the
  /// next connect and heartbeat.
  RealtimeRequest realtimeRequest(String path,
      {String method = 'GET', Map<String, String> query = const {}}) {
    final hasToken = _hasText(config.bearerToken) || _usableApiKey != null;
    if (!hasToken) {
      throw const NorbixError(
        message:
            'Not authenticated. Sign the user in (or set a bearer token) before opening the realtime stream.',
        code: 'NORBIX_NOT_AUTHENTICATED',
      );
    }
    final url = _resolveUrl(
      route: path,
      query: query.isEmpty ? null : query,
      projectId: config.projectId ?? _pathDefault('projectId'),
    );
    final headers = _buildHeaders(null, null, null, null)
      ..remove('content-type');
    return RealtimeRequest(url, method, headers);
  }

  Uri _resolveUrl({
    required String route,
    Map<String, Object?>? query,
    Map<String, Object?>? pathParams,
    String? projectId,
  }) {
    var normalizedRoute = route;
    // A per-call value wins over the client default, but only when it is
    // given: resources always pass every path key (`{'projectId': null}` for
    // an omitted argument), and a null must not wipe out the default.
    final mergedPathParams = <String, Object?>{...defaultPathParams};
    pathParams?.forEach((k, v) {
      if (v != null) mergedPathParams[k] = v;
    });
    if (mergedPathParams.isNotEmpty) {
      mergedPathParams.forEach((k, v) {
        if (v == null) return;
        // A wildcard token — `{name*}` in the gateway's own spelling — is the
        // rest of the path, so its slashes have to stay slashes.
        // encodeComponent would turn them into %2F and the route would stop
        // matching. Every other segment is encoded as before.
        normalizedRoute = normalizedRoute.replaceAll(
          '{$k*}',
          '$v'.split('/').map(Uri.encodeComponent).join('/'),
        );
        normalizedRoute = normalizedRoute.replaceAll(
          '{$k}',
          Uri.encodeComponent('$v'),
        );
      });
    }
    normalizedRoute =
        normalizedRoute.replaceAll('{version}', config.apiVersion);

    // Regional routing first: when the client has a region AND the base URL
    // is an SDK default host, requests go to the regional host. Per-call
    // region overrides only set the header.
    //
    // Then the project host (API client only): on an address that serves one
    // a project's calls go to its own host — no region label on norbix.ai,
    // its DNS record already points at its region. A navigation link (the
    // social sign-in start) goes to the same host.
    final clientRegion = config.region;
    var base = clientRegion == null
        ? config.baseUrl
        : composeRegionalBaseUrl(config.baseUrl, clientRegion);
    if (projectHosts) {
      final hosts = projectApiBaseUrl(base, projectId);
      base = hosts.project;
    }
    final fullUrl = normalizedRoute.startsWith('/')
        ? '$base$normalizedRoute'
        : '$base/$normalizedRoute';

    final uri = Uri.parse(fullUrl);
    if (query == null || query.isEmpty) return uri;

    // A list (`ids`, `statuses`, `tags`, …) goes out as one entry per item
    // (`ids=a&ids=b`), the form the gateway reads; nulls in it are skipped.
    final filtered = <String, Object>{};
    query.forEach((k, v) {
      if (v == null) return;
      filtered[k] = v is Iterable
          ? [
              for (final item in v)
                if (item != null) '$item'
            ]
          : '$v';
    });
    return uri.replace(queryParameters: {
      ...uri.queryParametersAll,
      ...filtered,
    });
  }

  Map<String, String> _buildHeaders(
    Map<String, String>? extra,
    String? env,
    String? region,
    String? language, {
    bool authenticated = true,
    String? accept,
  }) {
    final out = <String, String>{
      'content-type': 'application/json',
      'accept': accept ?? 'application/json',
      ...config.defaultHeaders,
    };
    if (!authenticated) {
      // An unauthenticated call must not inherit credentials from the
      // client, not even ones a caller put in defaultHeaders.
      out.remove('authorization');
      out.remove('x-api-key');
    } else if (config.bearerToken != null && config.bearerToken!.isNotEmpty) {
      out['authorization'] = 'Bearer ${config.bearerToken}';
    } else if (_usableApiKey != null) {
      // Never for a signed-out person: see [config].
      out['x-api-key'] = _usableApiKey!;
    }
    // Environment selector: per-call override wins over the client default.
    // 'PROD' is the backend default, so the header is omitted for it.
    final resolvedEnv = env ?? config.env;
    if (resolvedEnv.isNotEmpty && resolvedEnv != 'PROD') {
      out['norbix-env'] = resolvedEnv;
    }
    // Region selector: per-call override wins over the client default. There
    // is no default region — the header is sent only when one is resolved.
    final resolvedRegion = region ?? config.region;
    if (resolvedRegion != null && resolvedRegion.isNotEmpty) {
      out['nb-region'] = resolvedRegion;
    }
    // Language: per-call override wins over the client default. There is no
    // default language — `Accept-Language` is sent only when one is resolved
    // (the gateway then answers in the project default language).
    final resolvedLanguage = language ?? config.language;
    if (resolvedLanguage != null && resolvedLanguage.isNotEmpty) {
      out['accept-language'] = resolvedLanguage;
    }
    // Tenant scope: `norbix-project-id` is the only place the gateway reads
    // the caller's project from (RequestProjectHeader), `norbix-account-id`
    // the account. Sent whenever the client has one — on unauthenticated
    // calls too, like the TypeScript SDK — and never when it has none.
    final projectId = config.projectId ?? _pathDefault('projectId');
    if (projectId != null) out['norbix-project-id'] = projectId;
    final accountId = config.accountId ?? _pathDefault('accountId');
    if (accountId != null) out['norbix-account-id'] = accountId;
    if (extra != null) out.addAll(extra);
    return out;
  }

  /// A header's value whatever the case of its name (a caller's per-call
  /// `headers` may spell it differently); the last one written wins.
  static String? _headerValue(Map<String, String> headers, String name) {
    String? value;
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == name) value = entry.value;
    }
    return (value == null || value.isEmpty) ? null : value;
  }

  /// A client-level path default as a header value; null when unset or blank.
  String? _pathDefault(String key) {
    final v = defaultPathParams[key];
    if (v == null) return null;
    final s = '$v';
    return s.isEmpty ? null : s;
  }

  Object? _parseResponse(HttpDriverResponse response) {
    final body = response.body.trim();
    final isJson = response.headers['content-type']?.contains('json') ?? false;

    Object? parsed;
    if (body.isEmpty) {
      parsed = null;
    } else if (isJson) {
      try {
        parsed = jsonDecode(body);
      } catch (_) {
        parsed = body;
      }
    } else {
      parsed = body;
    }

    if (response.statusCode >= 400) {
      final retryAfter = response.headers['retry-after'];
      throw NorbixError.fromBody(
        status: response.statusCode,
        body: parsed,
        extraDetails: {
          if (retryAfter != null) 'retryAfter': retryAfter,
        },
      );
    }

    // A 2xx does not mean the call worked: the gateway answers a business
    // refusal with HTTP 200 and responseStatus.isSuccess = false, and that is
    // a failure the caller must see (10b-files, issue #67). File content goes
    // through sendBytes, which never reaches this line on a success.
    if (norbixBodySaysItFailed(parsed)) {
      throw NorbixError.fromBody(status: response.statusCode, body: parsed);
    }

    return parsed;
  }

  void close() => _driver.close();
}
