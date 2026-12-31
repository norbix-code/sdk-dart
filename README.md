# Norbix Dart SDK

One package, two importable libraries:

| Import | What it talks to | Default URL |
|---|---|---|
| `package:norbix/norbix_api.dart` | Project-scoped Norbix API | `https://api.norbix.ai` |
| `package:norbix/norbix_hub.dart` | Account-scoped Norbix Hub | `https://hub.norbix.ai` |

A single shared core (HTTP transport, config, typed errors) lives under
`lib/src/core/` and is re-exported from both entry-point libraries — you
never need to import it directly.

## Install

```bash
dart pub add norbix
```

Import the gateway you use:

```dart
import 'package:norbix/norbix_api.dart';   // project-scoped API
import 'package:norbix/norbix_hub.dart';   // account-scoped Hub
```

If you need both in the same file, import one with a prefix to avoid
name collisions on resources that exist in both gateways (e.g. `auth`,
`apiKeys`):

```dart
import 'package:norbix/norbix_api.dart';
import 'package:norbix/norbix_hub.dart' as hub;

final api = NorbixApi();
final h   = hub.NorbixHub();
```

## Resource-style API (no namespace nesting)

Resources are direct properties on the client:

```dart
final api = NorbixApi();
await api.users.getUsers();
await api.auth.authenticate();
await api.apiKeys.getApiKeys();

final hub = NorbixHub();
await hub.projects.getProjects();
await hub.database.getDatabaseSchemas();
await hub.emailNotifications.createEmailTemplate(body: {...});
```

There is no `client.api.xxx` or `client.hub.xxx` middle layer.

| Client | Resources |
|--------|-----------|
| `NorbixApi` | `aiChat`, `apiKeys`, `auth`, `code`, `database`, `files`, `logs`, `payments`, `publicProjects`, `userAuth`, `users` |
| `NorbixHub` | `accounts`, `aiIntegrations`, `apiKeys`, `auth`, `code`, `contacts`, `database`, `echo`, `emailNotifications`, `emailUnsubscribe`, `environments`, `files`, `integrations`, `logs`, `membership`, `payments`, `projects`, `pushNotifications`, `scheduler`, `smsNotifications`, `userNotificationPreferences`, `webhooks` |

## Configuration

Defaults to the public `*.norbix.ai` hosts. Override the URL for a
custom domain or local development:

```dart
// A custom domain
final api = NorbixApi(
  config: NorbixConfig(
    baseUrl: 'https://api.norbix.isidos.lt',
    apiKey: 'nbx_...',
  ),
);

// Local development
final dev = NorbixHub(
  config: NorbixConfig(baseUrl: 'http://localhost:5000'),
);
```

Or load everything from environment variables — no boilerplate, no
`String.fromEnvironment` compile-time defines:

```dart
final api = NorbixApi.fromEnv();   // reads NORBIX_API_*
final hub = NorbixHub.fromEnv();   // reads NORBIX_HUB_*
```

### Project and account

The gateway reads the caller's project **only** from the
`norbix-project-id` header, and the account from `norbix-account-id`.
A signed-in user's bearer token carries no project, so an app that signs
users in (the Flutter case) must name the project — otherwise project
calls fail with "ProjectId is required". When an id is set it is sent on
every request; when it is not set, no header is sent.

```dart
// 1) At construction
final api = NorbixApi(projectId: 'prj_...');           // accountId: too
final hub = NorbixHub(projectId: 'prj_...', accountId: 'acc_...');
// …or on the config, for either client
final api = NorbixApi(
  config: NorbixConfig(baseUrl: kNorbixApiDefaultBaseUrl, projectId: 'prj_...'),
);

// 2) From environment variables
final api = NorbixApi.fromEnv();   // reads NORBIX_API_PROJECT_ID / NORBIX_API_ACCOUNT_ID
final hub = NorbixHub.fromEnv();   // reads NORBIX_HUB_PROJECT_ID / NORBIX_HUB_ACCOUNT_ID

// 3) At runtime — e.g. after sign-in, once the app knows the project
api.setBearerToken(userToken);
api.setProjectId('prj_...');       // next request carries norbix-project-id
print(api.projectId);              // 'prj_...'
api.setProjectId(null);            // clear — no header
```

On `NorbixHub` the same `projectId` / `accountId` also fill the
`{projectId}` / `{accountId}` route segments, so
`hub.projects.getProjectTokens()` needs no argument once the project is
set; a per-call `projectId:` still overrides the route segment (the
header keeps the client-level project, as in the TypeScript SDK).
(`NorbixConfig.fromEnv` takes `projectIdVar:` / `accountIdVar:` names,
default `NORBIX_PROJECT_ID` / `NORBIX_ACCOUNT_ID`.)

### Regions

Pin a client to a Norbix region (a region code such as `nb-eu-germany`).
**There is no default region**: when none is set, no region header is
sent and requests go to the plain host — existing setups
are unaffected.

```dart
// 1) At construction
final hub = NorbixHub(region: 'nb-eu-germany');
final api = NorbixApi(region: 'nb-eu-germany');

// 2) From environment variables
final hub = NorbixHub.fromEnv();   // reads NORBIX_HUB_REGION
final api = NorbixApi.fromEnv();   // reads NORBIX_API_REGION

// 3) At runtime
hub.setRegion('nb-us-east');       // subsequent requests target nb-us-east
print(hub.region);                 // 'nb-us-east'
hub.setRegion(null);               // clear — no header, default host
```

(`NorbixConfig.fromEnv` also takes a `regionVar:` name, default
`NORBIX_REGION`; the per-host factories above set it for you.)

Every request with a resolved region carries the `nb-region` header.
When the Hub client's base URL is the SDK default
(`https://hub.norbix.ai`), the client region also routes the request to
the regional host:

```
https://hub.norbix.ai  +  region nb-eu-germany  →  https://nb-eu-germany.hub.norbix.ai
```

API calls of a project do **not** get the region label: they go to the
project's own host (see [Project host](#project-host)), whose DNS record
already points at the project's region. Only an API client with no
project id — or with an id that is not a Norbix project id — uses
`https://nb-eu-germany.api.norbix.ai`.

A region never rewrites a custom base URL (custom domain, localhost) — it
then only adds the `nb-region` header. For the API address see
[Project host](#project-host).

The two region-aware endpoints also accept a per-call `region:` argument
that overrides the client region for that single request. A per-call
override sets the **header only**; the URL is not recomposed:

```dart
await hub.accounts.getAccountRegions(region: 'nb-us-east');
```

### Project host

Every project has its own API host, `pr-<32 hex>.api.norbix.ai`. When
`NorbixApi` has a project id and its base URL serves project hosts, every API
call goes to that host:

```dart
final api = NorbixApi(projectId: 'pr_5XvmrTA6JVggZdmEE5bGdm');
await api.users.getUsers();
// → https://pr-022c4aca9f9e4df787ab0a20c83c44b6.api.norbix.ai/v3/membership/auth

projectHostLabel('pr_5XvmrTA6JVggZdmEE5bGdm');
// 'pr-022c4aca9f9e4df787ab0a20c83c44b6' — built locally, no call

projectApiBaseUrl('https://{projectHostLabel}.api.example.com',
    'pr_5XvmrTA6JVggZdmEE5bGdm');
// (project: 'https://pr-022c….api.example.com',
//  shared: 'https://api.example.com')
```

Which address a project's API calls use, from the API base URL the client
has (`NorbixConfig(baseUrl: ...)` or `NORBIX_API_BASE_URL`):

| base URL | calls go to |
| --- | --- |
| none (the default), `https://api.norbix.ai`, `https://nb-eu-germany.api.norbix.ai` | `https://pr-<hex>.api.norbix.ai` |
| a template, `https://{projectHostLabel}.api.example.com` | `https://pr-<hex>.api.example.com` |
| a project's host already, `https://pr-<hex>.api.example.com` | the same, with the current project's label |
| anything else (`https://api.example.com`, staging, localhost, `http://`) | as given |

An install on its own domain gives its template in `GET /v3/echo` →
`apiUrlTemplate` when it serves project hosts; put that as the base URL.
Without it the install's plain address is used as given.

What changes: the host name of API calls, nothing else. The host has no
region label, whatever the region setting is, and it follows the current
project — after `setProjectId` (or a per-call `norbix-project-id` header)
the next call goes to the new project's host.

What does not change:

- the `norbix-project-id` header is still sent, and `nb-region` when a
  region is set;
- `NorbixHub` stays on `hub.norbix.ai` (or `<region>.hub.norbix.ai`, or
  your own Hub URL);
- a client with no project id, or with an id that is not a Norbix project
  id (`projectHostLabel` returns null), keeps the shared address (a
  template loses its label: `https://api.example.com`);
- the social sign-in start link (`api.users.socialSignInUrl`) is built on
  the same host as the API calls — the project's own. Before this it was on
  the shared address, which refuses a project of another region
  (`CM-ERRORS-PROJECTS-040`); the provider's callback now comes back to the
  project host.

If your network filters outgoing traffic, allow `*.api.norbix.ai`.

### Language

Ask for responses in a language. The value is sent verbatim as the
standard `Accept-Language` header — one tag (`lt`, `lt-LT`) or a
q-weighted list (`lt-LT, en;q=0.8`). The gateway honours the q-values,
falls back to the project default language when nothing matches, and
reports the language it used in the `Content-Language` response header.
**There is no default language**: when none is set, no header is sent.

```dart
// 1) At construction
final hub = NorbixHub(language: 'lt');
final api = NorbixApi(language: 'lt-LT, en;q=0.8');

// 2) From environment variables
final hub = NorbixHub.fromEnv();   // reads NORBIX_HUB_LANGUAGE
final api = NorbixApi.fromEnv();   // reads NORBIX_API_LANGUAGE

// 3) At runtime
hub.setLanguage('en');             // subsequent requests ask for English
print(hub.language);               // 'en'
hub.setLanguage(null);             // clear — no header, project default

// 4) Per call (wherever a per-call `region:` is accepted)
await hub.accounts.getAccountRegions(language: 'de');
```

(`NorbixConfig.fromEnv` also takes a `languageVar:` name, default
`NORBIX_LANGUAGE`.) The old `cultureCode` field and the `CultureCode` /
`norbix-language` headers are gone from the gateway — use this option.

### Regions endpoints

Regions live on the existing `accounts` and `projects` resources — there
is no separate `hub.regions` module:

```dart
// GET /{version}/account/regions — regions available to the account.
// Response: {'items': [{'id': 'nb-eu-germany', 'continent': ..., 'name': ...}, ...]}
// 'id' is the region code; 'continent' and 'name' are optional.
final regions = await hub.accounts.getAccountRegions();

// PATCH /{version}/account/projects/{projectId}/settings/regions
// Body takes 'primaryRegion' (a region code) and/or 'additionalRegions'
// (a list of region codes). The response is empty.
await hub.projects.updateProjectRegions(
  projectId: 'p1',
  body: {
    'primaryRegion': 'nb-eu-germany',
    'additionalRegions': ['nb-us-east'],
  },
);
```

`hub.projects.createProject` also accepts optional `primaryRegion` /
`additionalRegions` keys in its `body` to place a new project in
specific regions at creation time.

## Sessions

A project user signs in with a password through `api.auth.signIn`:

```dart
final api = NorbixApi(
  projectId: 'pr_…',
  config: NorbixConfig(
    baseUrl: kNorbixApiDefaultBaseUrl,
    // Save the renewed token, e.g. in secure storage.
    onSessionToken: (token) => storage.write('norbix_token', token),
  ),
);
await api.auth.signIn(userName: email, password: password, rememberMe: true);
```

- A session lives a sliding 12 hours; with `rememberMe: true` a sliding 30
  days. It never lasts more than 90 days from sign-in. `rememberMe` is false
  when left out.
- `signIn` sends no key and no token, and stores the `bearerToken` of the
  answer as the client's token.
- While the token is used, an answer may carry a fresh one in the
  `norbix-session-token` header. The client then uses it for every later call
  and calls `onSessionToken(token)` so the app can save it.
- This happens only for the client's own stored token (`bearerToken`,
  `setBearerToken`, `signIn`) — never for an API key, a token you pass in
  per-call `headers`, or a call with no credentials. An empty value is
  ignored.

## Sign-in code

A project can ask every password sign-in for a 6-digit code sent to the
login's e-mail address (project setting `RequireSignInEmailCode`). There are no
extra routes: it is the same `api.auth.signIn`, called twice.

1. The first call (right password, no code) throws `NorbixSignInCodeError`
   with `kind` `SignInCodeKind.codeNeeded`. Nobody is signed in, a code is in
   the mailbox, and `sentTo` is the masked address to show.
2. Call again with the same user name and password plus `signInCode`.

```dart
try {
  await api.auth.signIn(userName: 'tom.baker@bookclub.example', password: password);
} on NorbixSignInCodeError catch (e) {
  // e.kind: codeNeeded, wrongCode, locked, tooManyCodes or cannotSend
  if (e.kind == SignInCodeKind.codeNeeded) {
    showCodeScreen(e.sentTo); // "to•••@bookclub.example"
  }
}

// later, with the code the user typed:
await api.auth.signIn(
  userName: 'tom.baker@bookclub.example',
  password: password,
  signInCode: '123456',
);
```

| `kind` | gateway code (HTTP 401) | what to do |
|--------|-------------------------|------------|
| `codeNeeded` | `CM-ERRORS-MEMBERSHIP-USERS-055` (`kSignInCodeNeededErrorCode`) | ask for the code; `method` is `EmailCode`, `sentTo` the masked address |
| `wrongCode` | `…-056` (`kSignInCodeWrongErrorCode`) | wrong, used or older than 10 minutes: let the user type again or ask for a new code |
| `locked` | `…-057` (`kSignInCodeLockedErrorCode`) | five wrong codes: code sign-in is locked for 30 minutes |
| `tooManyCodes` | `…-058` (`kSignInCodeTooManyErrorCode`) | five codes sent within 30 minutes: wait before asking for another |
| `cannotSend` | `…-059` (`kSignInCodeCannotSendErrorCode`) | the project cannot send the e-mail right now |

- The same call without a code sends a new code. Nothing new is sent within
  30 seconds of the last one.
- `NorbixSignInCodeError` is still a `NorbixAuthError`, so older
  `on NorbixAuthError` / `on NorbixError` blocks keep working.
  `isSignInCodeError(e)` checks any caught object.
- `signInCode` is sent as `meta.signInCode`. With no code the request is the
  same as before.
- The SDK never keeps the password. Keep it in memory only while the code
  screen is open.
- A failed sign-in is sent once: the SDK does not send it again, so no second
  code goes out.
- The setting is saved on the Hub with `PUT /{version}/membership/authorization`
  (`setting: 'RequireSignInEmailCode'`, `requireSignInEmailCode: true`) and read
  back as `requireSignInEmailCode`; the typed shapes are
  `UpdateAuthorizationSettings` and `MembershipAuthorizationViewDto` in
  `references/hub.dtos.dart`. Saving is refused with
  `CM-ERRORS-MEMBERSHIP-USERS-060` when an environment has no default e-mail
  integration or e-mail + password sign-in is off.

## Social sign-in and link identity

