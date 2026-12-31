// GENERATED FILE. Do not edit by hand.
// Regenerate with: dart run tool/generate_resources.dart

import '../../core/pkce.dart';
import '../../core/resource.dart';
import '../../core/social.dart';

/// Project membership users (create, list, block, invite, register variants).
class UsersResource extends Resource {
  UsersResource(super.transport);

  /// `PUT /{version}/membership/auth/assign-roles`
  Future<Object?> assignRolePermissions(
      {Map<String, Object?>? query,
      Object? body,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/membership/auth/assign-roles',
      method: 'PUT',
      query: query,
      body: body,
      headers: headers,
      pathParams: null,
    );
  }

  /// `PATCH /{version}/membership/auth/block`
  Future<Object?> blockUser(
      {Map<String, Object?>? query,
      Object? body,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/membership/auth/block',
      method: 'PATCH',
      query: query,
      body: body,
      headers: headers,
      pathParams: null,
    );
  }

  /// `DELETE /{version}/membership/auth`
  Future<Object?> deleteUser(
      {Map<String, Object?>? query,
      Object? body,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/membership/auth',
      method: 'DELETE',
      query: query,
      body: body,
      headers: headers,
      pathParams: null,
    );
  }

  /// `GET /{version}/membership/auth/{id}`
  Future<Object?> getUser(
      {required Object id,
      Map<String, Object?>? query,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/membership/auth/{id}',
      method: 'GET',
      query: query,
      headers: headers,
      pathParams: <String, Object?>{'id': id},
    );
  }

  /// `GET /{version}/membership/auth/{id}/preferences`
  Future<Object?> getUserPreferences(
      {required Object id,
      Map<String, Object?>? query,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/membership/auth/{id}/preferences',
      method: 'GET',
      query: query,
      headers: headers,
      pathParams: <String, Object?>{'id': id},
    );
  }

  /// `GET /{version}/membership/auth`
  Future<Object?> getUsers(
      {Map<String, Object?>? query, Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/membership/auth',
      method: 'GET',
      query: query,
      headers: headers,
      pathParams: null,
    );
  }

  /// `POST /{version}/membership/auth/invite`
  Future<Object?> inviteUser(
      {Map<String, Object?>? query,
      Object? body,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/membership/auth/invite',
      method: 'POST',
      query: query,
      body: body,
      headers: headers,
      pathParams: null,
    );
  }

  /// `POST /{version}/membership/auth/{UserId}/link-identity`
  ///
  /// Finishes a link as the same signed-in user who started it. Body:
  /// `{'code': …}`, the one-time link code from the return page.
  Future<Object?> linkIdentity(
      {required Object userId,
      Map<String, Object?>? query,
      Object? body,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/membership/auth/{UserId}/link-identity',
      method: 'POST',
      query: query,
      body: body,
      headers: headers,
      pathParams: <String, Object?>{'UserId': userId},
    );
  }

  /// `POST /{version}/membership/auth/{UserId}/link-identity/start`
  ///
  /// Starts linking a social provider to the signed-in user (yourself only).
  /// Body: `{'provider': …, 'returnUrl'?: …, 'codeChallenge'?: …}` —
  /// `returnUrl` is a page on an allowed origin or one of the project's app
  /// return addresses. Answers
  /// `{'authorizeUrl': …}`; send the browser there.
  Future<Object?> startLinkIdentity(
      {required Object userId,
      Map<String, Object?>? query,
      Object? body,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/membership/auth/{UserId}/link-identity/start',
      method: 'POST',
      query: query,
      body: body,
      headers: headers,
      pathParams: <String, Object?>{'UserId': userId},
    );
  }

  /// `POST /{version}/membership/auth/social/{Provider}/exchange`
  ///
  /// Trades the one-time code from the social sign-in return page (2
  /// minutes, once) for the project JWT. Body: `{'code': …}`. Answers
  /// `bearerToken`, `userId`, `displayName`, `expiresAt`,
  /// `meta.credentialVersion`. Sends no credentials: the gateway judges any
  /// token it gets, even here, and refuses an old one.
  Future<Object?> exchangeSocialSignInCode(
      {required Object provider,
      Map<String, Object?>? query,
      Object? body,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/membership/auth/social/{Provider}/exchange',
      method: 'POST',
      query: query,
      body: body,
      headers: headers,
      pathParams: <String, Object?>{'Provider': provider},
      authenticated: false,
    );
  }

