// GENERATED FILE. Do not edit by hand.
// Regenerate with: python3 tool/generate_resources.py

import 'dart:io' show Platform;

import '../core/config.dart';
import '../core/http_driver.dart';
import '../core/transport.dart';

import 'resources/accounts.dart';
import 'resources/ai_integrations.dart';
import 'resources/api_keys.dart';
import 'resources/auth.dart';
import 'resources/code.dart';
import 'resources/contacts.dart';
import 'resources/database.dart';
import 'resources/echo.dart';
import 'resources/email_notifications.dart';
import 'resources/email_unsubscribe.dart';
import 'resources/environments.dart';
import 'resources/files.dart';
import 'resources/integrations.dart';
import 'resources/logs.dart';
import 'resources/membership.dart';
import 'resources/payments.dart';
import 'resources/projects.dart';
import 'resources/push_notifications.dart';
import 'resources/resources.dart';
import 'resources/scheduler.dart';
import 'resources/triggers.dart';
import 'resources/sms_notifications.dart';
import 'resources/user_notification_preferences.dart';
import 'resources/webhooks.dart';
import '../core/realtime.dart';

/// Default base URL for the public Norbix Hub host.
const String kNorbixHubDefaultBaseUrl = 'https://hub.norbix.ai';

/// Norbix Hub client.
///
/// Resources are exposed as direct properties — for example
/// `client.accounts.someMethod(...)` — so callers do NOT navigate
/// a redundant `client.xxx.accounts` namespace.
class NorbixHub {
  /// Build a client. Defaults to the public Norbix host. To point at a
  /// custom domain or a local instance (e.g. `https://api.norbix.isidos.lt` or
  /// `http://localhost:5000`), pass a [NorbixConfig] with the desired URL.
  ///
  /// ```dart
  /// final client = NorbixHub();                          // public host
  /// final client = NorbixHub(
  ///   config: NorbixConfig(
  ///     baseUrl: 'http://localhost:5000',
  ///     apiKey: 'nbx_dev_...',
  ///   ),
  /// );
  /// ```
  ///
  /// [projectId] and [accountId] (or the same fields on [config]) fill the
  /// `{projectId}` / `{accountId}` route segments AND are sent as the
  /// `norbix-project-id` / `norbix-account-id` headers the gateway reads the
  /// caller's scope from. An explicit argument wins over the config field.
  NorbixHub({
    NorbixConfig? config,
    HttpDriver? driver,
    Object? projectId,
    Object? accountId,
    String? env,
    String? region,
    String? language,
  }) : this._(
          _withScope(
            _withLanguage(
              _withRegion(
                _withEnv(
                  config ?? NorbixConfig(baseUrl: kNorbixHubDefaultBaseUrl),
                  env,
                ),
                region,
              ),
              language,
            ),
            projectId,
            accountId,
          ),
          driver,
          projectId,
          accountId,
        );

  NorbixHub._(
    NorbixConfig config,
    HttpDriver? driver,
    Object? projectId,
    Object? accountId,
  ) : _transport = Transport(
          config: config,
          driver: driver,
          projectHosts: false,
          defaultPathParams: {
            'projectId': projectId ?? config.projectId,
            'accountId': accountId ?? config.accountId,
          },
        );

  /// Apply optional `projectId` / `accountId` overrides on top of a config so
  /// they are sent as headers too. A null argument keeps the config's value.
  static NorbixConfig _withScope(
    NorbixConfig config,
    Object? projectId,
    Object? accountId,
  ) =>
      config.copyWith(
        projectId: projectId == null ? null : '$projectId',
        accountId: accountId == null ? null : '$accountId',
      );

  /// Apply an optional `env` override on top of a config without losing its
  /// other fields. When `env` is null the config's own value (default `PROD`)
  /// is kept.
  static NorbixConfig _withEnv(NorbixConfig config, String? env) =>
      env == null ? config : config.copyWith(env: env);

  /// Apply an optional `region` override on top of a config without losing
  /// its other fields. When `region` is null the config's own value (default
  /// none) is kept.
  static NorbixConfig _withRegion(NorbixConfig config, String? region) =>
      region == null ? config : config.copyWith(region: region);

  /// Apply an optional `language` override on top of a config without losing
  /// its other fields. When `language` is null the config's own value
  /// (default none) is kept.
  static NorbixConfig _withLanguage(NorbixConfig config, String? language) =>
      language == null ? config : config.copyWith(language: language);

