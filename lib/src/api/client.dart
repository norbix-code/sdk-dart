// GENERATED FILE. Do not edit by hand.
// Regenerate with: python3 tool/generate_resources.py

import '../core/config.dart';
import '../core/http_driver.dart';
import '../core/transport.dart';

import 'resources/ai_chat.dart';
import 'resources/api_keys.dart';
import 'resources/auth.dart';
import 'resources/code.dart';
import 'resources/database.dart';
import 'resources/files.dart';
import 'resources/logs.dart';
import 'resources/payments.dart';
import 'resources/public_projects.dart';
import 'resources/user_auth.dart';
import 'resources/users.dart';
import '../core/realtime.dart';

/// Default base URL for the public Norbix Api host.
const String kNorbixApiDefaultBaseUrl = 'https://api.norbix.ai';

/// Norbix Api client.
///
/// Resources are exposed as direct properties — for example
/// `client.apiKeys.someMethod(...)` — so callers do NOT navigate
/// a redundant `client.xxx.apiKeys` namespace.
class NorbixApi {
  /// Build a client. Defaults to the public Norbix host. To point at a
  /// custom domain or a local instance (e.g. `https://api.norbix.isidos.lt` or
  /// `http://localhost:5000`), pass a [NorbixConfig] with the desired URL.
  ///
  /// ```dart
  /// final client = NorbixApi();                          // public host
  /// final client = NorbixApi(
  ///   config: NorbixConfig(
  ///     baseUrl: 'http://localhost:5000',
  ///     apiKey: 'nbx_dev_...',
  ///   ),
  /// );
  ///
  /// // A Flutter app signing users in: the bearer token carries no project,
  /// // so name it — it is sent as the `norbix-project-id` header.
  /// final client = NorbixApi(projectId: 'prj_...');
  /// client.setBearerToken(userToken);
  /// ```
  NorbixApi({
    NorbixConfig? config,
    HttpDriver? driver,
    String? env,
    String? region,
    String? language,
    String? projectId,
    String? accountId,
  }) : _transport = Transport(
          config: () {
            var cfg = config ?? NorbixConfig(baseUrl: kNorbixApiDefaultBaseUrl);
            if (env != null) cfg = cfg.copyWith(env: env);
            if (region != null) cfg = cfg.copyWith(region: region);
            if (language != null) cfg = cfg.copyWith(language: language);
            if (projectId != null) cfg = cfg.copyWith(projectId: projectId);
            if (accountId != null) cfg = cfg.copyWith(accountId: accountId);
            return cfg;
          }(),
          driver: driver,
        );

  /// Build a client that reads its base URL and credentials from
  /// environment variables. Falls back to the public host when the
  /// URL var is not set, so callers always get a usable client.
  ///
  /// Recognised variables:
  ///   NORBIX_API_BASE_URL        (default https://api.norbix.ai)
  ///   NORBIX_API_KEY
  ///   NORBIX_API_BEARER_TOKEN
  ///   NORBIX_API_VERSION        (default v3)
  ///   NORBIX_API_TIMEOUT_MS
  ///   NORBIX_API_MAX_RETRIES
  ///   NORBIX_API_REGION
  ///   NORBIX_API_LANGUAGE        (sent as Accept-Language)
  ///   NORBIX_API_PROJECT_ID      (sent as norbix-project-id)
  ///   NORBIX_API_ACCOUNT_ID      (sent as norbix-account-id)
  factory NorbixApi.fromEnv({
    Map<String, String>? overrides,
    HttpDriver? driver,
  }) {
    final cfg = NorbixConfig.fromEnv(
      defaultBaseUrl: kNorbixApiDefaultBaseUrl,
      baseUrlVar: 'NORBIX_API_BASE_URL',
      apiKeyVar: 'NORBIX_API_KEY',
      bearerTokenVar: 'NORBIX_API_BEARER_TOKEN',
      apiVersionVar: 'NORBIX_API_VERSION',
      timeoutMsVar: 'NORBIX_API_TIMEOUT_MS',
      maxRetriesVar: 'NORBIX_API_MAX_RETRIES',
      envVar: 'NORBIX_API_ENV',
      regionVar: 'NORBIX_API_REGION',
      languageVar: 'NORBIX_API_LANGUAGE',
      projectIdVar: 'NORBIX_API_PROJECT_ID',
      accountIdVar: 'NORBIX_API_ACCOUNT_ID',
      overrides: overrides,
    );
    return NorbixApi(config: cfg, driver: driver);
  }

  final Transport _transport;

  /// Currently active configuration. Mutate via [setApiKey], [setBearerToken],
  /// or by passing a new [NorbixConfig] at construction time.
  NorbixConfig get config => _transport.config;

  /// Replace the API key without rebuilding the client. Null or empty clears
  /// it. After a sign-out (`setBearerToken(null)`) this is what makes the
  /// client use a key again.
  void setApiKey(String? key) => _transport.setApiKey(key);