  /// The URL that starts a project social sign-in:
  /// `GET {api}/{version}/membership/auth/social/{provider}?projectId=…[&env=…][&returnUrl=…][&codeChallenge=…]`.
  ///
  /// Not a call: open it in the system browser (ASWebAuthenticationSession /
  /// Custom Tabs / `flutter_web_auth_2`, not an embedded web view) and the
  /// gateway redirects to the provider. Built on the project's own API host,
  /// the same host as the API calls (the public config's `startUrl`). A
  /// navigation carries no headers, so the project id and a non-PROD env
  /// travel in the query; [env] wins over the client's env.
  /// [provider]: google, apple, microsoft, github, facebook, x or okta.
  /// [returnUrl]: where the user lands — an https page whose origin is in
  /// the project's allowed origins (http only on localhost), or exactly one
  /// of the project's **app return addresses** (Membership → App return
  /// addresses, e.g. `com.example.app://auth/callback`). Not sent: the
  /// environment's Admin Portal `/oauth/callback`. It gets
  /// `?code=…&provider=…` (or `?error=…`); trade the code with
  /// [exchangeSocialSignInCode] within 2 minutes. [codeChallenge]: PKCE S256
  /// from `createPkcePair()`; the exchange then needs `codeVerifier` in its
  /// body.
  ///
  /// Hand-written: the start route answers a 302, so it has no call method.
  Uri socialSignInUrl(String provider,
      {String? returnUrl, String? codeChallenge, String? env}) {
    return transport.navigationUrl(
      route: '/{version}/membership/auth/social/{provider}',
      env: env,
      pathParams: <String, Object?>{'provider': provider},
      query: <String, Object?>{
        'returnUrl': returnUrl,
        'codeChallenge': codeChallenge,
      },
    );
  }

  /// The browser way for apps (iOS, Android, Flutter, desktop), step 1 of 2:
  /// the start link for the system browser auth session, with PKCE.
  ///
  /// Makes a fresh PKCE pair and builds [socialSignInUrl] with [returnUrl]
  /// and the challenge. [returnUrl] is your app link
  /// (`com.example.app://auth/callback`, or a universal / App Link), saved
  /// in Norbix Cloud under Membership → App return addresses. [env] wins
  /// over the client's env; give the same one to [completeSocialSignIn].
  ///
  /// Open [SocialSignInStart.url] with `flutter_web_auth_2`
  /// (`FlutterWebAuth2.authenticate(url:, callbackUrlScheme:)`),
  /// ASWebAuthenticationSession or Custom Tabs — never an embedded web view —
  /// and keep [SocialSignInStart.codeVerifier] in memory. Sends nothing. On
  /// a phone, the native way ([signInWithIdToken]) needs no browser.
  ///
  /// Hand-written.
  SocialSignInStart beginSocialSignIn(String provider,
      {required String returnUrl, String? env}) {
    if (returnUrl.trim().isEmpty) {
      throw ArgumentError.value(returnUrl, 'returnUrl',
          'your app link, saved in Norbix Cloud under Membership → App return addresses (e.g. com.example.app://auth/callback)');
    }
    final pkce = createPkcePair();
    return SocialSignInStart(
      url: socialSignInUrl(provider,
          returnUrl: returnUrl, codeChallenge: pkce.codeChallenge, env: env),
      codeVerifier: pkce.codeVerifier,
      provider: provider,
      env: env,
    );
  }