  /// Build a client that reads its base URL and credentials from
  /// environment variables. Falls back to the public host when the
  /// URL var is not set, so callers always get a usable client.
  ///
  /// Recognised variables:
  ///   NORBIX_HUB_BASE_URL        (default https://hub.norbix.ai)
  ///   NORBIX_HUB_API_KEY
  ///   NORBIX_HUB_BEARER_TOKEN
  ///   NORBIX_HUB_VERSION        (default v3)
  ///   NORBIX_HUB_TIMEOUT_MS
  ///   NORBIX_HUB_MAX_RETRIES
  ///   NORBIX_HUB_PROJECT_ID      (route segment + norbix-project-id header)
  ///   NORBIX_HUB_ACCOUNT_ID      (route segment + norbix-account-id header)
  ///   NORBIX_HUB_REGION
  ///   NORBIX_HUB_LANGUAGE        (sent as Accept-Language)
  factory NorbixHub.fromEnv({
    Map<String, String>? overrides,
    HttpDriver? driver,
  }) {
    final env = <String, String>{
      ...Platform.environment,
      ...?overrides,
    };
    final projectId = env['NORBIX_HUB_PROJECT_ID'];
    final accountId = env['NORBIX_HUB_ACCOUNT_ID'];
    final cfg = NorbixConfig.fromEnv(
      defaultBaseUrl: kNorbixHubDefaultBaseUrl,
      baseUrlVar: 'NORBIX_HUB_BASE_URL',
      apiKeyVar: 'NORBIX_HUB_API_KEY',
      bearerTokenVar: 'NORBIX_HUB_BEARER_TOKEN',
      apiVersionVar: 'NORBIX_HUB_VERSION',
      timeoutMsVar: 'NORBIX_HUB_TIMEOUT_MS',
      maxRetriesVar: 'NORBIX_HUB_MAX_RETRIES',
      envVar: 'NORBIX_HUB_ENV',
      regionVar: 'NORBIX_HUB_REGION',
      languageVar: 'NORBIX_HUB_LANGUAGE',
      projectIdVar: 'NORBIX_HUB_PROJECT_ID',
      accountIdVar: 'NORBIX_HUB_ACCOUNT_ID',
      overrides: overrides,
    );
    return NorbixHub(
      config: cfg,
      driver: driver,
      projectId: projectId,
      accountId: accountId,
    );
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
  /// A realtime client on the Hub host with this client's credentials.
  /// End-user apps use `NorbixApi.realtime()`.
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

  /// Replace the entire configuration. Useful for switching environments
  /// (staging <-> production) at runtime. A `projectId` / `accountId` on the
  /// new config also becomes the route default; when the new config has none
  /// the current project and account are kept.
  void setConfig(NorbixConfig config) {
    _transport.config = config;
    if (config.projectId != null) {
      _transport.defaultPathParams['projectId'] = config.projectId;
    }
    if (config.accountId != null) {
      _transport.defaultPathParams['accountId'] = config.accountId;
    }
  }

  /// Project environment all requests target (sent as the `norbix-env`
  /// header). Defaults to `PROD`.
  String get env => _transport.config.env;

  /// Switch the project environment for subsequent requests. Pass `'PROD'`
  /// (or `null`) to return to production. Per-call `env` arguments still
  /// override this for individual requests.
  void setEnv(String? env) =>
      _transport.config = _transport.config.copyWith(env: env ?? 'PROD');

  /// Norbix region all requests target (sent as the `nb-region` header and —
  /// when the base URL is the SDK default — used to route to the regional
  /// host). Null (the default) means no region: no header is sent.
  String? get region => _transport.config.region;

  /// Switch the Norbix region for subsequent requests. Pass `null` to clear
  /// it (no header, default host). When the base URL is the SDK default the
  /// regional host (`https://{region}.hub.norbix.ai`) is used; a custom base
  /// URL is never rewritten. Per-call `region` arguments still override this
  /// for individual requests (header only).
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

  /// Project context: fills routes that include `{projectId}` and is sent as
  /// the `norbix-project-id` header on every request. Per-call parameters
  /// still override the route segment.
  Object? get projectId => _transport.defaultPathParams['projectId'];

  /// Set or replace the default project context at runtime (route segment
  /// and header). Pass `null` to clear both.
  void setProjectId(Object? projectId) {
    _transport.defaultPathParams['projectId'] = projectId;
    _transport.config = _transport.config
        .copyWith(projectId: projectId == null ? '' : '$projectId');
  }

  /// Account context: fills routes that include `{accountId}` and is sent as
  /// the `norbix-account-id` header on every request. Per-call parameters
  /// still override the route segment.
  Object? get accountId => _transport.defaultPathParams['accountId'];

  /// Set or replace the default account context at runtime (route segment
  /// and header). Pass `null` to clear both.
  void setAccountId(Object? accountId) {
    _transport.defaultPathParams['accountId'] = accountId;
    _transport.config = _transport.config
        .copyWith(accountId: accountId == null ? '' : '$accountId');
  }

  late final AccountsResource accounts = AccountsResource(_transport);
  late final AiIntegrationsResource aiIntegrations =
      AiIntegrationsResource(_transport);
  late final ApiKeysResource apiKeys = ApiKeysResource(_transport);
  late final AuthResource auth = AuthResource(_transport);
  late final CodeResource code = CodeResource(_transport);
  late final ContactsResource contacts = ContactsResource(_transport);
  late final DatabaseResource database = DatabaseResource(_transport);
  late final EchoResource echo = EchoResource(_transport);
  late final EmailNotificationsResource emailNotifications =
      EmailNotificationsResource(_transport);
  late final EmailUnsubscribeResource emailUnsubscribe =
      EmailUnsubscribeResource(_transport);
  late final EnvironmentsResource environments =
      EnvironmentsResource(_transport);
  late final FilesResource files = FilesResource(_transport);
  late final IntegrationsResource integrations =
      IntegrationsResource(_transport);
  late final LogsResource logs = LogsResource(_transport);
  late final MembershipResource membership = MembershipResource(_transport);
  late final PaymentsResource payments = PaymentsResource(_transport);
  late final ProjectsResource projects = ProjectsResource(_transport);
  late final PushNotificationsResource pushNotifications =
      PushNotificationsResource(_transport);
  late final ResourcesResource resources = ResourcesResource(_transport);
  late final SchedulerResource scheduler = SchedulerResource(_transport);

  /// Trigger endpoints that span every module.
  late final TriggersResource triggers = TriggersResource(_transport);
  late final SmsNotificationsResource smsNotifications =
      SmsNotificationsResource(_transport);
  late final UserNotificationPreferencesResource userNotificationPreferences =
      UserNotificationPreferencesResource(_transport);
  late final WebhooksResource webhooks = WebhooksResource(_transport);

  /// Closes the underlying HTTP client. Call when you are done.
  void close() => _transport.close();
}
