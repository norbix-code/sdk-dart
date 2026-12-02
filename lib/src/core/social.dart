/// Social sign-in for apps (iOS, Android, Flutter, desktop): the pure Dart
/// half. No platform package is needed here. Two ways: the native way (the
/// provider's own sign-in gives an ID token → `api.users.signInWithIdToken`,
/// with a [NorbixNonce]) and the browser way (the app opens
/// [SocialSignInStart.url] in the system browser auth session —
/// `flutter_web_auth_2`, ASWebAuthenticationSession, Custom Tabs — and hands
/// the callback URL back to `api.users.completeSocialSignIn`).
library;

import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart' as crypto;

/// A nonce for the native sign-in: [raw] is a fresh random string (32 bytes
/// from `Random.secure()`, base64url, 43 characters) and [sha256] its SHA-256
/// as lower-case hex.
///
/// Give the provider what it asks for — `sign_in_with_apple` and Facebook
/// Limited Login take [sha256], Google takes [raw] — and always send [raw] as
/// `rawNonce` to `api.users.signInWithIdToken`. A token with a nonce works
/// once.
class NorbixNonce {
  const NorbixNonce(this.raw, this.sha256);

  /// A fresh nonce.
  factory NorbixNonce.make() {
    final random = Random.secure();
    final bytes = List<int>.generate(32, (_) => random.nextInt(256));
    final raw = base64Url.encode(bytes).replaceAll('=', '');
    return NorbixNonce(raw, sha256Hex(raw));
  }

  /// The random string the app keeps and sends as `rawNonce`.
  final String raw;

  /// SHA-256 of [raw] as lower-case hex (64 characters).
  final String sha256;

  /// SHA-256 of [text] (UTF-8) as lower-case hex — what Apple's `nonce`
  /// expects.
  static String sha256Hex(String text) =>
      crypto.sha256.convert(utf8.encode(text)).toString();

  @override
  String toString() => 'NorbixNonce(raw: ***, sha256: $sha256)';
}

/// What `api.users.beginSocialSignIn` gives: the start [url] and the PKCE
/// [codeVerifier] that belongs to it.
///
/// Keep [codeVerifier] in memory (on Flutter web, where the page reloads, in
/// `sessionStorage`) and pass it to `completeSocialSignIn`. Never put it in a
/// URL or a log.
class SocialSignInStart {
  const SocialSignInStart({
    required this.url,
    required this.codeVerifier,
    required this.provider,
    this.env,
  });

  /// The start link on the project's own API host. It carries the project
  /// id, a non-PROD env, the `returnUrl` and the PKCE `codeChallenge`.
  final Uri url;

  /// The PKCE verifier (43 characters). The exchange needs it.
  final String codeVerifier;

  /// The provider the link starts: google, apple, microsoft, github,
  /// facebook, x or okta.
  final String provider;

  /// The env given to `beginSocialSignIn`, if any. Give the same one to
  /// `completeSocialSignIn`: the code is only found in the env that made it.
  final String? env;
}

/// What the app page (or the app's callback URL) that the gateway sent the
/// browser back to holds, read by [parseSocialReturn]:
///
/// - [SocialSignInCode]: a one-time sign-in code (2 minutes, once) —
///   exchange it;
/// - [SocialLinkCode]: a one-time link code (`intent=link`) — finish it with
///   `api.users.linkIdentity` as the signed-in user who started the link;
/// - [SocialSignInError]: the gateway refused (`error=…`);
/// - [SocialNoReturn]: the URL holds no social sign-in answer.
sealed class SocialReturn {}

/// What `api.users.completeSocialSignIn` answers: [SocialSignedIn] after a
/// successful exchange, or — with no call made — [SocialLinkCode],
/// [SocialSignInError] or [SocialNoReturn].
sealed class SocialSignInCompletion {}

/// A one-time sign-in code from the callback.
final class SocialSignInCode implements SocialReturn {
  const SocialSignInCode({required this.provider, required this.code});

  final String provider;
  final String code;

  @override
  String toString() => 'SocialSignInCode(provider: $provider)';
}