  /// `POST /{version}/membership/auth/social/{Provider}/id-token` — the native
  /// way on a phone: sign in with the token the provider's own sign-in gave
  /// the app (`sign_in_with_apple`, `google_sign_in`, `flutter_facebook_auth`),
  /// no browser. Same answer as the code exchange, as [SocialSignedIn].
  ///
  /// - [provider]: google, apple, microsoft, facebook or okta (GitHub and X
  ///   have no ID token: use the browser way).
  /// - [idToken]: the provider's ID token (a JWT). Its audience must be the
  ///   integration's client id or a native client id (Google
  ///   `nativeClientIds`), the app bundle id / Services ID (Apple), or the app
  ///   id (Facebook Limited Login).
  /// - [accessToken]: Facebook on Android only — the Facebook access token,
  ///   sent instead of an ID token.
  /// - [rawNonce]: the random string the app made ([NorbixNonce.make]) before
  ///   it asked the provider. Required when the token carries a nonce.
  /// - [givenName] / [familyName]: Apple only, from the first sign-in (Apple
  ///   never puts the name in the token).
  /// - [env]: the environment to sign in to (default: the client's).
  ///
  /// Sends no credentials. The SDK does not store the token: call
  /// `api.setBearerToken(result.bearerToken)`. A refusal throws, as every
  /// call does: CM-ERRORS-MEMBERSHIP-063 (token not valid, `meta.Reason`),
  /// -049 (provider not offered), -054 (refused: `email_in_use`,
  /// `invite_only`, …), -068 (409: the e-mail already has a password account
  /// — read it with `socialMergeRequiredOf(e)` and finish with
  /// [mergeSocialSignIn]).
  ///
  /// Hand-written.
  Future<SocialSignedIn> signInWithIdToken(String provider,
      {String? idToken,
      String? accessToken,
      String? rawNonce,
      String? givenName,
      String? familyName,
      String? env,
      Map<String, String>? headers}) async {
    String? given(String? v) => (v == null || v.trim().isEmpty) ? null : v;
    final body = <String, Object?>{
      if (given(idToken) != null) 'idToken': idToken,
      if (given(accessToken) != null) 'accessToken': accessToken,
    };
    if (body.isEmpty) {
      throw ArgumentError(
          'idToken is required (or accessToken for Facebook on Android)');
    }
    if (given(rawNonce) != null) body['rawNonce'] = rawNonce;
    if (given(givenName) != null) body['givenName'] = givenName!.trim();
    if (given(familyName) != null) body['familyName'] = familyName!.trim();
    final response = await transport.send(
      route: '/{version}/membership/auth/social/{Provider}/id-token',
      method: 'POST',
      body: body,
      headers: headers,
      pathParams: <String, Object?>{'Provider': provider},
      env: env,
      authenticated: false,
    );
    return _signedIn(provider, response, 'the id-token sign-in');
  }

  /// Native apps, step 2 of 2 (works for a web return page too): read the
  /// callback URL the browser came back with and, for a sign-in code,
  /// exchange it.
  ///
  /// [callbackUrl] is the [Uri] or [String] the auth session answered (or
  /// only its query). In this order:
  ///
  /// 1. `error=merge_required&ticket=…` → [SocialMergeRequired] carrying the
  ///    [codeVerifier] and [env] you passed, no call — ask for the password
  ///    and finish with [mergeSocialSignIn]; any other `error=…` →
  ///    [SocialSignInError], no call;
  /// 2. `intent=link` → [SocialLinkCode], no call (an exchange would use the
  ///    link code up) — finish it with [linkIdentity];
  /// 3. no `code` or no `provider` → [SocialNoReturn], no call;
  /// 4. otherwise `POST …/social/{provider}/exchange` with `{code,
  ///    codeVerifier}` (the provider from the callback; `codeVerifier` left
  ///    out when null), no credentials, [env] as `norbix-env` →
  ///    [SocialSignedIn].
  ///
  /// [codeVerifier]: [SocialSignInStart.codeVerifier] — required when the
  /// start sent a challenge, refused when it did not
  /// (CM-ERRORS-MEMBERSHIP-058). [env]: the same as at the start. A refused
  /// exchange throws, as every call does (CM-ERRORS-MEMBERSHIP-051: the code
  /// is used, expired or unknown). The SDK does not store the token: call
  /// `api.setBearerToken(result.bearerToken)`.
  ///
  /// Hand-written.
  Future<SocialSignInCompletion> completeSocialSignIn(Object? callbackUrl,
      {String? codeVerifier, String? env, Map<String, String>? headers}) async {
    final answer = parseSocialReturn(callbackUrl);
    final SocialSignInCode signIn;
    switch (answer) {
      case SocialSignInCode():
        signIn = answer;
      case SocialLinkCode():
        return answer;
      // Before SocialSignInError: a merge keeps the verifier of the start.
      case SocialMergeRequired():
        return answer.withStart(codeVerifier: codeVerifier, env: env);
      case SocialSignInError():
        return answer;
      case SocialNoReturn():
        return answer;
    }
    final response = await transport.send(
      route: '/{version}/membership/auth/social/{Provider}/exchange',
      method: 'POST',
      body: <String, Object?>{
        'code': signIn.code,
        if (codeVerifier != null) 'codeVerifier': codeVerifier,
      },
      headers: headers,
      pathParams: <String, Object?>{'Provider': signIn.provider},
      env: env,
      authenticated: false,
    );
    return _signedIn(signIn.provider, response, 'the social sign-in exchange');
  }