  /// Replace the bearer token without rebuilding the client.
  /// A realtime client for the signed-in user: it receives the events a
  /// workflow `sse.publish` step or a trigger's SSE action sends to this
  /// user (and, with [NorbixRealtimeChannels.inApp] in [channels], the ones
  /// sent to everyone). It uses this client's host and credentials as they
  /// are at each connect, so sign the user in first.
  ///
  /// ```dart
  /// final realtime = api.realtime();
  /// realtime.on('picture.progress', (e) => print(e.string('percent')));
  /// await realtime.connect();
  /// ```
  NorbixRealtimeClient realtime({
    List<String> channels = const [],
    NorbixRealtimeReconnect reconnect = const NorbixRealtimeReconnect(),
    SseConnector? connector,
  }) =>
      NorbixRealtimeClient(
        requests: (path, method, query) =>
            _transport.realtimeRequest(path, method: method, query: query),
        channels: channels,
        reconnect: reconnect,
        connector: connector,
      );

  /// Null or empty clears the token. Clearing a token the client held is a
  /// sign-out: the client does not fall back to its API key (from the config
  /// or `NORBIX_*_API_KEY`); calls go out with no credentials until a new
  /// token, a sign-in or [setApiKey]. A client that never held a token is not
  /// changed.
  void setBearerToken(String? token) => _transport.setBearerToken(token);

  /// Project environment all requests target (sent as the `norbix-env`
  /// header). Defaults to `PROD`.
  String get env => _transport.config.env;

  /// Switch the project environment for subsequent requests. Pass `'PROD'`
  /// (or `null`) to return to production.
  void setEnv(String? env) =>
      _transport.config = _transport.config.copyWith(env: env ?? 'PROD');

  /// Norbix region all requests target (sent as the `nb-region` header and —
  /// when the base URL is the SDK default and the calls are not on a
  /// project's own host — used to route to the regional host). Null (the
  /// default) means no region: no header is sent.
  String? get region => _transport.config.region;

  /// Switch the Norbix region for subsequent requests. Pass `null` to clear
  /// it (no header). A project's calls stay on the project's own host, which
  /// carries no region label; with no project id (or one that is not a Norbix
  /// project id) and the SDK default base URL, the regional host
  /// (`https://{region}.api.norbix.ai`) is used. A custom base URL is never
  /// rewritten. Per-call `region` arguments still override this for
  /// individual requests (header only).
  void setRegion(String? region) =>
      _transport.config = _transport.config.copyWith(region: region ?? '');

  /// Preferred response language, sent as the `Accept-Language` header (a
  /// tag like `lt` or a q-weighted list like `lt-LT, en;q=0.8`). Null (the
  /// default) means no header: the gateway answers in the project default
  /// language. The answered language comes back in `Content-Language`.
  String? get language => _transport.config.language;

  /// Switch the preferred language for subsequent requests. Pass `null` to
  /// clear it (no `Accept-Language` header). Per-call `language` arguments
  /// still override this for individual requests.
  void setLanguage(String? language) =>
      _transport.config = _transport.config.copyWith(language: language ?? '');

  /// Project every request is scoped to, sent as the `norbix-project-id`
  /// header. Null (the default) means no header. On the SDK default base URL
  /// the calls also go to the project's own host
  /// (`https://pr-<32 hex>.api.norbix.ai`).
  String? get projectId => _transport.config.projectId;

  /// Set the project for subsequent requests — e.g. once a Flutter app knows
  /// which project the signed-in user works in. Pass `null` to clear it (no
  /// header). Host and header follow together: the next call goes to the new
  /// project's own host.
  void setProjectId(String? projectId) => _transport.config =
      _transport.config.copyWith(projectId: projectId ?? '');

  /// Account every request is scoped to, sent as the `norbix-account-id`
  /// header. Null (the default) means no header.
  String? get accountId => _transport.config.accountId;

  /// Set the account for subsequent requests. Pass `null` to clear it (no
  /// header).
  void setAccountId(String? accountId) => _transport.config =
      _transport.config.copyWith(accountId: accountId ?? '');

  /// Replace the entire configuration. Useful for switching environments
  /// (staging <-> production) at runtime.
  void setConfig(NorbixConfig config) => _transport.config = config;

  late final AiChatResource aiChat = AiChatResource(_transport);
  late final ApiKeysResource apiKeys = ApiKeysResource(_transport);
  late final AuthResource auth = AuthResource(_transport);
  late final CodeResource code = CodeResource(_transport);
  late final DatabaseResource database = DatabaseResource(_transport);
  late final FilesResource files = FilesResource(_transport);
  late final LogsResource logs = LogsResource(_transport);
  late final PaymentsResource payments = PaymentsResource(_transport);
  late final PublicProjectsResource publicProjects =
      PublicProjectsResource(_transport);
  late final UserAuthResource userAuth = UserAuthResource(_transport);
  late final UsersResource users = UsersResource(_transport);

  /// Closes the underlying HTTP client. Call when you are done.
  void close() => _transport.close();
}