/// A one-time link code from the callback (`intent=link`). It is not
/// exchanged: finish it with `api.users.linkIdentity(userId:, body:
/// {'code': code, 'codeVerifier': …})`.
final class SocialLinkCode implements SocialReturn, SocialSignInCompletion {
  const SocialLinkCode({required this.provider, required this.code});

  final String provider;
  final String code;

  @override
  String toString() => 'SocialLinkCode(provider: $provider)';
}

/// The gateway sent `error=…` back. [error] is a reason such as
/// `access_denied`, `email_in_use`, `invite_only`, `user_blocked`,
/// `state_mismatch`, `return_url_not_allowed`, `provider_not_available`,
/// `integration_not_configured`, `provider_error`, `account_not_ready`,
/// `no_users_database`, `sign_in_refused` or `no_code`.
final class SocialSignInError implements SocialReturn, SocialSignInCompletion {
  const SocialSignInError({required this.error, this.provider});

  final String error;
  final String? provider;

  @override
  String toString() => 'SocialSignInError($error, provider: $provider)';
}

/// The URL holds no social sign-in answer (no `error`, no `code`, or no
/// `provider`).
final class SocialNoReturn implements SocialReturn, SocialSignInCompletion {
  const SocialNoReturn();

  @override
  String toString() => 'SocialNoReturn()';
}

/// The exchange worked: the project JWT and who signed in.
///
/// The SDK does not store the token: call
/// `api.setBearerToken(result.bearerToken)`.
final class SocialSignedIn implements SocialSignInCompletion {
  const SocialSignedIn({
    required this.provider,
    required this.bearerToken,
    required this.response,
    this.userId,
    this.displayName,
    this.expiresAt,
    this.credentialVersion,
  });

  final String provider;

  /// The project JWT, as `auth.signIn` gives it.
  final String bearerToken;

  /// The user's id, `usr_…`.
  final String? userId;
  final String? displayName;

  /// When the JWT expires (ISO 8601).
  final String? expiresAt;

  /// `meta.credentialVersion` of the answer.
  final String? credentialVersion;

  /// The whole exchange answer, as decoded JSON.
  final Map<String, Object?> response;

  @override
  String toString() => 'SocialSignedIn(provider: $provider, userId: $userId)';
}

/// Reads the gateway's answer from the URL the browser came back to.
///
/// [url] is a [Uri] or a [String]: a full URL — an app scheme
/// (`com.example.app://auth/callback?code=…`), a universal / App Link or an
/// https page — or only its query (`?code=…&provider=…` or `code=…`). The
/// fragment is ignored; the first value of a repeated name wins. Never
/// throws.
SocialReturn parseSocialReturn(Object? url) {
  final query = _queryOf(url);
  final provider = _nonEmpty(query['provider']);
  final error = _nonEmpty(query['error']);
  if (error != null) return SocialSignInError(error: error, provider: provider);
  final code = _nonEmpty(query['code']);
  if (code == null || provider == null) return const SocialNoReturn();
  return query['intent'] == 'link'
      ? SocialLinkCode(provider: provider, code: code)
      : SocialSignInCode(provider: provider, code: code);
}

String? _nonEmpty(String? value) =>
    value == null || value.isEmpty ? null : value;

Map<String, String> _queryOf(Object? url) {
  if (url == null) return const {};
  var href = url is Uri ? url.toString() : '$url';
  final hash = href.indexOf('#');
  if (hash >= 0) href = href.substring(0, hash);
  final mark = href.indexOf('?');
  final String query;
  if (mark >= 0) {
    query = href.substring(mark + 1);
  } else if (href.contains('=') && !href.contains('://')) {
    query = href;
  } else {
    return const {};
  }
  final values = <String, String>{};
  for (final part in query.split('&')) {
    if (part.isEmpty) continue;
    final eq = part.indexOf('=');
    final name = _decode(eq >= 0 ? part.substring(0, eq) : part);
    if (name == null || values.containsKey(name)) continue;
    values[name] = _decode(eq >= 0 ? part.substring(eq + 1) : '') ?? '';
  }
  return values;
}

String? _decode(String value) {
  try {
    return Uri.decodeQueryComponent(value);
  } on ArgumentError {
    return null;
  } on FormatException {
    return null;
  }
}