  /// `POST /{version}/membership/auth/social/{Provider}/merge` — the merge
  /// step of a social sign-in: the e-mail the provider gave already belongs
  /// to a password account of this project, and the sign-in answered
  /// `merge_required` with a [ticket] (a [SocialMergeRequired] from
  /// [completeSocialSignIn], or `socialMergeRequiredOf(e)` on the error
  /// [signInWithIdToken] threw). Send the ticket with that account's
  /// [password]: the e-mail is verified, the provider is linked, the person
  /// is signed in. Same answer as the exchange, as [SocialSignedIn].
  ///
  /// - [provider]: google, apple, facebook or github — the one that answered.
  /// - [ticket]: short-lived, 5 password tries; each wrong try also counts
  ///   toward the account's own lockout.
  /// - [password]: the existing account's password, sent as typed.
  /// - [codeVerifier]: the PKCE verifier of a browser start
  ///   ([SocialMergeRequired.codeVerifier]) — required when the start sent a
  ///   challenge; leave it out after a native id-token sign-in. A wrong or
  ///   missing one spends the ticket. Blank is left out.
  /// - [env]: the same env as the sign-in ([SocialMergeRequired.env]).
  ///
  /// Sends no credentials. The SDK does not store the token: call
  /// `api.setBearerToken(result.bearerToken)`. A refusal throws, as every
  /// call does: CM-ERRORS-MEMBERSHIP-069 (401, wrong password —
  /// `socialMergeAttemptsLeft(e)` reads `context.AttemptsLeft`; at 0 the
  /// ticket is spent), -070 (400, the ticket is unknown, used up, expired,
  /// for another provider, or the verifier is wrong: start the sign-in
  /// again), -054 (`account_locked`, `user_blocked`). An older gateway
  /// answers 404 and keeps refusing the sign-in with `email_in_use`.
  ///
  /// Hand-written.
  Future<SocialSignedIn> mergeSocialSignIn(String provider,
      {required String ticket,
      required String password,
      String? codeVerifier,
      String? env,
      Map<String, String>? headers}) async {
    if (ticket.trim().isEmpty) {
      throw ArgumentError.value(ticket, 'ticket',
          'the ticket of the merge_required answer (SocialMergeRequired.ticket)');
    }
    if (password.isEmpty) {
      throw ArgumentError.value(
          password, 'password', "the existing account's password");
    }
    final response = await transport.send(
      route: '/{version}/membership/auth/social/{Provider}/merge',
      method: 'POST',
      body: <String, Object?>{
        'ticket': ticket,
        'password': password,
        if (codeVerifier != null && codeVerifier.trim().isNotEmpty)
          'codeVerifier': codeVerifier,
      },
      headers: headers,
      pathParams: <String, Object?>{'Provider': provider},
      env: env,
      authenticated: false,
    );
    return _signedIn(provider, response, 'the social sign-in merge');
  }

  static SocialSignedIn _signedIn(
      String provider, Object? response, String what) {
    final map = response is Map
        ? response.map((k, v) => MapEntry('$k', v as Object?))
        : const <String, Object?>{};
    final token = map['bearerToken'];
    if (token is! String || token.isEmpty) {
      throw FormatException('$what answered without a bearerToken');
    }
    final meta = map['meta'];
    return SocialSignedIn(
      provider: provider,
      bearerToken: token,
      response: map,
      userId: map['userId']?.toString(),
      displayName: map['displayName']?.toString(),
      expiresAt: map['expiresAt']?.toString(),
      credentialVersion:
          meta is Map ? meta['credentialVersion']?.toString() : null,
    );
  }