Project users can sign in with Google, Apple, Microsoft, GitHub, Facebook, X or
Okta. The project's enabled providers are in the public config
(`publicProjects.getPublicProjectConfig` → `auth.socialSignIn`: `provider`,
`displayName`, `startPath`, `startUrl` — the absolute start on the project's
own API host, the same link `socialSignInUrl` builds — and `callbackUrl`, the
redirect URI to register at the provider).

There are two ways:

- **Native (phones)** — the provider's own sign-in on the phone
  (`sign_in_with_apple`, `google_sign_in`, `flutter_facebook_auth`) gives the
  app an ID token (or, for Facebook on Android, an access token). The app
  sends it to `api.users.signInWithIdToken(…)`. No browser.
- **Browser** — the app opens the start link in the system browser; the user
  comes back to the app link you give as `returnUrl`; the app trades the
  one-time code for a token.

Both end with the same answer, `SocialSignedIn` (`bearerToken`, `userId`,
`displayName`, `expiresAt`, `credentialVersion`). The SDK does not store the
token: call `api.setBearerToken(result.bearerToken)`.

OAuth modes are gone: there is no `mode` parameter any more. Where the user
lands is the `returnUrl`; the role a new user gets comes from the Membership
onboarding settings, like a password sign-up.

The browser flow, step by step:

1. **Start** — a browser navigation (not a call) to
   `https://pr-<32 hex>.api.norbix.ai/v3/membership/auth/social/<provider>?projectId=pr_…[&env=TEST][&returnUrl=…][&codeChallenge=…]`.
   The gateway sets a short cookie and redirects to the provider.
2. The provider sends the browser back to the integration's **callback**
   (`callbackUrl`, see below), which reaches the gateway on the project host.
3. The gateway redirects to the **app page** — `returnUrl` — with
   `?code=<one-time>&provider=<p>` (a link: `&intent=link`) or
   `?error=<reason>`. `returnUrl` is an `https` page on one of the project's
   allowed origins (http only on localhost), or exactly one of the project's
   **app return addresses** (Norbix Cloud → Membership → App return
   addresses, e.g. `com.example.app://auth/callback`). Without `returnUrl`
   the user lands on the environment's Admin Portal `/oauth/callback`.
4. **Exchange** — `POST …/social/<provider>/exchange {code, codeVerifier?}`
   gives the project JWT. The code lasts 2 minutes and works once.

### Redirect URI to register at the provider