  /// `POST /{version}/membership/auth/register/email`
  ///
  /// [marketingOptIn]: the person agreed to news and offers. Leave it out and
  /// the person starts with marketing off. Sent as `marketingOptIn` only when
  /// given; [body] must then be a map (or null).
  Future<Object?> saveEmailUser(
      {Map<String, Object?>? query,
      Object? body,
      bool? marketingOptIn,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/membership/auth/register/email',
      method: 'POST',
      query: query,
      body: _withMarketingOptIn(body, marketingOptIn),
      headers: headers,
      pathParams: null,
    );
  }

  /// `POST /{version}/membership/auth/register/email-with-permissions`
  Future<Object?> saveEmailUserNameWithPermissions(
      {Map<String, Object?>? query,
      Object? body,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/membership/auth/register/email-with-permissions',
      method: 'POST',
      query: query,
      body: body,
      headers: headers,
      pathParams: null,
    );
  }

  /// `POST /{version}/membership/auth/register/guest`
  Future<Object?> saveGuestUser(
      {Map<String, Object?>? query,
      Object? body,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/membership/auth/register/guest',
      method: 'POST',
      query: query,
      body: body,
      headers: headers,
      pathParams: null,
    );
  }

  /// `POST /{version}/membership/auth/register/phone`
  ///
  /// [marketingOptIn]: the person agreed to news and offers. Leave it out and
  /// the person starts with marketing off. Sent as `marketingOptIn` only when
  /// given; [body] must then be a map (or null).
  Future<Object?> savePhoneUser(
      {Map<String, Object?>? query,
      Object? body,
      bool? marketingOptIn,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/membership/auth/register/phone',
      method: 'POST',
      query: query,
      body: _withMarketingOptIn(body, marketingOptIn),
      headers: headers,
      pathParams: null,
    );
  }

  /// `POST /{version}/membership/auth/register/phone-with-permissions`
  Future<Object?> savePhoneUserNameWithPermissions(
      {Map<String, Object?>? query,
      Object? body,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/membership/auth/register/phone-with-permissions',
      method: 'POST',
      query: query,
      body: body,
      headers: headers,
      pathParams: null,
    );
  }

  /// `POST /{version}/membership/auth/register/service`
  Future<Object?> saveSystemUserWithPermissions(
      {Map<String, Object?>? query,
      Object? body,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/membership/auth/register/service',
      method: 'POST',
      query: query,
      body: body,
      headers: headers,
      pathParams: null,
    );
  }

  /// `POST /{version}/membership/auth/register/user-name`
  ///
  /// [marketingOptIn]: the person agreed to news and offers. Leave it out and
  /// the person starts with marketing off. Sent as `marketingOptIn` only when
  /// given; [body] must then be a map (or null).
  Future<Object?> saveUserNameUser(
      {Map<String, Object?>? query,
      Object? body,
      bool? marketingOptIn,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/membership/auth/register/user-name',
      method: 'POST',
      query: query,
      body: _withMarketingOptIn(body, marketingOptIn),
      headers: headers,
      pathParams: null,
    );
  }

  /// `POST /{version}/membership/auth/register/user-name-with-permissions`
  Future<Object?> saveUserNameWithPermissions(
      {Map<String, Object?>? query,
      Object? body,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/membership/auth/register/user-name-with-permissions',
      method: 'POST',
      query: query,
      body: body,
      headers: headers,
      pathParams: null,
    );
  }

  /// `PATCH /{version}/membership/auth/unblock`
  Future<Object?> unblockUser(
      {Map<String, Object?>? query,
      Object? body,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/membership/auth/unblock',
      method: 'PATCH',
      query: query,
      body: body,
      headers: headers,
      pathParams: null,
    );
  }

  /// `PUT /{version}/membership/auth`
  Future<Object?> updateUser(
      {Map<String, Object?>? query,
      Object? body,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/membership/auth',
      method: 'PUT',
      query: query,
      body: body,
      headers: headers,
      pathParams: null,
    );
  }

  /// `PUT /{version}/membership/auth/{id}/preferences`
  Future<Object?> updateUserPreferences(
      {required Object id,
      Map<String, Object?>? query,
      Object? body,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/membership/auth/{id}/preferences',
      method: 'PUT',
      query: query,
      body: body,
      headers: headers,
      pathParams: <String, Object?>{'id': id},
    );
  }

  /// `POST /{version}/membership/users/{userId}/map-auth`
  Future<Object?> mapAuthToUser(
      {required Object userId,
      Map<String, Object?>? query,
      Object? body,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/membership/users/{userId}/map-auth',
      method: 'POST',
      query: query,
      body: body,
      headers: headers,
      pathParams: <String, Object?>{'userId': userId},
    );
  }

  /// `PUT /{version}/membership/users/{userId}/roles`
  Future<Object?> setContactRoles(
      {required Object userId,
      Map<String, Object?>? query,
      Object? body,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/membership/users/{userId}/roles',
      method: 'PUT',
      query: query,
      body: body,
      headers: headers,
      pathParams: <String, Object?>{'userId': userId},
    );
  }

  /// `POST /{version}/membership/users/{contactId}/marketing-state/{channel}/consent`
  Future<Object?> grantContactConsent(
      {required Object contactId,
      required Object channel,
      Map<String, Object?>? query,
      Object? body,
      Map<String, String>? headers}) {
    return transport.send(
      route:
          '/{version}/membership/users/{contactId}/marketing-state/{channel}/consent',
      method: 'POST',
      query: query,
      body: body,
      headers: headers,
      pathParams: <String, Object?>{'contactId': contactId, 'channel': channel},
    );
  }

  /// `POST /{version}/membership/users/{contactId}/marketing-state/{channel}/unsubscribe`
  Future<Object?> unsubscribeContact(
      {required Object contactId,
      required Object channel,
      Map<String, Object?>? query,
      Object? body,
      Map<String, String>? headers}) {
    return transport.send(
      route:
          '/{version}/membership/users/{contactId}/marketing-state/{channel}/unsubscribe',
      method: 'POST',
      query: query,
      body: body,
      headers: headers,
      pathParams: <String, Object?>{'contactId': contactId, 'channel': channel},
    );
  }

  /// `PUT /{version}/membership/users/{contactId}/marketing-state/{commChannel}/{channel}/tags/{tag}`
  Future<Object?> setContactTagSubscription(
      {required Object contactId,
      required Object commChannel,
      required Object channel,
      required Object tag,
      Map<String, Object?>? query,
      Object? body,
      Map<String, String>? headers}) {
    return transport.send(
      route:
          '/{version}/membership/users/{contactId}/marketing-state/{commChannel}/{channel}/tags/{tag}',
      method: 'PUT',
      query: query,
      body: body,
      headers: headers,
      pathParams: <String, Object?>{
        'contactId': contactId,
        'commChannel': commChannel,
        'channel': channel,
        'tag': tag,
      },
    );
  }

  /// `GET /{version}/membership/users/{userId}/ai-plan`
  ///
  /// Which end-user AI plan one user gets and why. Plans are given by role in
  /// the project's AI plans; this reads the result for one user (`ct_…`).
  /// Optional `query: {'databaseIntegrationId': …}`. Answers
  /// `GetUserAiPlanResponse` (`result`: `UserAiPlanDto`).
  Future<Object?> getUserAiPlan(
      {required Object userId,
      Map<String, Object?>? query,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/membership/users/{userId}/ai-plan',
      method: 'GET',
      query: query,
      headers: headers,
      pathParams: <String, Object?>{'userId': userId},
    );
  }
}

/// Adds `marketingOptIn` to a sign-up body when the caller gave it. A `null`
/// choice leaves the body untouched, so nothing new is sent.
///
/// Throws an [ArgumentError] when there is a choice to add but the body is
/// not a map: the SDK cannot put a member into a body it does not know.
Object? _withMarketingOptIn(Object? body, bool? marketingOptIn) {
  if (marketingOptIn == null) return body;
  if (body == null) return <String, Object?>{'marketingOptIn': marketingOptIn};
  if (body is Map) {
    return <String, Object?>{
      ...Map<String, Object?>.from(body),
      'marketingOptIn': marketingOptIn,
    };
  }
  throw ArgumentError.value(
    body,
    'body',
    'marketingOptIn can only be added to a map body '
        '(the sign-up request as a map); got ${body.runtimeType}',
  );
}