The integration's `callbackUrl`: the environment's Admin Portal address
(`https://<portal>/auth/social/<provider>/callback`) when the environment has
one saved, else the project host
(`https://pr-<32 hex>.api.norbix.ai/v3/membership/auth/social/<provider>/callback/pr_…/<ENV>`).
Cloud shows it ready to copy on each membership integration; the API gives it
as `callbackUrl` (`hub.integrations` → `GET /v3/membership/integrations/{id}` →
`item.callbackUrl`, and the public config's `auth.socialSignIn[].callbackUrl`).
Apple: put it in the Services ID's "Return URLs". It is not your app link:
the provider never sees the app link. The native way needs no redirect URI.

### Flutter native (iOS, Android)

This SDK does not depend on Flutter or on the provider packages — add the
ones you use to your app. Every native sign-in uses a fresh `NorbixNonce`:
`NorbixNonce.make()` gives `raw` (43 random characters) and `sha256` (its
SHA-256 as lower-case hex). Give the provider what it asks for, and always
send `raw` as `rawNonce`. A token with a nonce works once.

> Written from the packages' documentation and the gateway's contract,
> checked with Dart unit tests only. Not run on a device or simulator.
> Package APIs change between major versions — check the version you
> install.

**Sign in with Apple** (`sign_in_with_apple`, iOS / macOS). Apple takes the
SHA-256 of the nonce. Apple gives the name only on the user's first sign-in
and never puts it in the token, so send it along. The integration's **App
Bundle Id** must be your app's bundle id.

```dart
import 'package:norbix/norbix_api.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

final api = NorbixApi(projectId: 'pr_…'); // env: 'TEST' for a test env

Future<void> signInWithApple() async {
  final nonce = NorbixNonce.make();
  final apple = await SignInWithApple.getAppleIDCredential(
    scopes: [AppleIDAuthorizationScopes.email, AppleIDAuthorizationScopes.fullName],
    nonce: nonce.sha256, // Apple: the SHA-256 hex
  );
  final result = await api.users.signInWithIdToken('apple',
      idToken: apple.identityToken,
      rawNonce: nonce.raw, // Norbix: always the raw value
      givenName: apple.givenName,
      familyName: apple.familyName);
  api.setBearerToken(result.bearerToken);
}
```

**Google** (`google_sign_in`, iOS and Android). `serverClientId` is the
integration's **web** client id. In Google Cloud, create an iOS client
(bundle id) and an Android client (package name + SHA-1 of the signing key)
in the same project, and add both client ids to the integration's **native
client ids** (`nativeClientIds`, Norbix Cloud → Membership → Google). On iOS
also set `GIDClientID` (the iOS client id) and the reversed client id URL
scheme in `Info.plist`, as the package's README says. With `google_sign_in`
7.x, `initialize` must be called exactly once, so its `nonce` cannot be fresh
per sign-in: leave it out. Norbix checks a Google token without a nonce the
same way (signature, issuer, audience, expiry), only not "once".

```dart
import 'package:google_sign_in/google_sign_in.dart';

// Once, at app start.
Future<void> setUpGoogle() => GoogleSignIn.instance.initialize(
      serverClientId: '1234-web.apps.googleusercontent.com', // the integration's web client id
    );

Future<void> signInWithGoogle() async {
  final account = await GoogleSignIn.instance.authenticate();
  final result = await api.users.signInWithIdToken('google',
      idToken: account.authentication.idToken);
  api.setBearerToken(result.bearerToken);
}
```

If you do pass `nonce:` to `initialize`, use `NorbixNonce.make().raw` (Google
takes the raw value), keep it, and send the same value as `rawNonce`.

**Facebook** (`flutter_facebook_auth` 7.x). On iOS, Limited Login gives a
JWT (`AccessTokenType.limited`: send it as `idToken`); on Android the SDK
gives a classic access token (send it as `accessToken` — Norbix checks it
with Facebook and that it belongs to the integration's app id). The package
does not say whether `nonce` is the raw value or its hash; Facebook's iOS SDK
puts the value it gets into the token as is, and Norbix accepts either
(raw or SHA-256 hex), as long as `rawNonce` is the raw value.

```dart
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';

Future<void> signInWithFacebook() async {
  final nonce = NorbixNonce.make();
  final login = await FacebookAuth.instance.login(
    loginTracking: LoginTracking.limited,
    nonce: nonce.sha256, // Limited Login: the SHA-256 hex
  );
  if (login.status != LoginStatus.success) return;
  final token = login.accessToken!;
  final result = token.type == AccessTokenType.limited
      ? await api.users.signInWithIdToken('facebook',
          idToken: token.tokenString, rawNonce: nonce.raw) // iOS
      : await api.users.signInWithIdToken('facebook',
          accessToken: token.tokenString); // Android
  api.setBearerToken(result.bearerToken);
}
```

Microsoft (MSAL) and Okta: if your app already uses their SDK, send its ID
token the same way (`signInWithIdToken('microsoft', idToken: …)`); its
audience must be the integration's client id. GitHub and X have no ID token,
and Apple on Android has no native sign-in: use the browser way below.

`users.signInWithIdToken(provider, idToken:, accessToken:, rawNonce:, givenName:, familyName:, env:)`
→ `POST /v3/membership/auth/social/{provider}/id-token` → `SocialSignedIn`.
Providers: `google`, `apple`, `microsoft`, `facebook`, `okta`. Sends no
credentials. `idToken` or `accessToken` is required; blank values are left
out. Refusals throw a `NorbixError`: `CM-ERRORS-MEMBERSHIP-063` (the token is
not valid — `meta.Reason` says why: signature, issuer, audience, expiry,
nonce, already used; or a provider with no ID token), `-049` (the provider is
not offered in this environment), `-054` (refused: `email_in_use`,
`invite_only`, `user_blocked`, …), `-068` (409: the e-mail already has a
password account — read it with `socialMergeRequiredOf(e)` and finish with
`mergeSocialSignIn`, see [The merge step](#the-merge-step)).

### Flutter, the browser way (`flutter_web_auth_2`)

For GitHub, X, Apple on Android, or if you prefer one flow for every
provider. Open the start link in the **system browser auth session**, never
an embedded web view (Google refuses embedded web views, and the sign-in
cookie must stay in one browser). In Flutter use
[`flutter_web_auth_2`](https://pub.dev/packages/flutter_web_auth_2).

1. **Save your app link.** In Norbix Cloud → Membership → **App return
   addresses**, add your app's link: a custom scheme
   (`com.example.app://auth/callback`, matched exactly) or a universal / App
   Link (`https://…`). Pass it as `returnUrl`.
2. **PKCE** — required in practice for apps: another app that registered the
   same scheme cannot use an intercepted code without the verifier.
   `beginSocialSignIn` makes it for you.
3. **The code:**

```dart
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:norbix/norbix_api.dart';

final api = NorbixApi(projectId: 'pr_…'); // env: 'TEST' for a test env
const appLink = 'com.example.app://auth/callback'; // saved under App return addresses

Future<void> signInWithGitHub() async {
  // The start link (project host, returnUrl, PKCE challenge) and its verifier.
  final start = api.users.beginSocialSignIn('github', returnUrl: appLink);

  // Opens ASWebAuthenticationSession on iOS / Custom Tabs on Android and
  // waits until the browser opens com.example.app://auth/callback?…
  final callback = await FlutterWebAuth2.authenticate(
    url: start.url.toString(),
    callbackUrlScheme: 'com.example.app',
  );

  // error → SocialSignInError; a sign-in code is exchanged (no credentials).
  final result = await api.users.completeSocialSignIn(callback,
      codeVerifier: start.codeVerifier, env: start.env);
  switch (result) {
    case SocialSignedIn(:final bearerToken):
      api.setBearerToken(bearerToken); // the SDK does not store it
    case SocialMergeRequired():
      await mergeWithPassword(result); // see "The merge step" below
    case SocialSignInError(:final error):
      showError(error); // access_denied, invite_only, user_blocked, …
    case SocialLinkCode() || SocialNoReturn():
      break; // not a sign-in answer
  }
}
```

`flutter_web_auth_2` setup (read from its README, version 6.1.0 — check the
version you install):

- **Android** — add its callback activity to `android/app/src/main/AndroidManifest.xml`
  (`android:exported="true"` is needed from Android 12):

  ```xml
  <activity
      android:name="com.linusu.flutter_web_auth_2.CallbackActivity"
      android:exported="true"
      android:taskAffinity="">
    <intent-filter android:label="flutter_web_auth_2">
      <action android:name="android.intent.action.VIEW" />
      <category android:name="android.intent.category.DEFAULT" />
      <category android:name="android.intent.category.BROWSABLE" />
      <data android:scheme="com.example.app" />
    </intent-filter>
  </activity>
  ```

- **iOS / macOS** — a custom scheme needs no extra setup. An `https`
  callback (universal link) needs Associated Domains, an
  `apple-app-site-association` file on the domain, and `httpsHost` /
  `httpsPath` in `FlutterWebAuth2Options`.
- The scheme must start with a letter and use only lowercase letters,
  digits, `+`, `-` and `.` (no `_`, no capitals) — and the whole link must
  match the saved app return address exactly.
- A failure in the browser session (the user closed it) is a
  `PlatformException` from `authenticate`, not a Norbix error.

The pair, in pure Dart (also usable from a desktop or server app that drives
its own browser):

- `users.beginSocialSignIn(provider, returnUrl:, env:)` → `SocialSignInStart`
  `{url, codeVerifier, provider, env}`. Sends nothing. Keep `codeVerifier`
  in memory; never put it in a URL or a log.
- `users.completeSocialSignIn(callbackUrl, codeVerifier:, env:)` →
  `SocialSignedIn` (`bearerToken`, `userId`, `displayName`, `expiresAt`,
  `credentialVersion`, `response`) after the exchange; or, with no call made,
  `SocialMergeRequired` (`error=merge_required&ticket=…`: the `ticket`, the
  masked `email`, and the `codeVerifier` / `env` you passed handed back —
  finish with `users.mergeSocialSignIn`), `SocialSignInError` (any other
  `error=…`), `SocialLinkCode` (`intent=link`: finish it with
  `users.linkIdentity`) or `SocialNoReturn`. Give it the same `env` as the
  start: the code is only found in that environment.
- `parseSocialReturn(url)` reads a callback (app scheme, https or a bare
  query) without a call.

### Flutter web and other browser apps

On the web, use the **redirect flow**: the whole page goes to the start link
and comes back to your https page with `?code=…`. The page reloads, so keep
the PKCE verifier in `sessionStorage` (`package:web`), not in memory.

- `returnUrl` must be absolute `https` (http only on localhost) and its
  origin must be in the project's allowed origins (CORS) or be the project's
  hosted Admin Portal; refused → the environment's Admin Portal
  `/oauth/callback` with `error=return_url_not_allowed`. Without `returnUrl`
  the user lands on that Admin Portal page.
- Starting needs no SDK — a plain link works:
  `<a href="{startUrl}&returnUrl={your https page}">Sign in with Google</a>`
  (no PKCE then; the code is still bound to that browser by the cookie, and
  lasts 2 minutes, once). Finishing always needs the exchange (one POST),
  for example `completeSocialSignIn(Uri.base, codeVerifier: …)` on the return
  page.

### Errors on the app page

`error=` is one of: `access_denied` (or another provider error),
`merge_required` (with `provider`, `ticket` and a masked `email`: the e-mail
already has a password account — [The merge step](#the-merge-step)),
`email_in_use`, `invite_only`, `user_blocked`, `state_mismatch` (the callback
came back in another browser, or the cookie was lost), `return_url_not_allowed`,
`provider_not_available`, `integration_not_configured`, `provider_error`,
`account_not_ready`, `no_users_database`, `sign_in_refused`, `no_code`.
JSON errors at the start: `CM-ERRORS-MEMBERSHIP-052` (no `returnUrl` and the
environment has no Admin Portal, or `returnUrl` refused with no portal to
send the error to), `-059` (the PKCE challenge is not S256).

### The merge step

A person signs up with e-mail + password in a project that does not verify
e-mails, then presses "Continue with Google" with the same e-mail. Instead of
a dead end (`email_in_use`), the gateway answers **`merge_required`** with a
short-lived ticket. Ask for the existing account's password once and call
`mergeSocialSignIn`: the e-mail is verified, the provider is linked, and the
person is signed in — the same `SocialSignedIn` as any social sign-in.
Providers: `google`, `apple`, `facebook`, `github`.

The answer comes in two shapes, and the SDK reads both:

- **Browser way** — the return page gets
  `?error=merge_required&provider=google&ticket=…&email=o%2A%2A%2A%40example.com`
  (no code). `completeSocialSignIn` (and `parseSocialReturn`) answers a
  `SocialMergeRequired` — `provider`, `ticket`, masked `email`, and the
  `codeVerifier` / `env` you passed, handed back so the merge can send them.
  No call is made.
- **Native way** — `signInWithIdToken` (and the exchange) throws a
  `NorbixError`, HTTP 409 `CM-ERRORS-MEMBERSHIP-068`. `socialMergeRequiredOf(e)`
  reads it into the same `SocialMergeRequired` (plus the gateway's `message`
  and `nextStep`), or gives `null` for any other error.

```dart
// Browser way: the merge answer comes back as a value.
Future<void> mergeWithPassword(SocialMergeRequired merge) async {
  final password = await askPassword(merge.email); // "o***@example.com"
  final result = await api.users.mergeSocialSignIn(merge.provider,
      ticket: merge.ticket,
      password: password,
      codeVerifier: merge.codeVerifier, // the start's PKCE verifier, kept for you
      env: merge.env);
  api.setBearerToken(result.bearerToken);
}

// Native way: the merge answer is the error the sign-in threw.
Future<void> signInWithGoogleOrMerge(String idToken) async {
  try {
    final result = await api.users.signInWithIdToken('google', idToken: idToken);
    api.setBearerToken(result.bearerToken);
  } on NorbixError catch (e) {
    final merge = socialMergeRequiredOf(e);
    if (merge == null) rethrow;
    final password = await askPassword(merge.email);
    final result = await api.users.mergeSocialSignIn(merge.provider,
        ticket: merge.ticket, password: password); // no verifier: native
    api.setBearerToken(result.bearerToken);
  }
}
```

`users.mergeSocialSignIn(provider, ticket:, password:, codeVerifier:, env:)`
→ `POST /v3/membership/auth/social/{provider}/merge` → `SocialSignedIn`.
Sends no credentials; the password goes as typed; a blank `codeVerifier` is
left out. `codeVerifier` is required when the browser start sent a PKCE
challenge and must be left out after a native id-token sign-in — a wrong or
missing one spends the ticket. The ticket is short-lived and allows 5
password tries; keep it in memory only (`SocialMergeRequired.toString()`
never prints it).

`SocialMergeRequired` is a `SocialSignInError` with `error` `merge_required`,
so an older `switch` over `completeSocialSignIn`'s answer keeps compiling and
shows the reason; match `SocialMergeRequired` **before** `SocialSignInError`
to handle the merge.

Refusals of the merge throw, as every call does (each carries
`context.Reason` and `context.NextStep`):

- `CM-ERRORS-MEMBERSHIP-069` (401, `wrong_password`) — `socialMergeAttemptsLeft(e)`
  reads `context.AttemptsLeft` (`4`…`0`); each wrong try also counts toward
  the account's own lockout, and at `0` the ticket is spent.
- `-070` (400, `ticket_invalid`) — unknown, used up, expired, another
  provider, or a wrong / missing `codeVerifier`; the ticket is spent: start
  the sign-in again.
- `-054` (400, `account_locked` or `user_blocked`, after the password was
  checked).
- An older gateway does not know the route (404, `NorbixNotFoundError`) and
  keeps answering `email_in_use`.

### The calls one by one

```dart
// 1. Open the start URL in the system browser (ASWebAuthenticationSession /
//    Custom Tabs, not an embedded web view). It is not a call: it redirects.
//    PKCE: keep the verifier in memory; only the challenge travels.
final pkce = createPkcePair();
final start = api.users.socialSignInUrl('google',
    returnUrl: 'https://app.example.com/oauth/callback',
    codeChallenge: pkce.codeChallenge);

// 2. The return page gets ?code=…&provider=google (or ?error=…).
//    Trade the code within 2 minutes for the project JWT (a sliding 30 days,
//    never past 90, renewed through onSessionToken; no refresh token):
final token = await api.users.exchangeSocialSignInCode(
    provider: 'google',
    body: {'code': code, 'codeVerifier': pkce.codeVerifier}) as Map<String, Object?>;
api.setBearerToken(token['bearerToken'] as String);

// Link another provider to the signed-in user (yourself only):
final linkPkce = createPkcePair();
final link = await api.users.startLinkIdentity(userId: 'usr_…', body: {
  'provider': 'github',
  'returnUrl': 'https://app.example.com/settings',
  'codeChallenge': linkPkce.codeChallenge,
}) as Map<String, Object?>;
// open link['authorizeUrl']; it comes back with ?intent=link&code=…
await api.users.linkIdentity(userId: 'usr_…',
    body: {'code': linkCode, 'codeVerifier': linkPkce.codeVerifier});
```

- `socialSignInUrl(provider, returnUrl:, codeChallenge:, env:)` puts
  the project id and a non-PROD env in the query, because a navigation sends
  no headers. It is built on the project's own API host, like the API calls.
  The start and the provider callback have no call method.
- `exchangeSocialSignInCode` sends no credentials, even when the client has a
  key or a JWT: the gateway refuses an old token on any route, and the
  exchange is how a user signs in again.
- `linkIdentity` now takes `{'code': …}` (the link code); `provider` /
  `providerToken` are gone.
- PKCE (S256) is optional but strongly recommended: `createPkcePair()` gives
  `codeVerifier` and `codeChallenge` (32 random bytes, base64url). A code
  started with a challenge needs its verifier; a verifier for a code started
  without one is refused too.
- Refusals: `CM-ERRORS-MEMBERSHIP-051` (code used, expired or unknown), `-055`
  (409, the provider account belongs to another user), `-056` (403, not
  yourself), `-058` (PKCE: `context.Reason` `verifier_missing`,
  `verifier_wrong` or `challenge_missing`; the code is used up — start
  again), `-059` (the challenge is not a 43-character S256). A refused
  `returnUrl` sends the browser to the environment's Admin Portal
  `/oauth/callback` with `error=return_url_not_allowed`.

## E-mail address verification (password sign-up)

A project can ask e-mail + password users to verify their address, and can
refuse password sign-in until they do (Hub membership authorization settings
`AllowUserVerification`, `UserVerificationCallback`, `RequireEmailVerification`).
The e-mail links to the project's verification callback with `#token=…`.
Both calls are public: no API key or sign-in needed.

```dart
// The callback page reads the token from the URL fragment:
final verified = await api.userAuth
    .verifyEmailAddress(body: {'token': token}) as Map<String, Object?>;
print('${verified['authId']} verified at ${verified['verifiedAtUtc']}');

// Sign-in refused because the address is not verified yet:
try {
  await signIn(email, password);
} on NorbixError catch (e) {
  if (isEmailNotVerifiedError(e)) {
    // "Check your inbox" — and offer a new link. Always answers OK.
    await api.userAuth
        .resendEmailAddressVerification(body: {'email': email});
  }
}
```

| Method | Route |
|--------|-------|
| `userAuth.verifyEmailAddress(body:)` | `POST /{version}/membership/userauth/email-verification/confirm` — `token`, `databaseIntegrationId?` → `authId`, `verifiedAtUtc` |
| `userAuth.resendEmailAddressVerification(body:)` | `POST /{version}/membership/userauth/email-verification/resend` — `email`, `databaseIntegrationId?`; always OK |

- `kEmailNotVerifiedErrorCode` is `CM-ERRORS-MEMBERSHIP-USERS-052`, the HTTP 401
  password sign-in refusal; `isEmailNotVerifiedError(e)` checks the error's
  code and every entry in `e.errors`.
- `verifyEmailAddress` refusals: `CM-ERRORS-MEMBERSHIP-USERS-051` (link invalid,
  expired, used or replaced), `-049` (the link is for another environment).
- These are not the passkey sign-up code routes (`startEmailVerification` /
  `confirmEmailVerification`).

## News and offers at sign-up

`users.saveEmailUser`, `users.saveUserNameUser` and `users.savePhoneUser` take
`marketingOptIn`: `true` when the person agreed to news and offers (for
example a ticked box on your sign-up form). Leave it out and the person starts
with marketing off. E-mails a person needs, like password reset or
verification, always go.

```dart
await api.users.saveEmailUser(
  body: {'email': 'ada@example.com', 'password': password},
  marketingOptIn: true,
);
```

The SDK sends `marketingOptIn` only when you pass it, and the body must then
be a map. A person who is already a contact keeps the choice they made before.
The typed requests in `references/` (`SaveNewUser`, `FinishInvitationRequest`,
Hub `ImportUserRowDto`) carry the same `marketingOptIn`.

## Realtime events

`api.realtime()` receives, live, the events a workflow `sse.publish` step or
a trigger's SSE action sends to the signed-in user — no polling. It opens
`/event-stream` on the project's API host with the user's token (read again
at every connect, so a renewed token is used), keeps the subscription alive
with heartbeats, and reconnects with backoff when the connection drops.

```dart
await api.auth.signIn(userName: 'olivia@example.com', password: password);

final realtime = api.realtime();                 // this user's own events
realtime.on('picture.progress', (event) {
  // event.data: the step's mapped tokens + workflowId, runId, stepId
  print(event.string('percent'));
});
realtime.onStatus((s) => print('realtime: $s')); // connecting, open, reconnecting, refused, closed
await realtime.connect();                        // completes once the stream is open
// …
await realtime.close();
```

In Flutter, `realtime.events` is a broadcast `Stream`:

```dart
StreamBuilder<NorbixRealtimeEvent>(
  stream: realtime.events.where((e) => e.name == 'picture.progress'),
  builder: (context, snap) => LinearProgressIndicator(
    value: (int.tryParse(snap.data?.string('percent') ?? '') ?? 0) / 100,
  ),
)
```

- `event.name` is the step's `eventName` (default `workflow.step.{stepId}`),
  `event.data` the payload's `data` (mapped token values are text).
  `event.notificationId` is set when the step had `persist: true`.
- Events sent to one user (`ToCurrentUser`, `ToSpecifiedUsers`) need no
  channel. To also receive `ToAll` events:
  `api.realtime(channels: [NorbixRealtimeChannels.inApp(projectId)])`.
- A 401 / 403 / 404 on connect is final: `connect()` throws a `NorbixError`
  (the gateway's `code`), the status is `refused`, there is no retry. So is a
  client with no session.
- There is no replay: an event sent while the app was offline or in the
  background is not sent again. When the status becomes `open`, read the
  current state once.
- Call `close()` when the screen goes away (`dispose`): the client runs
  until then. Mobile platforms pause the connection in the background;
  close on `paused` and `connect()` again on `resumed`.

## Errors

```dart
try {
  await api.files.getFileInfo(integrationId, path: 'a/b.txt');
} on NorbixError catch (e) {
  // httpStatus / errorCode are the names every Norbix SDK uses.
  // status / code are the same values, kept for older code.
  print('${e.httpStatus} ${e.errorCode}: ${e.message}');
  for (final item in e.errors) {
    print('${item.errorCode} ${item.fieldName}: ${item.message}');
  }
  print(e.body); // the answer exactly as it arrived
}
```

`message` and `errorCode` are the gateway's own. The gateway puts them inside
`responseStatus.errors[]`, so the SDK reads that list first, takes the first
entry for the message and the code, and keeps every entry in `errors`. Only
when the body has no `responseStatus` are the top-level `message` and
`errorCode` read. `Request failed (HTTP N)` with the code `NORBIX_HTTP_ERROR`
is the last fallback, used when the body says nothing — a 500 page that is not
JSON, say.

### Breaking change — a refused call now throws

The gateway answers a business refusal (an unknown id, a rule that says no)
with **HTTP 200** and `responseStatus.isSuccess = false`. The SDK used to hand
that answer back as a normal value, so code carried on as if the call had
worked. It now throws a `NorbixError` with `httpStatus` 200 and the gateway's
message and error code.

If your code checked `result['responseStatus']['isSuccess']` itself, move that
check into a `try / catch`. Endpoints that answer with raw bytes rather than a
document (`sendBytes` — file download, the public file link) are not JSON and
are unchanged.

## Database

`NorbixApi.database` is for your app's end users (records, their own records,
term reading). `NorbixHub.database` is for your back office: it manages the
schemas, taxonomies, integrations, schema triggers and saved aggregates, and it
reads and writes records with the project's rights. Every method takes the path
values as named arguments plus optional `query`, `body` (not on GET) and
`headers`, and returns the decoded JSON.

```dart
final api = NorbixApi();
final hub = NorbixHub();

// Records — the same calls exist on both clients
await hub.database.insertRecord(
  collectionName: 'orders',
  body: {'document': '{"title":"First"}'},
);
await hub.database.findRecords(
  collectionName: 'orders',
  query: {'pageSize': 20, 'pageNumber': 0},
);
await api.database.findOwn(collectionName: 'orders'); // only the caller's records

// Schemas
await hub.database.getDatabaseSchemaListSettings(id: schemaId);
await hub.database.updateDatabaseSchemaListSettings(id: schemaId, body: {...});
await hub.database.updateDatabaseSchemaEmbed(id: schemaId, body: {...});
await hub.database.applyDatabaseSchemaBundle(body: {...});

// Taxonomy trees
await hub.database.getDatabaseTaxonomyTree();
await hub.database.getDatabaseTaxonomyTermTree(taxonomyName: 'services');
await hub.database.getDatabaseMergedTermTree(taxonomyName: 'services');
await api.database.findMergedTermTree(taxonomyName: 'services');

// Try an aggregation pipeline before you save it
await hub.database.testDatabaseAggregate(body: {...});

// Update or delete EVERY record: an empty filter needs allRecords
await api.database.updateMany(
  collectionName: 'orders',
  body: {'filter': '{}', 'update': '{"archived":true}', 'allRecords': true},
);
await hub.database.deleteManyRecords(
  collectionName: 'orders',
  body: {'filter': '{}', 'allRecords': true},
);

// Read references as { id, display } instead of bare ids
final page = await api.database.find(
  collectionName: 'orders',
  expandReferences: true,
) as Map<String, dynamic>;
final order = jsonDecode((page['result'] as List).first as String) as Map<String, dynamic>;
final customer = ExpandedReference.maybeFrom(order['customer']);
print(customer?.displayText()); // "Jane Doe", or null when the customer is gone

// Nested forms and arrays: dotted paths, and arrayFilters for $[name]
await api.database.updateOne(
  collectionName: 'orders',
  id: orderId,
  body: {'update': '{"address.city":"Vilnius","lines.$[line].qty":3}'},
  arrayFilters: [
    {'line.sku': 'A-1'},
  ],
);

// Import a CSV / JSON file into a collection
final upload = await hub.database.requestImportUploadUrl(body: {...});
await hub.database.analyzeImportFile(body: {...});
final created = await hub.database.createCollectionImport(body: {...});
await hub.database.getCollectionImport(id: importId);
```

| Area | `NorbixHub.database` | `NorbixApi.database` |
| --- | --- | --- |
| Records | `findRecords`, `findOneRecord`, `insertRecord`, `insertManyRecords`, `updateOneRecord`, `updateManyRecords`, `replaceRecord`, `deleteRecord`, `deleteManyRecords`, `countRecords`, `distinctRecordValues`, `aggregateRecords`, `executeRecordsAggregate`, `changeRecordResponsibility`, `seedCollectionRecords`, `getCollectionIndexes` | `find`, `findOne`, `findOwn`, `insertOne`, `insertMany`, `updateOne`, `updateMany`, `replaceOne`, `deleteOne`, `deleteMany`, `count`, `distinct`, `aggregate`, `executeAggregate`, `changeResponsibility` |
| Schemas | `getDatabaseSchemas`, `getDatabaseSchema`, `saveDatabaseSchema`, `renameDatabaseSchema`, `deleteDatabaseSchema`, `getDatabaseSchemaDraft`, `updateDatabaseSchemaDraft`, `discardDatabaseSchemaDraft`, `publishDatabaseSchema`, `getDatabaseSchemaVersions`, `getDatabaseSchemaVersionDiff`, `updateDatabaseSchemaSettings`, `getDatabaseSchemaListSettings`, `updateDatabaseSchemaListSettings`, `getDatabaseSchemaIndexStatus`, `updateDatabaseSchemaEmbed`, `applyDatabaseSchemaBundle` | `getDatabaseSchemas`, `getDatabaseSchema` |
| Taxonomies and terms | `getDatabaseTaxonomies`, `getDatabaseTaxonomy`, `saveDatabaseTaxonomy`, `deleteDatabaseTaxonomy`, `getDatabaseTaxonomyTerm`, `saveDatabaseTaxonomyTerm`, `updateDatabaseTaxonomyTerm`, `deleteDatabaseTaxonomyTerm`, `deleteManyDatabaseTaxonomyTerms`, `getDatabaseTaxonomyTree`, `getDatabaseTaxonomyTermTree`, `getDatabaseMergedTermTree` | `findTerms`, `findTermsChildren`, `findTermTree`, `findTaxonomyTree`, `findMergedTermTree` |
| Schema triggers | `getSchemaTriggers`, `getSchemaTrigger`, `saveSchemaTrigger`, `enableSchemaTrigger`, `disableSchemaTrigger`, `deleteSchemaTrigger` | — |
| Integrations | `getDatabaseIntegrations`, `getDatabaseIntegration`, `saveDatabaseIntegration`, `testDatabaseIntegration`, `enableDatabaseIntegration`, `disableDatabaseIntegration`, `setDatabaseIntegrationAsDefault`, `deleteDatabaseIntegration`, `getAllowedFlexTiers`, `getNetworkAddresses` (the IP addresses Norbix connects from, per region), `revealManagedFlexConnectionString` | — |
| Saved aggregates | `getDatabaseAggregates`, `getDatabaseAggregate`, `saveDatabaseAggregate`, `testDatabaseAggregate`, `deleteDatabaseAggregate` | — |
| Collection imports | `requestImportUploadUrl`, `analyzeImportFile`, `createCollectionImport`, `getCollectionImports`, `getCollectionImport`, `deleteCollectionImport` | — |

Each taxonomy in `getDatabaseTaxonomies` also carries `description`,
`dependencies`, `parentName` and `dependencyRefs`. `dependencyRefs` is a list
of `{ "id": ..., "name": ... }` pairs in the same order as `dependencies`; a
dependency whose taxonomy no longer exists keeps its place with
`"name": null`. (It replaces the old `dependencyNames` list of plain names.)

Each saved aggregate (`getDatabaseAggregate`, `getDatabaseAggregates`) carries
`joinedCollections`: the collections its pipeline joins (`$lookup`). A schema
whose collection a saved aggregate joins cannot be deleted — see
`CM-ERRORS-SCHEMA-018` below.

Schema triggers are kept per environment. `getSchemaTriggers` lists only the
triggers of the client's env (`NorbixConfig.env`, PROD when not set), and
each row and `getSchemaTrigger` carry `env`. `getSchemaTrigger` returns the
owning schema id (`sch_…`) in `schemaId`. Enable, disable and delete act on
the copy in the client's env; when that env has no copy the call fails with
`CM-ERRORS-TRIGGERS-002`. Saving a trigger id that belongs to another schema
fails the same way.

When several triggers fire for the same event they run as a queue. Two
optional fields on `trigger` (every save: schema, membership, files and
payments triggers) shape it: `order` — a whole number, 0 or more; lower runs
earlier, a trigger without an order runs after the numbered ones, equal places
run by name — and `breakOnError` — `true` stops the later triggers of the same
event when this trigger's action fails (default `false`). Both come back on the
get and list calls; a negative `order` fails with `CM-ERRORS-TRIGGERS-008`.

```dart
await hub.database.saveSchemaTrigger(body: {
  'trigger': {
    'type': 'Schema',
    'schemaId': 'sch_orders',
    'name': 'notify ops first',
    'when': 'OnInserted',
    'isEnabled': true,
    'order': 1,
    'breakOnError': true,
    'action': {'type': 'WebhookCall'},
  },
});
```

`deleteDatabaseSchema` also drops the schema's records: its MongoDB
collection, with its indexes, in the request env (in every active database
integration of that env). For a schema with AI embed on, its records are also
removed from the AI knowledge. The delete is still refused when a saved
aggregate or a schema trigger uses the schema — nothing is dropped then. The
request and response shape did not change, and a retry is safe.

`renameDatabaseSchema` takes `{ "title": ... }` only. A rename to a name that
another schema in the same env already uses is always refused
(`CM-ERRORS-SCHEMA-002`); there is no flag to skip that check.

### Nested forms, arrays and references

The data schema (`getDatabaseSchema` / `getDatabaseSchemas`, the `$fieldType`
union) grew for the schema-content contract. The SDK hands the schema back as
decoded JSON; the shapes are in `references/hub.dtos.dart` and
`references/api.dtos.dart`:

| Field type | What it is | Keys |
| --- | --- | --- |
| `ObjectFieldDto` | a nested form — a closed sub-document with its own fields | `properties` (a list of fields, recursive), `required` |
| `ArrayFieldDto` | a list of one item type — a primitive, a reference, a nested form, another list | `items` (one field, recursive), `minItems`, `maxItems`, `uniqueItems` |
| `JsonFieldDto` | a free-form JSON object (`type: object`, `additionalProperties: true`, no `properties`) | `maxBytes` (BSON size cap, up to 1 MiB) |
| `CurrencyDefaultDto` | the `default` of a currency field | `value`, `currency` |

Nesting goes up to 5 levels (`CM-ERRORS-SCHEMA-036` beyond). Existing field
types gained keys: `default` and `unique` on string, decimal and integer;
`default` on date, boolean, currency, tags and enum; `minItems` / `maxItems`
on tags and file; `allowedFileType` / `maxSizeMb` on file; `multipleOf`,
`minimum` / `maximum` on currency; `displayField` on every reference kind
(required for collection and user references, `title` | `slug` for a
taxonomy, `name` for a role). A role reference stores the role **id**
(`pr_…_nr_…`), never its name.

**Reading references.** `find`, `findOne`, `findOwn` (API) and
`findRecords`, `findOneRecord` (Hub) take `expandReferences: true`. Every
reference value then comes back as `{ "id": ..., "display": ... }` — a list
of them for a `multiple` field, in place inside nested forms and array items.
`display` is the target's `displayField` (a user property, the role name,
the term's name or slug, the named field of the target record); it is `null`
when the target is gone. `ExpandedReference.maybeFrom(value)`,
`ExpandedReference.listFrom(value)`, `isMissing` and
`displayText(language: 'en')` read the value out of the decoded record. The
caller needs read permission on **every** source the schema links to
(users, roles, the taxonomy, the target collection, the files integration);
otherwise the read is refused with `CM-ERRORS-DATABASE-056` naming the
source — read again without the flag to get the ids. Left unset, nothing is
added to the request and the response is what it was.

**Writing nested data.** The `update` document of `updateOne` / `updateMany`
(and the Hub pair) reaches nested data through dotted paths:
`{"address.city": "Vilnius"}` (a member), `{"lines.2.qty": 3}` (an element by
index), `{"lines.$[].qty": 1}` (every element), `{"lines.$[line].qty": 3}`
together with `arrayFilters: [{'line.sku': 'A-1'}]` (the elements a filter
matches; one filter per `$[name]`). `arrayFilters` takes a Dart list (encoded
for you) or the JSON string, and is added to the map `body` as
`arrayFilters`. A record's nested form is closed — an undeclared member is
refused (`-047`); the root stays open. Filters pass through to MongoDB
(`{"address.city": "Vilnius"}`, `$elemMatch`), `sortBy` and `distinct` take a
dotted path through nested forms (`address.city`) but not through a list
(`lines.qty`, `tags` — `-039`: a list cannot be paged on).

**Terms.** Every term row (`findTerms`, `findTermsChildren`, the trees;
Hub term reads) carries `slug` — lower-case, derived from the name on insert
and on rename, unique within the taxonomy (`springfield`, `springfield-2`).
`saveDatabaseTaxonomyTerm` / `updateDatabaseTaxonomyTerm` accept an explicit
`slug` in the document; one another term already has is refused
(`CM-ERRORS-TAXONOMIES-012`). A legacy term shows `slug: null`.

### Database rules and error codes

| Situation | What happens |
| --- | --- |
| `updateMany` / `deleteMany` (and Hub `updateManyRecords` / `deleteManyRecords`) with an empty filter `{}` and no `allRecords: true` | refused, `CM-ERRORS-DATABASE-037`. For update-many a missing filter counts as `{}`. |
| `updateOne` / `updateMany` body with `$` operators (`$inc`, `$set`, …) | refused, `CM-ERRORS-DATABASE-035`. Send the new field values, not operators. |
| `insertOne` / `insertMany` / `replaceOne` with a broken document | `CM-ERRORS-DATABASE-036` "Invalid record document"; for insert-many `error.errors.first.context['Index']` names the bad document. |
| `findTerms` / `findTermsChildren` filter with `$where`, `$function` or `$accumulator` | refused, `CM-ERRORS-DATABASE-031`. |
| `changeResponsibility` to someone who is not a user of the project in that env | refused, `CM-ERRORS-MEMBERSHIP-USERS-012`. |
| Deleting a schema that a saved aggregate joins | refused, `CM-ERRORS-SCHEMA-018`; `context['BlockerAggregateNames']` lists the aggregates. |
| A term read by an unknown taxonomy name | `CM-ERRORS-TAXONOMIES-010` (the merged tree used to answer `-003`). |
| A term read with a taxonomy name over 40 characters | `CM-ERRORS-TAXONOMIES-005`. |
| A whole-taxonomy, merged or `includeTerms` tree with more than 5000 terms | `CM-ERRORS-TAXONOMIES-011`. `getDatabaseTaxonomyTree(query: {'includeTerms': true})` now fails when the term read fails, instead of returning taxonomies without terms. |
| Update, replace or change-owner on a soft-deleted record | "not found"; update-many skips soft-deleted records. |
| A record value that breaks a schema keyword | one code per keyword, `context['FieldName']` is the full path (`customer.address.zip`, `lines[0].qty`) and `context['Keyword']` names the rule: `CM-ERRORS-DATABASE-030` required · `-039` type (also a single value on a `multiple` field, a sort through a list) · `-040` length (`minLength` / `maxLength`, `minItems` / `maxItems`, a JSON field over `maxBytes`) · `-041` pattern · `-042` format (email / uri / uuid, a file id, a currency code) · `-043` range (`minimum` / `maximum`) · `-044` multipleOf · `-045` enum · `-046` uniqueItems · `-047` properties (a currency / geolocation member missing or unknown, an undeclared member in a nested form) · `-048` coordinates · `-049` translateOptions. |
| A reference id whose target does not exist | `CM-ERRORS-DATABASE-050` user · `-051` role (a role **name** is refused too — store the id) · `-052` taxonomy term · `-053` record of the target collection · `-054` file; `context['MissingId']` names it. `-055` when the target itself cannot be read (the taxonomy is not in the project, the files integration cannot be opened). |
| `expandReferences: true` by a caller without read on a linked source | refused, `CM-ERRORS-DATABASE-056`; `context` carries `SourceKind`, `Source`, `Fields`, `MissingPermissions` — one error per source. |
| `arrayFilters` that do not pair with the `$[name]` paths of the update, or an update whose paths overlap (`address` and `address.city`) | refused, `CM-ERRORS-DATABASE-014` (wrapped in `CM-ERRORS-PROPERTY-002` on `Update` / `ArrayFilters`). |
| Saving a schema nested deeper than 5 levels / whose `default` breaks the field's own rules / whose nested `required` names an undeclared field | `CM-ERRORS-SCHEMA-036` / `-037` / `-038`. A schema key the meta schema does not know is `-010` with the key named; a numeric keyword outside what its type holds is `-022`. |
| A collection reference whose `displayField` is not a field of the target schema; a draft, rename or delete on a schema another schema's reference shows | `CM-ERRORS-SCHEMA-039` / `-040` / `-041`; the dependents are named. |
| A term saved with an explicit `slug` another term of the taxonomy has / a slug with no letter or digit left | `CM-ERRORS-TAXONOMIES-012` / `-013`. |

Rights that changed:

- A caller with only own-record rights (`createAsUser`, `updateOwn`,
  `deleteOwn`) may call `insertMany`, `updateMany` and `deleteMany`; the call
  touches only that caller's own records (it used to be a 403).
- `testDatabaseAggregate` needs `database:create` or `database:update` on the
  aggregate, plus read. A key with read only is refused.
- `saveDatabaseTaxonomy` with the `viewId` of an existing taxonomy is an
  update and needs `database:update` on that taxonomy; without a `viewId` it
  is a create and needs `database:create`.
- Term reads by taxonomy name (term list, children, term tree, merged tree)
  need `database:read` on `database:term:<taxonomy id>`; the merged tree also
  needs it on every nested taxonomy.

Each of these errors arrives as a `NorbixError` (see [Errors](#errors)):
read `error.errorCode` and `error.errors`.

## Working with terms

A **taxonomy** is a named tree of **terms** (labels). A term can have one parent (a clean hierarchy) or several parents (the same item under many categories). Pick the call that matches what you want:

| I want to… | Call | Returns |
| --- | --- | --- |
| Get a taxonomy's terms as a flat list | `findTerms` | a paginated `list` of terms |
| Get only the children of one term | `findTermsChildren` | a `list` of child terms (direct + multi-parent) |
| Get a taxonomy's terms as a ready-made tree | `findTermTree` | a `tree` of nested term nodes |
| Get the taxonomy structure (e.g. Countries → Cities) | `findTaxonomyTree` | a `tree` of taxonomy nodes |

The examples below all use one example `services` taxonomy shaped like this:

```text
Indoors
  └─ Air conditioning
       └─ Wall-mounted
Outdoors
  └─ Solar panels
```

---

### List a taxonomy's terms (flat)
**Goal:** show every term of `services` in a simple list, in display order.
```dart
final res = await api.database.findTerms(taxonomyName: 'services');
```
```json
{
  "list": {
    "items": [
      { "id": "term_indoors",   "taxonomyName": "services", "parentId": null,           "order": 1, "name": "Indoors" },
      { "id": "term_air_con",   "taxonomyName": "services", "parentId": "term_indoors", "order": 1, "name": "Air conditioning" },
      { "id": "term_wall",      "taxonomyName": "services", "parentId": "term_air_con", "order": 1, "name": "Wall-mounted" },
      { "id": "term_outdoors",  "taxonomyName": "services", "parentId": null,           "order": 2, "name": "Outdoors" },
      { "id": "term_solar",     "taxonomyName": "services", "parentId": "term_outdoors","order": 1, "name": "Solar panels" }
    ],
    "hasMore": false, "hasPrevious": false, "startingAfter": null, "endingBefore": null
  },
  "responseStatus": { "isSuccess": true }
}
```
The list is flat — every term is one row, with its `parentId` telling you where it sits. The nesting is not built for you here (use `findTermTree` for that).

---

### List only top-level terms (filtered)
**Goal:** show just the roots (no parent) — for the first level of a menu.
```dart
final res = await api.database.findTerms(
  taxonomyName: 'services',
  query: {'filter': '{ "parentId": null }'},
);
```
```json
{
  "list": {
    "items": [
      { "id": "term_indoors",  "taxonomyName": "services", "parentId": null, "order": 1, "name": "Indoors" },
      { "id": "term_outdoors", "taxonomyName": "services", "parentId": null, "order": 2, "name": "Outdoors" }
    ],
    "hasMore": false, "hasPrevious": false, "startingAfter": null, "endingBefore": null
  },
  "responseStatus": { "isSuccess": true }
}
```
`filter` is an optional MongoDB filter, ANDed with the taxonomy. Use it to fetch one level at a time (lazy tree loading) or to find terms by any field.

---

### Get a term's children
**Goal:** the user expanded *Indoors* — load what is directly under it.
```dart
final res = await api.database.findTermsChildren(
  taxonomyName: 'services',
  parentId: 'term_indoors',
);
```
```json
{
  "list": {
    "items": [
      {
        "id": "term_air_con",
        "taxonomyName": "services",
        "parentId": "term_indoors",
        "order": 1,
        "name": "Air conditioning",
        "multiParents": [
          { "taxonomyId": "tax_service_types", "parentId": "term_indoors",          "name": "Indoors" },
          { "taxonomyId": "tax_service_types", "parentId": "term_energy_efficient", "name": "Energy efficient" }
        ]
      }
    ],
    "hasMore": false, "hasPrevious": false
  },
  "responseStatus": { "isSuccess": true }
}
```
This returns **both** direct children (their `parentId` is `term_indoors`) **and** multi-parent children (terms that list `term_indoors` in `multiParents`). Parent names are already resolved, so no second lookup.

---

### Multi-parent: one product in several categories
**Goal:** in a `products` taxonomy, a *Relaxing massage oil* belongs to *For couples*, *Gift ideas*, **and** *Body care*. Listing the children of **any** of those categories returns it.
```dart
final res = await api.database.findTermsChildren(
  taxonomyName: 'products',
  parentId: 'term_gift_ideas',
);
```
```json
{
  "list": {
    "items": [
      {
        "id": "term_relaxing_oil",
        "taxonomyName": "products",
        "name": "Relaxing massage oil",
        "multiParents": [
          { "taxonomyId": "tax_categories", "parentId": "term_for_couples", "name": "For couples" },
          { "taxonomyId": "tax_categories", "parentId": "term_gift_ideas",  "name": "Gift ideas" },
          { "taxonomyId": "tax_categories", "parentId": "term_body_care",   "name": "Body care" }
        ]
      }
    ],
    "hasMore": false, "hasPrevious": false
  },
  "responseStatus": { "isSuccess": true }
}
```
One product, three category links — no duplicate listings. The same product would also come back from the children of `term_for_couples` and `term_body_care`.

---

### Get the whole term tree in one call
**Goal:** render the full `services` tree at once, already nested.
```dart
final res = await api.database.findTermTree(taxonomyName: 'services');
```
```json
{
  "tree": [
    {
      "id": "term_indoors",
      "name": "Indoors",
      "order": 1,
      "children": [
        {
          "id": "term_air_con",
          "name": "Air conditioning",
          "order": 1,
          "children": [
            { "id": "term_wall", "name": "Wall-mounted", "order": 1, "children": null }
          ]
        }
      ]
    },
    {
      "id": "term_outdoors",
      "name": "Outdoors",
      "order": 2,
      "children": [
        { "id": "term_solar", "name": "Solar panels", "order": 1, "children": null }
      ]
    }
  ],
  "responseStatus": { "isSuccess": true }
}
```
Roots are in `tree`; each node carries its own `children`; a leaf has `children: null`. The tree arrives ready to render — no client-side tree building.

---

### Get only a sub-tree, capped by depth
**Goal:** start from *Indoors* and go at most 2 levels deep.
```dart
final res = await api.database.findTermTree(
  taxonomyName: 'services',
  query: {'rootTermId': 'term_indoors', 'depth': 2},
);
```
```json
{
  "tree": [
    {
      "id": "term_indoors",
      "name": "Indoors",
      "order": 1,
      "children": [
        { "id": "term_air_con", "name": "Air conditioning", "order": 1, "children": null }
      ]
    }
  ],
  "responseStatus": { "isSuccess": true }
}
```
With `depth` 2 you get *Indoors* (level 1) and *Air conditioning* (level 2); *Wall-mounted* (level 3) is cut off, so *Air conditioning* shows `children: null`.

---

### Get the taxonomy structure tree — without terms
**Goal:** see how taxonomies relate to each other (e.g. a `Cities` taxonomy whose parent is `Countries`), structure only.
```dart
final res = await api.database.findTaxonomyTree();
```
```json
{
  "tree": [
    {
      "viewId": "txn_countries",
      "taxonomyName": "Countries",
      "taxonomySlug": "countries",
      "parentId": null,
      "children": [
        { "viewId": "txn_cities", "taxonomyName": "Cities", "taxonomySlug": "cities", "parentId": "txn_countries", "children": null, "terms": null }
      ],
      "terms": null
    }
  ],
  "responseStatus": { "isSuccess": true }
}
```
This is the **taxonomy** tree, not the term tree: nodes are taxonomies. Every `terms` is `null` because we did not ask for terms.

---

### Get the taxonomy structure tree — with terms
**Goal:** same structure, but also pull each taxonomy's terms in the same call.
```dart
final res = await api.database.findTaxonomyTree(
  query: {'includeTerms': true},
);
```
```json
{
  "tree": [
    {
      "viewId": "txn_countries",
      "taxonomyName": "Countries",
      "taxonomySlug": "countries",
      "parentId": null,
      "terms": [
        { "id": "term_lt", "name": "Lithuania", "order": 1, "children": null },
        { "id": "term_lv", "name": "Latvia",    "order": 2, "children": null }
      ],
      "children": [
        {
          "viewId": "txn_cities",
          "taxonomyName": "Cities",
          "taxonomySlug": "cities",
          "parentId": "txn_countries",
          "terms": [
            { "id": "term_vilnius", "name": "Vilnius", "order": 1, "children": null },
            { "id": "term_kaunas",  "name": "Kaunas",  "order": 2, "children": null }
          ],
          "children": null
        }
      ]
    }
  ],
  "responseStatus": { "isSuccess": true }
}
```
Now each taxonomy node's `terms` holds that taxonomy's full term tree (same shape as `findTermTree`) — *Countries* carries its countries, *Cities* carries its cities.

> Every term-reading call also accepts an optional `databaseIntegrationId` to target a non-default database.

## Files

### Public file links

A file or a whole folder can be made readable by anyone holding its link.
Publishing is a Hub action and needs your key; *reading* the link needs
nothing at all.

```dart
final hub = NorbixHub(config: NorbixConfig(baseUrl: 'https://hub.norbix.ai', apiKey: 'k'));

// Publish one file, or a whole folder prefix (one record, however many
// files sit under it, at any depth — the root cannot be published).
await hub.files.makeFilePublic(
  body: {'filesIntegrationId': 'nbin_1', 'path': 'docs/invoice.pdf'},
);
await hub.files.makeFolderPublic(
  body: {'filesIntegrationId': 'nbin_1', 'path': 'docs'},
);

// Take it back. makeFilePrivate is refused while a folder above the file
// is public — switch the folder off instead.
await hub.files.makeFilePrivate(
  body: {'filesIntegrationId': 'nbin_1', 'path': 'docs/invoice.pdf'},
);
await hub.files.makeFolderPrivate(
  body: {'filesIntegrationId': 'nbin_1', 'path': 'docs'},
);
```

The biggest file a project accepts is one setting for all its environments, 1 to
5120 MB. A bigger upload is refused when it is committed. The current value is
`maxUploadSizeMb` on the project; none means 500.

```dart
await hub.files.updateFilesMaxUploadSize(body: {'maxUploadSizeMb': 1024});
```

Reading a published file is the one call in this SDK that goes out with **no**
credentials — the link has to work in an e-mail, in an `<img src>`, or in a
browser on a stranger's phone. It answers with the raw bytes:

```dart
final api = NorbixApi();
final bytes = await api.files.getPublicFile(
  publicId: 'nbpf_abc',
  name: '2026/q1/report.pdf', // slashes stay slashes for a folder link
);
```

Every miss — unknown id, wrong name, made private again, file gone — is the
same plain `404`, on purpose: a more precise answer would tell a stranger that
the file exists.

### A file by its id

A file's id is stable: every listing, `getFileInfo`, this call and a record's
file field name the same file by the same id (a moved file gets a new id).
`id` is the `nbfl_…` value the Files endpoints return, or its bare UUID —
a record's file field accepts both.

```dart
// API — the path carries both values
final info = await api.files.getFileById(
  filesIntegrationId: 'nbin_1',
  id: 'nbfl_abc',
) as Map<String, dynamic>;
print(info['file']['fileName']); // the getFileInfo shape: file, isPublic, publicUrl

// Hub — the same answer, the values go as query parameters
await hub.files.getFileById(filesIntegrationId: 'nbin_1', id: 'nbfl_abc');
```

An id no file of the integration has is a `404` (`NorbixNotFoundError`).

### Testing an integration before you save it

`hub.files.testFilesIntegration` tries the credentials against the storage
provider and answers whether they work. Nothing is saved — use it before
`saveFilesIntegration` to tell a bad key from a bad bucket.

### Testing a saved integration from the API

`api.files.testFilesIntegration` runs a live probe against an integration that
is already saved: it uploads a small file, reads it, lists the folder and
deletes the file again. It answers one entry per step. Because it writes to the
storage, the API key needs the `files:create` permission.

```dart
final api = NorbixApi(config: NorbixConfig(baseUrl: 'https://api.norbix.ai', apiKey: 'k'));
final res = await api.files.testFilesIntegration(filesIntegrationId: 'nbin_1')
    as Map<String, dynamic>;
for (final step in res['items'] as List) {
  print('${step['operation']}: ${step['result']}'); // UploadFile: OK, GetFile: OK, ...
}
```

## Saved secrets of an integration

`hub.integrations.getIntegrationSecrets(integrationId: id, query: {'env': 'TEST'})`
lists which secrets of an integration of any module are saved (`isSet`) and which
may be removed (`isOptional`) — never a value. Remove optional ones with
`hub.integrations.removeIntegrationSecrets(integrationId: id, body: {'keys': ['webhookSigningSecret']})`;
a needed key answers `CM-ERRORS-SECRETS-012` and nothing changes.

## Keyless cloud connections

The AWS (S3, SES, Lambda) and Azure (Blob, Communication Services, Functions)
save requests take `authMode`: `Keyless` (the gateway default when left out)
or `AccessKey`. Keyless stores no secret: ask for the setup, run the script it
returns in the cloud account, then save with the same integration id and the
role ARN (AWS) or tenant + client id (Azure). A key mode needs
`acceptKeyRisk: true`, or the save is refused (`CM-ERRORS-INTEGRATIONS-034`).

```dart
final setup = await hub.integrations.getKeylessIntegrationSetup(
  query: {'module': 'files', 'cloud': 'aws'},
) as Map<String, dynamic>;
// setup['available'], setup['unavailableReason'], setup['subject'],
// setup['audience'], setup['script'], setup['integrationId'],
// setup['templates'] — templates: ready CloudFormation / Bicep / Terraform files for this integration
```

## Payments

### Orders and checkout

`api.payments` creates a payment order for a buyer, reads it back and starts a
provider checkout (e.g. Montonio) for it. Amounts are minor units (cents).

| Method | Route | Answers |
| --- | --- | --- |
| `createPaymentOrder(body:)` | `POST /{version}/payments/orders` — `buyerUserId`, `merchantReference`, `idempotencyKey?`, `currency`, `priceVersion`, `lines` (`sku?`, `title?`, `quantity`, `unitAmountMinor`), `metadata?` | `{ id }` (`ord_…`) |
| `getPaymentOrder(id:)` | `GET /{version}/payments/orders/{id}` | `{ item: PaymentOrderDto }` |
| `getPaymentOrders(query:)` | `GET /{version}/payments/orders` — `buyerUserId?`, `merchantReference?`, `status?` | `{ list: Paginated<PaymentOrderDto> }` |
| `startPaymentCheckout(id:, body:)` | `POST /{version}/payments/orders/{id}/checkout` — `integrationId`, `method?`, `returnUrl`, `preferredCountry?`, `preferredProvider?` | `{ checkout, reused, order }` |

```dart
final created = await api.payments.createPaymentOrder(body: {
  'buyerUserId': userId,
  'merchantReference': 'ad-1042-promo-1',
  'idempotencyKey': 'ad-1042-promo-1', // same body + same key -> same id
  'currency': 'EUR',
  'priceVersion': 'v1',
  'lines': [
    {'sku': 'star-day', 'title': 'Star × day', 'quantity': 21, 'unitAmountMinor': 30},
  ],
}) as Map<String, dynamic>;

final started = await api.payments.startPaymentCheckout(
  id: created['id'] as Object,
  body: {'integrationId': 'int_montonio', 'returnUrl': 'https://shop.example/return'},
) as Map<String, dynamic>;
print(started['checkout']['paymentUrl']); // send the buyer here
```

When the provider confirms the payment, the project's webhook destinations get
`payments.order.paid` (see `doc/webhooks_receiver.md`).

## Logs

### Write your app's own log lines

`api.logs.writeLogs` sends 1–100 entries to the project's Logs. The call
returns at once — the entries are queued — and answers `{ accepted }`.

```dart
await api.logs.writeLogs(body: {
  'entries': [
    {
      'level': 'error', // information (default) | warning | error
      'title': 'Payment failed', // 1–200 characters
      'message': 'card declined', // at most 8 000
      'eventCode': 'order:payment_failed', // stored as app:order:payment_failed
      'correlationId': 'checkout-42', // groups lines into one flow
      'meta': {'orderId': 'ord_1'}, // at most 20 keys
    },
  ],
});
```

Refusals: 400 for a broken entry, 400 `CM-ERRORS-LOGGING-002` when the Logs
module is off, and 429 `CM-ERRORS-LOGGING-003` when the project's per-minute
quota is used up. The 429 is a `NorbixRateLimitError`; its
`retryAfterSeconds` (the `Retry-After` header) says when to send again. The SDK
never resends a POST on its own.

```dart
try {
  await api.logs.writeLogs(body: {'entries': entries});
} on NorbixRateLimitError catch (e) {
  await Future<void>.delayed(Duration(seconds: e.retryAfterSeconds ?? 60));
}
```

### Read, clean and configure (Hub)

| Method | Route |
| --- | --- |
| `getLogs(query:)` | `GET /{version}/logs` — `level?`, `module?`, `logCorrelationId?`, `eventCode?`, `search?`, `metaKey?` + `metaValue?`, `fromUtc?`, `toUtc?`, `pageSize?`, `startingAfter?`, `endingBefore?` |
| `getLog(id:)` | `GET /{version}/logs/{id}` — one entry by id |
| `getLogsByCorrelationId(query:)` | `GET /{version}/logs/audit` — `targetCorrelationId` |
| `cleanLogs()` | `POST /{version}/logs/clean` — deletes every stored entry |
| `getLogSettings()` / `saveLogSettings(body:)` | `GET` / `POST /{version}/logs/settings` — `skipCloudDashboardLogs`, `skipHttpBodyMeta`, `aiChatLoggingEnabled` |
| `getLoggingIntegrations`, `getLoggingIntegration`, `saveLoggingIntegration`, `testLoggingIntegration`, `enableLoggingIntegration`, `disableLoggingIntegration`, `deleteLoggingIntegration` | `/{version}/logs/integrations…` |

### Logging integrations — test after saving

Nothing is delivered to a logging integration (Datadog, AWS CloudWatch,
MongoDB, …) until its last test passed. After saving or changing one, call
`testLoggingIntegration`:

```dart
final saved = await hub.logs.saveLoggingIntegration(body: {
  'integration': {
    'provider': 'MongoDB',
    'integrationName': 'Audit copy',
    'isEnabled': true,
    'connectionString': 'mongodb+srv://…',
    'databaseName': 'logs', // optional
  },
}) as Map<String, dynamic>;
await hub.logs.testLoggingIntegration(body: {'integrationId': saved['id']});
```

Request types (`MongoDbLoggingIntegrationRequest`,
`DataDogLoggingIntegrationRequest` with its `site`,
`AwsCloudWatchLoggingIntegrationRequest`, …) are in `references/hub.dtos.dart`.

## Notifications

### Preview a notification with its signed link (no sign-in)

The push, email and SMS preview routes open with the signed link (`hash`)
alone — no API key or bearer token needed. When the client does have a
credential it is still sent; without one the SDK sends no credential header
and does not throw.

```dart
final hub = NorbixHub(); // no apiKey, no bearerToken
final preview = await hub.emailNotifications.previewEmailNotification(
  query: {'hash': signedLink},
);
// also: hub.pushNotifications.previewPushNotification(...),
//       hub.smsNotifications.previewSmsNotification(...)
```

A signed-in member can pass `projectId` + `notificationId` in `query`
instead of `hash`. A bad or expired link throws `NorbixAuthError` (401).

### SMS

`hub.smsNotifications` covers every SMS Hub endpoint (35): the module
switch (`enableSms`, `disableSms`, `getSmsDisableDependencies`,
`getSmsSettings`), integrations (`getSmsIntegrations`, `getSmsIntegration`,
`saveSmsIntegration`, `testSmsIntegration`,
`confirmSmsIntegrationHumanDelivery`, `deleteSmsIntegration`,
`setSmsIntegrationAsDefault`, `enableSmsIntegration`,
`disableSmsIntegration`), templates (`getSmsTemplates`, `getSmsTemplate`,
`createSmsTemplate`, `updateSmsTemplate`, `deleteSmsTemplate`,
`archiveSmsTemplate`, `unArchiveSmsTemplate`, `cloneSmsTemplate`,
`getSmsMessageContentTokens`, `renderSms`) and campaigns
(`getSmsCampaigns`, `createSmsCampaign`, `getSmsCampaign`,
`deleteSmsCampaign`, `stopSmsCampaign`, `retryFailedSmsNotifications`,
`getSmsCampaignStatistics`,
`getSmsCampaignBatches`, `getSmsCampaignBatchNotifications`,
`getSmsCampaignBatchNotification`, `getSmsCampaignMessages`), plus
`previewSmsNotification` above.

```dart
final hub = NorbixHub(config: NorbixConfig(baseUrl: 'https://hub.norbix.ai', apiKey: 'k'));

// What would a module switch-off affect? Ask before disableSms().
final deps = await hub.smsNotifications.getSmsDisableDependencies();

// Render a template's Razor code with token values before saving it.
final text = await hub.smsNotifications.renderSms(
  body: {
    'code': 'Hi @Model.FirstName, your code is @Model.Code',
    'tokens': [
      {'name': 'FirstName', 'value': 'Ada'},
      {'name': 'Code', 'value': '4242'},
    ],
  },
);

// Send to account users (the owner and team members). Members without a
// phone number are skipped — each member saves their own with
// hub.accounts.updateMyAccountUserPhone (see Account below).
await hub.smsNotifications.createSmsCampaign(body: {
  'templateId': 'tmpl_1',
  'integrationId': 'nbin_1',
  'deliveryType': 'AccountUsers',
  'accountUsers': {
    'recipientsSourceType': 'AccountUsers',
    'recipients': ['usr_owner', 'usr_member'],
    'campaignTime': 1767225600, // unix seconds, UTC
  },
});

// Only one campaign: filter the list by its id.
final one = await hub.smsNotifications.getSmsCampaigns(
  query: {'campaignId': 'cmp_1'},
);

// Stop a running campaign — no further messages go out; this cannot be undone.
await hub.smsNotifications.stopSmsCampaign(id: 'cmp_1');
```

The SMS template content has a `body` only — there is no `subject` (the
sender is the integration). A campaign lists `createdById`, the user who
created it.

Ids travel in the path under the gateway's own names: `stopSmsCampaign(id:)`
calls `POST /{version}/notifications/sms/campaigns/{Id}/stop`.
Gone because their routes no longer exist on the gateway:
`smsRazorSyntaxCheck` (`renderSms` is the replacement) and the one-message
calls `getSmsCampaignMessage`, `getEmailCampaignMessage` and
`getPushCampaignMessage` (`GET …/campaigns/{campaignId}/messages/{id}`) —
read the campaign's messages with `get*CampaignMessages(campaignId:)`, or one
message of a batch with `get*CampaignBatchNotification`.

### Retrying failed recipients

`emailNotifications.retryFailedEmailNotifications`,
`smsNotifications.retryFailedSmsNotifications` and
`pushNotifications.retryFailedPushNotifications` send the failed recipients
of a campaign again (`POST /{version}/notifications/{email|sms|push}/campaigns/{Id}/retry-failed`,
gateway 2.3.9). Only rows whose send failed are selected — never one the
provider accepted — each as a new attempt with the same notification id.

The body is a map:

| Field | Meaning |
|-------|---------|
| `idempotencyKey` | Required, at most 64 characters. The same key again sends nothing and returns the first answer (`replayed: true`); the same key with another body is refused (409). |
| `databaseIntegrationId` | Optional. Default: the project's default database integration. |
| `notificationIds` | Optional. Only these notification ids. Default: every failed recipient of the campaign. |
| `includeAmbiguous` | Optional, default `false`. Also retry rows whose failure is `Ambiguous` (a timeout after the request was sent) — this **may send a duplicate**; the answer then carries a `warning`. |
| `categories` | Optional. Only these failure classes: `Transient`, `Permanent`, `Unknown`. Default: all three. |

The SDK sends the map as it is — nothing is filled in for you, so an unset
optional is simply not sent. The answer is
`{retryRequestId, selected, skipped, replayed, warning?}`: `skipped` counts
the rows left out per reason (`AlreadyAccepted`, `InFlight`, `Ambiguous`,
`NotFound`, `Blocked`, `Category`). It can also carry `optedOut`, `compliance`, `undeliverable`:
the people the send gates stopped during the retry. Those keys are added to the
stored answer later and are part of `selected`.

```dart
final answer = await hub.emailNotifications.retryFailedEmailNotifications(
  id: 'cmp_1',
  body: {
    'idempotencyKey': 'retry-cmp_1-2026-10-26',
    'categories': ['Transient'],
  },
) as Map<String, dynamic>;
print('${answer['selected']} sent again, skipped: ${answer['skipped']}');
```

A campaign's messages now carry the delivery state too
(`get*CampaignBatchNotification`: `state`, `stateChangedAt`, `attempts`,
`deliveryEvents`, `deliveryOutcome`), and `get*CampaignStatistics` adds
`failedRetryable` and `cancelled`.

### Email click ids (`nblid`)

`emailNotifications.updateEmailClickTracking` switches the project's click ids
on or off (`PATCH /{version}/notifications/email/settings/click-tracking`, body
`{'enabled': true}`; off by default, the current value is `emailClickTracking`
on the project). When on, every web link in the project's **marketing** emails
gets `?nblid=<click id>`. Transactional emails, unsubscribe and preference
links, and links marked `data-nblid="off"` are never changed.

Norbix does not see the click itself: your own site, server logs or analytics
hand the `nblid` back with `emailNotifications.recordEmailClicks`
(`POST /{version}/notifications/email/clicks`), so it only helps for links to
sites you own. The body is `clicks`, 1 to 500 of
`{nblid, url?, clickedAt?, userAgent?}` (`clickedAt` defaults to now). The same
`nblid` + `url` + `clickedAt` sent again answers `duplicate`, so a retry is
safe. The answer is `{recorded, duplicates, flagged, rejected, clicks}`, one
result per click: `index`, `status` (`recorded` / `duplicate` / `rejected`),
`reason?` (`not-valid` / `not-found` / `in-future`), `flag?`
(`suspected-scanner`) with `flagReason?` (`user-agent` / `too-soon` / `burst`),
`campaignId?`, `notificationId?`, `linkIndex?` and `to?` (who the email went
to). A click id that is not valid is a rejected click, not an error; 0 or more
than 500 clicks is `CM-ERRORS-EMAILS-030` (400). A flagged click also shows
`flag` / `flagReason` on the notification's status history.

```dart
await hub.emailNotifications.updateEmailClickTracking(body: {'enabled': true});

final answer = await hub.emailNotifications.recordEmailClicks(body: {
  'clicks': [
    {'nblid': nblidFromTheQueryString, 'url': 'https://shop.example.com/sale'},
  ],
}) as Map<String, dynamic>;
print('${answer['recorded']} recorded, ${answer['rejected']} rejected');
```

### Cloning a template

`emailNotifications.cloneEmailTemplate`, `smsNotifications.cloneSmsTemplate`
and `pushNotifications.clonePushTemplate` copy a template and answer the new
copy's id (`{'id': '…'}`), so you can open or edit the copy without listing
the templates again:

```dart
final copy = await hub.emailNotifications.cloneEmailTemplate(id: 'tpl_welcome')
    as Map<String, dynamic>;
final template =
    await hub.emailNotifications.getEmailTemplate(id: copy['id'] as String);
```

### Your own team-member record and phone

Two calls on `hub.accounts` work on the signed-in person only — never on
another member, so there is no user id:

| Method | Call |
|--------|------|
| `getMyAccountUserProfile()` | `GET /{version}/account/me` — your own team-member (or owner) record in `item`; `item.generalInfo.phone` is your phone number. Not the organisation profile (`getAccountProfile`). |
| `updateMyAccountUserPhone(body:)` | `PUT /{version}/account/me/phone` — save your phone number (`{'phone': '+37060000000'}`, E.164); an empty `phone` clears it |

"Account users" SMS campaigns send to this number; a member without one is
skipped.

```dart
final me = await hub.accounts.getMyAccountUserProfile();
await hub.accounts.updateMyAccountUserPhone(body: {'phone': '+37060000000'});
```

To read another member, use `hub.accounts.getTeamMember(memberId: 'usr_…')`
(`GET /{version}/account/team/member/{MemberId}`): names, e-mail, phone,
account roles and push devices.

### Your own e-mail preferences

The signed-in person chooses which optional e-mails Norbix sends them:

| Method | Call |
|--------|------|
| `getMyEmailPreferences()` | `GET /{version}/account/me/email-preferences` — `item`: `gettingStartedTips`, `newsAndOffers` and `alwaysSent` (e-mails that are always sent) |
| `updateMyEmailPreferences(body:)` | `PUT /{version}/account/me/email-preferences` — `gettingStartedTips?`, `newsAndOffers?`; a field left out keeps its value. Answers the saved choices. |

```dart
await hub.accounts.updateMyEmailPreferences(body: {'newsAndOffers': false});
```

### One user's AI plan

AI plans are given by role in the project's AI plans. To see which plan one
user gets and why, call `getUserAiPlan(userId: 'ct_…')` — on the Hub
(`hub.membership`) or the API (`api.users`):
`GET /{version}/membership/users/{userId}/ai-plan` → `UserAiPlanDto`.

### Bundles and Flex clusters

A Managed Service subscription is one of three bundles (`Starter`, `Growth`,
`Scale`), paid monthly or annually. Each bundle allows a number of enabled
projects. The account's Norbix-managed Atlas clusters are listed and
upgraded on `hub.accounts` too:

| Method | Call |
|--------|------|
| `getManagedServiceBundles()` | `GET /{version}/account/stripe/bundles` — `bundles`, each with `bundle`, `projectCap` and the `monthly` and `annual` prices (`amount` in minor units, lower-case `currency`) |
| `changeManagedServiceBundle(body:)` | `POST /{version}/account/stripe/change-bundle` — `bundle`, `billingPeriod`; refused with `CM-ERRORS-ACCOUNT-023` when the account has more enabled projects than the new bundle allows |
| `getFlexClusters()` | `GET /{version}/account/flex-clusters` — `clusters` (with `databases`, `usage`, `nearLimits`, `nextTierCode`, `topTierCode`), `canCreateNew`, `cannotCreateReason?` (`TrialOneCluster` or `ClusterLimitReached`) |
| `upgradeFlexCluster(flexClusterId:, body:)` | `POST /{version}/account/flex-clusters/{flexClusterId}/upgrade` — `tierCode`: the cluster's `nextTierCode` (one step on FLEX → M10 → M20 → M30 → M40, within the plan: trial FLEX only, Starter up to M20, Growth up to M30, Scale up to M40); the upgrade is queued |
| `createStripeCheckoutSession(body:)` | `POST /{version}/account/stripe/create-checkout-session` — a Managed Service checkout needs `bundle` and `billingPeriod`. `projectCap` is no longer accepted. |

`getAccountStatus()` now also answers `bundle`, `billingPeriod`, `isTrial`,
`renewsOn` and `enabledProjects`.

`getAccountCurrentMonthCosts()` (`GET /{version}/account/costs/current-month`)
answers what the account pays this month in `item`: `period`, `plan`,
`extraUsage?` (`totalCents`, `waived?`, `lines`), `clusters` (each with its
`databases`), `addOns` and `otherRegions`.

```dart
final bundles = await hub.accounts.getManagedServiceBundles();
await hub.accounts.changeManagedServiceBundle(
  body: {'bundle': 'Growth', 'billingPeriod': 'Annual'},
);

final flex = await hub.accounts.getFlexClusters();
await hub.accounts.upgradeFlexCluster(
  flexClusterId: 'fxc_1',
  body: {'tierCode': 'M20'}, // the cluster's nextTierCode
);
```

To put a new managed database on a cluster the account already has, send
`flexClusterId` in the `MongoDbAtlasFlexManaged` database integration
request; to name a new cluster, send `clusterDisplayName`.

### Bundle discount codes

A discount code lowers what a bundle subscription costs, by a percentage or
by a fixed amount, for a number of months or forever:

| Method | Call |
|--------|------|
| `checkBundleDiscount(body:)` | `POST /{version}/account/stripe/discount/check` — `code`, optional `bundle` and `billingPeriod`; answers `discount` (`code`, `percentOff`, `amountOff` in minor units, `currency`, `months` — null means forever — and `endsAt`). Changes nothing. |
| `applyBundleDiscount(body:)` | `POST /{version}/account/stripe/discount` — `code`; puts the code on the running subscription. `CM-ERRORS-PROJECTS-039` when the account has no subscription. |
| `createStripeCheckoutSession(body:)` | an optional `discountCode` puts the code on the new subscription. |

`getAccountStatus()` also answers `discount` while one is running.

A refused code fails with HTTP 400 `CM-ERRORS-ACCOUNT-027`. The reason is in
the error's context: `not_found`, `not_started`, `expired`,
`not_for_bundle`, `monthly_only`, `wrong_billing_period`,
`already_has_discount` or `already_used`.

```dart
try {
  final check = await hub.accounts.checkBundleDiscount(
    body: {'code': 'LAUNCH30', 'bundle': 'Growth', 'billingPeriod': 'Annual'},
  );
  await hub.accounts.applyBundleDiscount(body: {'code': 'LAUNCH30'});
} on NorbixClientError catch (e) {
  if (e.errorCode == 'CM-ERRORS-ACCOUNT-027') {
    final reason = e.errors.first.context['reason']; // e.g. 'already_used'
  }
}
```

### Trial limits

Ask before opening a checkout whether a free Managed Service trial can start
in a region now, and put the owner on a waiting list when it cannot:

| Method | Call |
|--------|------|
| `getTrialAvailability(query:)` | `GET /{version}/account/trial-availability` — optional `region` in the query; answers `limitsOn`, `region`, `trialsOpen`, `waitlistOpen`, `onWaitlist` and `refusal`. |
| `joinTrialWaitlist(body:)` | `POST /{version}/account/trial-waitlist` — optional `region`, `consent` (must be true) and optional `consentVersion`; answers `status` (`added`, `alreadyListed`, `alreadyCustomer`) and `message`. |
| `createStripeCheckoutSession(body:)` | optional `region`, `withoutTrial` and `trialInvite`. |

- `limitsOn` false: this installation has no trial limits; start the trial
  as before.
- `trialsOpen` false: the region's trials are full. Offer to buy now without
  a trial (checkout with `withoutTrial: true`) or, when `waitlistOpen` is
  true, to join the waiting list.
- `onWaitlist`: the owner email is already on the list.
- `refusal`: why this account's trial was refused after checkout
  (`CardAlreadyHadTrial`), or empty.

A trial checkout in a full region fails with `CM-ERRORS-ACCOUNT-040`. When a
slot frees, Norbix emails an invitation link valid for a few days; its token
goes in the checkout's `trialInvite` and starts the trial once even when the
region is full (an expired invitation or someone else's:
`CM-ERRORS-ACCOUNT-042`). `joinTrialWaitlist` never adds an email that
already had a trial or pays; its `message` can be shown as is. It fails with
`CM-ERRORS-ACCOUNT-044` when the list is switched off,
`CM-ERRORS-ACCOUNT-043` for an unknown region, and a validation error when
`consent` is not true.

The website's own intake route (`/account/trial-waitlist/intake`, shared key
header) is server-only and has no method here.

```dart
final availability = await hub.accounts.getTrialAvailability(
  query: {'region': 'nb-eu-germany'},
) as Map<String, dynamic>;
if (availability['trialsOpen'] == false &&
    availability['waitlistOpen'] == true) {
  await hub.accounts.joinTrialWaitlist(body: {
    'region': 'nb-eu-germany',
    'consent': true,
    'consentVersion': '2026-11',
  });
}
```

## Scheduler

`hub.scheduler` runs a task on a cron schedule. **Only `EmailCampaign`
tasks run today**: each run sends an email campaign. The 8 methods:

| Method | Call |
|--------|------|
| `enableScheduler()` | `PUT /{version}/scheduler/enable` — turn the module on |
| `disableScheduler()` | `PUT /{version}/scheduler/disable` — turn the module off |
| `getSchedulerTasks(query:)` | `GET /{version}/scheduler/tasks` — optional `type`, `enabled`, `pageSize`, `startingAfter` in the query |
| `getSchedulerTask(id:)` | `GET /{version}/scheduler/tasks/{id}` |
| `saveSchedulerTask(body:)` | `POST /{version}/scheduler/tasks` — create, or update when `taskId` is set |
| `deleteSchedulerTask(id:)` | `DELETE /{version}/scheduler/tasks/{id}` |
| `enableSchedulerTask(id:)` | `PUT /{version}/scheduler/tasks/{id}/enable` |
| `disableSchedulerTask(id:)` | `PUT /{version}/scheduler/tasks/{id}/disable` |

```dart
final hub = NorbixHub(config: NorbixConfig(baseUrl: 'https://hub.norbix.ai', apiKey: 'k'));

await hub.scheduler.enableScheduler();

// Every Monday at 09:00 UTC, email every project user with template tmpl_1.
final saved = await hub.scheduler.saveSchedulerTask(body: {
  'name': 'Weekly digest',
  'cron': '0 9 * * 1',            // 5 fields, evaluated in UTC
  'initiatorUserId': 'usr_1',     // you, or a project service user
  'isEnabled': true,
  'stopOnError': false,
  'task': {
    'type': 'EmailCampaign',      // the only task type today
    'campaign': {
      'source': 'AllUsers',
      'templateId': 'tmpl_1',
    },
    // 'databaseIntegrationId': '...', // optional
  },
});
// saved == {'id': 'tsk_…', ...}

final tasks = await hub.scheduler.getSchedulerTasks(
  query: {'type': 'EmailCampaign', 'enabled': true},
);
```

Good to know:

- `cron` has exactly 5 fields (minute, hour, day of month, month, day of
  week) and runs in UTC. A 6-field (seconds) expression is refused.
- `initiatorUserId` (`usr_…`) is required: the task runs as this user. It
  must be the caller or a service user of the project.
- `task.type` is the discriminator. `task.campaign` takes the same shape as
  an email campaign (`source` + `templateId` + the source's own fields, for
  example `rolesNames` / `userTags` for `AllUsers`). The typed shape is
  `EmailCampaignSchedulerTaskRequest` in `references/hub.dtos.dart`.
- Module `enableScheduler` / `disableScheduler` send **PUT** since this
  version (they sent GET before; the gateway changed the route).

## Trigger runs and execution identities

A trigger save and a scheduler task save take `executionIdentityId`: an id from
`hub.membership.getExecutionIdentities()`, or nothing for the environment's default
identity. `hub.membership.createExecutionIdentity(body: {...})`
makes one, and `hub.triggers.checkTriggerExecutionIdentity(...)` answers what an identity
lacks for an action without saving. A Code or Marketplace action no longer takes
`runAsUserId`. `hub.triggers.getTriggerRuns(query: {...})`
lists one trigger's runs for 30 days; `getTriggerRun(id: ..., query: {...})`
reads one, and the type is required. Template updates answer `id` and `warnings`.

## Membership e-mail bindings and trigger event values

| Method | What |
|--------|------|
| `membership.getMembershipEmailBindings(query:)` | `GET /{version}/membership/settings/email-bindings` — `setting` (`Welcome`, `Verification`, `PasswordReset`, `Invitation`, `Deactivation`, `LoginAlert`), `templateId?`; every token of the template as `Auto` / `NeedsValue` / `NotAvailable`, with the stored binding and `withoutValueCount` |
| `membership.getMembershipTriggerEventValues()` | `GET /{version}/membership/triggers/event-values` — per trigger event (`when`) the values it carries: `key` (`User.Email`), `owner`, `label`, `resolver` (`New` / `Old`) |

The authorization settings save (`PUT /{version}/membership/authorization`, shapes in
`references/hub.dtos.dart`) takes `welcomeEmailTemplate` with `setting: 'RegistrationTemplate'`
(empty = no welcome e-mail in this environment), `bindings` (`token`, `kind`: `Fixed` / `Field` /
`Empty`, `value`, `translations`) and, with `setting: 'EmailBindings'`, `bindingsEvent`. A save
that leaves a token without a value is refused with `CM-ERRORS-MEMBERSHIP-060`; a binding that is
not understood with `-061`. The settings GET answers `welcomeEmailTriggers` (sign-up triggers that
already e-mail the new user). The e-mail preview (`emailNotifications.getMjml`) takes
`triggerSubjectUserId` / `triggerSubjectBeforeUserId` to fill a membership trigger event's tokens
for those people.

## Code — cloud functions

Norbix does not host code: a trigger's `Code` action, a scheduler
`CodeFunctionalCall` task or a manual call runs a function in **your** cloud
(AWS Lambda, Azure Functions, Google Cloud Functions) through a Code
integration (`hub.code.getCodeIntegrations`, `saveCodeIntegration`,
`testCodeIntegration`, …). `hub.code` covers every Code Hub endpoint (73,
with the 29 workflow routes below); the five cloud-function routes:

| Method | Call |
|--------|------|
| `getCodeFunctions(query:)` | `GET /{version}/code/functions` — `integrationId` (required), `prefix`, `tag` (`key` or `key=value`), paging (`pageSize`, `startingAfter`, `endingBefore`); a live listing from the provider |
| `getCodeFunctionQualifiers(query:)` | `GET /{version}/code/functions/qualifiers` — `integrationId`, `functionId`; the aliases and versions |
| `invokeCodeFunction(body:)` | `POST /{version}/code/functions/invoke` — `functionRef` `{integrationId, functionId, qualifier?}`, `payload?`, `invocationType` (`Sync` / `Async`), `runAsUserId?`, `config?` |
| `getCodeFunctionEventSample(query:)` | `GET /{version}/code/functions/event-sample` — `source` (`database` · `membership` · `files` · `payments` · `ai` · `scheduler` · `manual`, any case), `event?`, `schemaId?`; a sample envelope for a local run |
| `getCodeFunctionRuns(query:)` | `GET /{version}/code/functions/runs` — exactly one of `triggerId` / `taskId`, `limit` (1–50, default 20); the last runs, newest first; each run carries `input` — the scrubbed envelope a Fake-provider run received |

```dart
final hub = NorbixHub(config: NorbixConfig(baseUrl: 'https://hub.norbix.ai', apiKey: 'k'));

final functions = await hub.code.getCodeFunctions(
  query: {'integrationId': 'int_1', 'prefix': 'orders-'},
);
final result = await hub.code.invokeCodeFunction(body: {
  'functionRef': {'integrationId': 'int_1', 'functionId': 'orders-on-update', 'qualifier': 'prod'},
  'payload': {'orderId': '6ac54a59212c29912eaddd81', 'dryRun': true},
  'invocationType': 'Sync',
});
// {statusCode, output, durationMs, requestId?, logs?}
final runs = await hub.code.getCodeFunctionRuns(query: {'triggerId': 'trg_1', 'limit': 5});
```

The function receives one JSON envelope (`CodeFunctionEventDto` in
`references/hub.dtos.dart`): `event`, `source`, `context` (`projectId`,
`environment`, `hubUrl`, `apiUrl`, `runAs.accessToken` — a 15-minute token
for the run-as user) and `data` with one slot per source (`database`,
`user`, `file`, `payment`, `ai`, `task`, `payload`). Every route is asserted
in `test/hub/code_test.dart`.


### Workflow listings (beta)

`code.getMarketplaceListings` takes `kind` in `query`: `Connector` (the default, so a call that
sends nothing sees what it always saw) or `Workflow`. A workflow listing's `workflow.references`
names what to fill. `code.installMarketplaceWorkflow` fills them and saves a new workflow's
**draft**: nothing runs and nothing is published. The env is the client's.

```dart
final workflow = await hub.code.installMarketplaceWorkflow(
  listingViewId: 'ml_workflow_order_thanks_v1',
  body: {
    'references': {
      'orders': 'orders',
      'thanks': 'tmpl_3TKDGIwDEpWXROwKr2PBut',
      'emailIntegration': 'int_1R5izfi0g6MuSGs4VnUMnp',
    },
  },
);
```

A connector listing is `CM-ERRORS-MARKETPLACE-035`; a reference missing or undeclared is
`CM-ERRORS-MARKETPLACE-036`, one error per key.

### Marketplace function runs

Each call of a marketplace function is one run row: an invoke (user, API key,
AI), a trigger run or a scheduler fire. `code.getMarketplaceFunctionRuns`
takes exactly one of `functionId` (every source, newest first, up to 50),
`triggerId` or `taskId`, plus `limit` (1–50, default 20). A row carries
`status` (`ok` / `failed` / `skipped`, null on rows written before the field
existed), `durationMs`, `source`, `event`, `correlationId` and `hasDetails`.

The input, steps and response of a run are written to the project log under
the row's `correlationId`, only while the environment's Norbix Logging is on —
then `hasDetails` is true. Read them with the logs route; its query field is
`targetCorrelationId`:

```dart
final res = await hub.code.getMarketplaceFunctionRuns(
    query: {'functionId': 'func_…', 'limit': 10}) as Map<String, Object?>;
for (final run in (res['runs'] as List? ?? const []).cast<Map<String, Object?>>()) {
  if (run['hasDetails'] != true) continue; // logs were off for this run
  final details = await hub.logs.getLogsByCorrelationId(
      query: {'targetCorrelationId': run['correlationId']});
  // details['items']: marketplace:run:started → marketplace:run:step … → completed | failed | skipped
}
```

### Composio listings and discovery

Composio toolkits (Gmail, HubSpot, Jira, …) are Code Marketplace listings with
`source: Composio` and `sourceRef` (`toolkit`, `version`, `toolsCount`); each
Composio tool is a function you can add. You use your own Composio key.

| Method | Route |
|--------|-------|
| `getMarketplaceCategories()` | `GET /{version}/code/marketplace/categories` — `totalListings` and `categories` (key + count) |
| `discoverMarketplace(query:)` | `GET /{version}/code/marketplace/discover` — exactly one of `category` / `vendor`, plus `pageSize`, `startingAfter`; answers `ready`, `onConnection`, `notConnected`, `hasMore`, `startingAfter` |
| `getMarketplaceListings(query:)` | `sources` filter: `Norbix`, `Mcp`, `Composio` |
| `getMarketplaceListingTools(listingViewId:, query:)` | `GET /{version}/code/marketplace/listings/{ListingViewId}/tools` — a listing's tools before any connection exists; paging: `pageSize`, `startingAfter`, `prefix`; answers `tools`, `total`, `hasMore` |
| `getMarketplaceFunctionCatalog(integrationViewId:, query:)` | paging: `pageSize`, `startingAfter`, `prefix`; answer has `hasMore` |
| `saveMarketplaceIntegration(body:)` | the listing goes in `integration` (`listingViewId`, `config`); a Composio listing also takes top-level `composioApiKey` (write-only, never read back) and `composioIntegrationName`, or an existing Composio Code integration in `integration.config.composioIntegrationId` |

```dart
final cats = await hub.code.getMarketplaceCategories() as Map<String, Object?>;
final found = await hub.code.discoverMarketplace(
    query: {'category': 'email', 'pageSize': 20}) as Map<String, Object?>;
// found['ready']: can be invoked now; found['onConnection']: add a function;
// found['notConnected']: enable the listing first (pass the key once).
await hub.code.saveMarketplaceIntegration(body: {
  'integration': {'listingViewId': 'ml_composio_gmail_v1'},
  'composioApiKey': Platform.environment['COMPOSIO_API_KEY'],
});
```

The Code integration provider `Composio` (`ComposioCodeIntegrationDto`, secret
`apiKey`) is saved with `code.saveCodeIntegration(body:)`. The shapes are in
`references/hub.dtos.dart`.

### Workflows (beta)

Workflows are in beta; bugs may occur. A workflow is a definition of steps
that Norbix runs for you; a run can wait for an approval, an event or a delay.
The shapes (`WorkflowDefinitionDto`, `WorkflowRunDto`, …) are in
`references/hub.dtos.dart`. Every workflow method's doc starts with `Beta:`.

| Method | Route |
|--------|-------|
| `getCodeWorkflows(query:)` | `GET /{version}/code/workflows` — newest first; `isEnabled?`, `search?` (part of the name) + paging |
| `saveCodeWorkflow(body:)` | `PUT /{version}/code/workflows` — `definition` |
| `getCodeWorkflow(id:, query:)` | `GET /{version}/code/workflows/{Id}` — `pinnedVersion?` |
| `deleteCodeWorkflow(id:)` | `DELETE /{version}/code/workflows/{Id}` |
| `enableCodeWorkflow(id:)` | `PUT /{version}/code/workflows/{Id}/enable` |
| `disableCodeWorkflow(id:)` | `PUT /{version}/code/workflows/{Id}/disable` |
| `setCodeWorkflowStartEvent(id:, body:)` | `PUT /{version}/code/workflows/{Id}/start-event` — `start` (`source`, `event`, `schema?`, `condition?`); saves a draft, publishing writes the trigger; a different start is `CM-ERRORS-WORKFLOWS-054` |
| `saveCodeWorkflowCanvas(id:, body:)` | `PUT /{version}/code/workflows/{Id}/canvas` — `canvas` (layout JSON text; no draft, no version) |
| `publishCodeWorkflow(id:)` | `POST /{version}/code/workflows/{Id}/publish` |
| `getCodeWorkflowDraft(id:)` | `GET /{version}/code/workflows/{Id}/draft` |
| `discardCodeWorkflowDraft(id:)` | `DELETE /{version}/code/workflows/{Id}/draft` |
| `getCodeWorkflowVersions(id:)` | `GET /{version}/code/workflows/{Id}/versions` |
| `getCodeWorkflowVersionDiff(id:, query:)` | `GET /{version}/code/workflows/{Id}/versions/diff` — `fromVersion`, `toVersion` |
| `invokeCodeWorkflow(id:, body:)` | `POST /{version}/code/workflows/{Id}/invoke` — `payload?`, `waitSeconds?` (0–30), `runVersion?` |
| `testCodeWorkflow(id:, body:)` | `POST /{version}/code/workflows/{Id}/test` — `source` (`database` / `membership` / `manual`), `event?`, `collection?`, `recordId?`, `userId?`, `edits?`, `payload?`; a real run |
| `getCodeWorkflowRuns(id:, query:)` | `GET /{version}/code/workflows/{Id}/runs` — `status?`, `workflowVersion?`, `from?`, `to?` + paging |
| `resumeCodeWorkflowRunByKey(id:, body:)` | `POST /{version}/code/workflows/{Id}/resume` — `key`, `stepId?`, `decision?`, `payload?` |
| `validateCodeWorkflow(body:)` | `POST /{version}/code/workflows/validate` — `definition` |
| `getCodeWorkflowSchema()` | `GET /{version}/code/workflows/schema` |
| `enableCodeWorkflows()` | `PUT /{version}/code/workflows/enable` — the Workflows switch |
| `disableCodeWorkflows()` | `PUT /{version}/code/workflows/disable` — refused since 2026-11-17 (`CM-ERRORS-WORKFLOWS-045`); deprecated |
| `getCodeWorkflowWaitingRuns(query:)` | `GET /{version}/code/workflows/runs` — `status?`, `waitingKind?`, `assignee?`, `workflowId?`, `key?` + paging |
| `getCodeWorkflowRun(runId:)` | `GET /{version}/code/workflows/runs/{RunId}` |
| `getCodeWorkflowRunLogs(runId:, query:)` | `GET /{version}/code/workflows/runs/{RunId}/logs` — `stepId?`, `level?` + paging |
| `resumeCodeWorkflowRun(runId:, body:)` | `POST /{version}/code/workflows/runs/{RunId}/resume` — `stepId?`, `decision?`, `payload?` |
| `retryCodeWorkflowRunStep(runId:, body:)` | `POST /{version}/code/workflows/runs/{RunId}/retry` — `stepId?` |
| `cancelCodeWorkflowRun(runId:, body:)` | `POST /{version}/code/workflows/runs/{RunId}/cancel` — `reason?` |
| `openCodeWorkflowResumeLink(token:)` | `GET /{version}/code/workflows/resume/{Token}` |
| `useCodeWorkflowResumeLink(token:, body:)` | `POST /{version}/code/workflows/resume/{Token}` |

The start event is the event that starts the workflow. Publishing a version with it writes the
module's trigger, linked to the workflow (`managedByWorkflowId` on the trigger); the trigger
routes cannot change it (`CM-ERRORS-WORKFLOWS-052`). Its condition reads `Old`, `New` and
`Event`, like a trigger's activation code: `return New.status == "review";`.

Data between steps: a step reads what the step before gives as `@Model.Input` (in a condition
or a transform: `Input`) and names the earlier steps it also reads in `uses`.
`validateCodeWorkflow` answers `ports`: what the start hands over, and for each step what comes
in, what it gives and which formats its input-taking fields can take; a connection that carries
another format is refused (`CM-ERRORS-WORKFLOWS-055`). An `ai.invoke` step takes one value as
data beside the prompt: `config.context` (for example `'@Model.Input'`, the record that started
the run — its file fields go as files), `config.contextExclude` (fields that are not sent) and
`config.reask` (0–3: ask again on a wrong JSON answer).

`api.code` (a project user) has four of the workflow routes: `getCodeWorkflowWaitingRuns`,
`resumeCodeWorkflowRun`, `openCodeWorkflowResumeLink` and
`useCodeWorkflowResumeLink`. The resume link's token is its own key: the call
goes out with the client's credential when it has one, and with none (no
error) when it has none.

```dart
final run = await hub.code.invokeCodeWorkflow(
    id: 'wf_1', body: {'payload': {'orderId': 'ord_1'}, 'waitSeconds': 10});
final waiting = await api.code.getCodeWorkflowWaitingRuns(
    query: {'waitingKind': 'approval', 'assignee': 'me'});
await api.code.resumeCodeWorkflowRun(
    runId: 'run_1', body: {'stepId': 'approve', 'decision': 'approved'});
```

Every workflow route is asserted in `test/hub/code_test.dart` and
`test/api/code_test.dart`.

### Calling a Marketplace function from your app

`api.code.invokeMarketplaceFunction` calls an installed Marketplace function
by its `func_…` id (the function's id in this environment) as the signed-in
project user, on the project API host, and answers in the same request:
`InvokeMarketplaceFunctionResponse` — `isSuccess`, `output`,
`vendorRequestId`. The user may call it when one of their roles holds
`marketplace:execute` on the function or on its connection — for example the
connection's "Functions only" package. The team's twin is
`hub.code.invokeMarketplaceFunction`.

A built-in can limit how often one user calls it. Over the limit the call
throws `NorbixRateLimitError`: `status` 429, `code`
`CM-ERRORS-MARKETPLACE-055`, and `retryAfterSeconds` from the `Retry-After`
header. The SDK never resends the POST, so the call is not paid twice.

```dart
try {
  final res = await api.code.invokeMarketplaceFunction(
      functionViewId: 'func_…',
      body: {
        'payload': {'text': 'house', 'target': 'lt'},
      }) as Map<String, Object?>;
  // res['output'] → {translatedText: namas, detectedSourceLanguage: en, sourceLanguage: en, targetLanguage: lt}
} on NorbixRateLimitError catch (e) {
  if (e.code == 'CM-ERRORS-MARKETPLACE-055') {
    // this user's limit: try again in e.retryAfterSeconds seconds
  }
}
```

The route and the 429 are asserted in `test/api/code_test.dart`.

## Repo layout

```
norbix-dart/
├── lib/
│   ├── norbix_api.dart           # API entry point (re-exports core + api client + resources)
│   ├── norbix_hub.dart           # Hub entry point (re-exports core + hub client + resources)
│   └── src/
│       ├── core/                 # handwritten: transport, config, errors
│       ├── api/                  # GENERATED — gitignored
│       └── hub/                  # GENERATED — gitignored
├── test/
│   ├── _fake_driver.dart
│   ├── core/                     # core tests
│   ├── api/                      # API client tests
│   └── hub/                      # Hub client tests
├── tool/
│   └── generate_resources.py     # codegen for resource modules (dev-task, never runs in CI)
├── pubspec.yaml                  # single `norbix` package
└── Makefile                      # gen / lint / test
```

## Development

```bash
dart pub get                      # install deps
make gen                          # regenerate resource modules (dev-only)
make test                         # run all tests
make lint                         # dart analyze
```

CI never runs `make gen`. The generated files under `lib/src/api/` and
`lib/src/hub/` are gitignored. The dev runs the gen script locally and
ships the SDK with the generated artifacts produced from the canonical
route files.

## Versioning

The major version is frozen at **v2** until the public launch.

- A breaking change is released as a **minor** (for example v2.2.0 → v2.3.0), never as a new major.
- Write it as `feat(<scope>): <what>` and add a line `Breaking: <what changed and what callers must do>` in plain words, in the pull-request body and in the commit message.
- Never mark it the conventional-commits way: no `!` in the title (`feat!:`), no BREAKING CHANGE footer. The `PR title` check fails a pull request that does.
- As a safety net, the release config (`.releaserc.json` → `releaseRules`) maps breaking commits to a minor, so one that slips through still does not bump the major.

## Releases

Versioned with Conventional Commits + `semantic-release`:

- `feat:` — minor
- `fix:` — patch
- breaking change — minor until the public launch (see Versioning)

Channels: `main` → stable, `next` → `-rc.*`, `beta` → `-beta.*`.

On a push to `main`, `release.yml` runs analyze + tests, and semantic-release
creates the `vX.Y.Z` tag and GitHub Release. It then starts `publish.yml` on
that tag, which publishes to pub.dev with automated publishing (OIDC) — no
stored credential. `main` is protected, so nothing is committed back:
`pubspec.yaml` and `CHANGELOG.md` are stamped with the version only inside the
publish job. To re-publish a tag, run **Publish to pub.dev** from the Actions
tab with that tag selected.

## End-user AI chat and project AI settings

`api.aiChat` is the end-user AI chat for a signed-in project user: availability,
sessions, entries, feedback, attachments, memory and `startEndUserChatTurn`,
which answers at once with a `turnId`. The answer streams over the gateway's
SSE endpoint on the user's own channel `ai-chat:{projectId}:{authId}`
(events `ai.chat.turn.*`, `ai.chat.session.*`); a subscription to another
user's channel is refused with 403 and
`responseStatus.errorCode = "AiChatChannelRefused"` before the stream starts —
do not retry it. This SDK has no SSE client.

```dart
final turn = await api.aiChat.startEndUserChatTurn(
  body: {'sessionId': sessionId, 'message': 'What can you do?'},
);
```

**Held actions.** A tool that changes something (sends, pays, creates,
deletes) is not run by the assistant: it lands in the chat as an
`action.pending` entry with the tool and its exact arguments, and runs only on
the signed-in user's own decision — never on the model's word.
`decideEndUserChatAction` with `{'decision': 'apply'}` runs it once, as the
user; `{'decision': 'dismiss'}` runs nothing. The answer's `status` is
`applied`, `failed` or `skipped`; a second decision is refused with 409.

```dart
await api.aiChat.decideEndUserChatAction(
  sessionId: sessionId, entryId: entryId, body: {'decision': 'apply'});
```

Project owners configure the assistant on the Hub: `hub.projects`
(`getProjectAiSettings`, `updateProjectAiSettings`, `createProjectAiAssistant`,
`updateProjectAiAssistant`, `deleteProjectAiAssistant`, `getProjectAiUsage`)
and `hub.aiIntegrations` (`getEmbeddingIntegrations`,
`saveEmbeddingIntegration`, `getEmbeddingIntegration`,
`deleteEmbeddingIntegration`, `testEmbeddingIntegration`,
`setLlmIntegrationAsDefault`, and the LLM / MCP integration switches
`enableLlmIntegration`, `disableLlmIntegration`, `deleteLlmIntegration`,
`enableMcpIntegration`, `disableMcpIntegration`, `deleteMcpIntegration`).

## Project settings, public config, MCP endpoint and AI service users

Project settings on `hub.projects`:

| Method | Route |
|--------|-------|
| `updateProjectAdminUrl` | `PATCH /{version}/account/projects/{projectId}/settings/admin-url` |
| `getAdminPortalStructure` | `GET /{version}/account/projects/{projectId}/admin-portal/structure` |
| `assignAdminPortalServiceUser` | `PUT /{version}/account/projects/{projectId}/settings/admin-portal/service-user` |

Public project routes on the API host, `api.publicProjects`. They need no
sign-in and go out **without credentials**, even when the client has a key:

| Method | Route |
|--------|-------|
| `getPublicProjectConfig` | `GET /{version}/public/projects/{ProjectId}/config` |

The developer MCP endpoint and AI service users on `hub.accounts`:

| Method | Route |
|--------|-------|
| `sendMcpMessage` | `POST /{version}/account/mcp` — one JSON-RPC 2.0 message |
| `openMcpStream` | `GET /{version}/account/mcp` — server-to-client SSE stream |
| `endMcpSession` | `DELETE /{version}/account/mcp` — ends the `mcp-session-id` session |
| `createAiServiceUser` | `POST /{version}/account/ai/service-users` |
| `listAiServiceUsers` | `GET /{version}/account/ai/service-users` |
| `rotateAiServiceUserKey` | `POST /{version}/account/ai/service-users/{Id}/keys` |
| `revokeAiServiceUserKey` | `DELETE /{version}/account/ai/service-users/{Id}/keys/{KeyId}` |
| `deleteAiServiceUser` | `DELETE /{version}/account/ai/service-users/{Id}` |

```dart
final init = await hub.accounts.sendMcpMessage(message: {
  'jsonrpc': '2.0', 'id': 1, 'method': 'initialize',
  'params': {'protocolVersion': '2025-11-25', 'capabilities': {}, 'clientInfo': {'name': 'my-app', 'version': '1.0'}},
});
final sessionId = init.sessionId!; // from the Mcp-Session-Id header

final tools = await hub.accounts.sendMcpMessage(
  message: {'jsonrpc': '2.0', 'id': 2, 'method': 'tools/list'},
  sessionId: sessionId,
);
print(tools.json); // {jsonrpc: 2.0, id: 2, result: {tools: [...]}}

await hub.accounts.endMcpSession(sessionId: sessionId);
```

The MCP methods return an `McpResponse` — status, `sessionId`, `json`, and the
raw `body` — because the session id travels in a response header and a
`tools/call` may answer with an SSE stream (`isEventStream`, raw text in
`body`). This SDK has no SSE client, so `openMcpStream` completes only when the
server closes the stream. A service user key (`nbsu_...`) used as the client's
key narrows the MCP tools to that user's scope.
