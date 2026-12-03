// GENERATED FILE. Do not edit by hand.
// Regenerate with: dart run tool/generate_resources.dart

import '../../core/resource.dart';
import '../mcp_response.dart';

/// Account profile, team, regions, status, Stripe billing.
class AccountsResource extends Resource {
  AccountsResource(super.transport);

  /// `POST /{version}/account`
  Future<Object?> createAccount(
      {Map<String, Object?>? query,
      Object? body,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/account',
      method: 'POST',
      query: query,
      body: body,
      headers: headers,
      pathParams: null,
    );
  }

  /// `POST /{version}/account/stripe/create-checkout-session`
  ///
  /// Opens a Stripe checkout for a subscription. A Managed Service checkout
  /// needs both `bundle` (`Starter`, `Growth` or `Scale`) and
  /// `billingPeriod` (`Monthly` or `Annual`) in the body. An optional
  /// `discountCode` puts a bundle discount code on the new subscription.
  /// Trial limits: `region` names the region the trial is for,
  /// `withoutTrial: true` buys now without a trial, and `trialInvite` carries
  /// a waiting-list invitation token. A trial checkout in a full region fails
  /// with `CM-ERRORS-ACCOUNT-040` (see [getTrialAvailability]).
  Future<Object?> createStripeCheckoutSession(
      {Map<String, Object?>? query,
      Object? body,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/account/stripe/create-checkout-session',
      method: 'POST',
      query: query,
      body: body,
      headers: headers,
      pathParams: null,
    );
  }

  /// `POST /{version}/account/stripe/discount/check`
  ///
  /// Checks a bundle discount code without using it. Body:
  /// `{'code': 'LAUNCH30'}`, optionally with `bundle` (`Starter`, `Growth`
  /// or `Scale`) and `billingPeriod` (`Monthly` or `Annual`) to check it
  /// for that choice. The response carries `discount`: `code`, `percentOff`,
  /// `amountOff` (minor units), `currency`, `months` (null = forever) and
  /// `endsAt`. A refused code fails with HTTP 400 `CM-ERRORS-ACCOUNT-027`;
  /// the error's `context['reason']` says why (`not_found`, `not_started`,
  /// `expired`, `not_for_bundle`, `monthly_only`, `wrong_billing_period`,
  /// `already_has_discount`, `already_used`). Changes nothing.
  Future<Object?> checkBundleDiscount(
      {Map<String, Object?>? query,
      Object? body,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/account/stripe/discount/check',
      method: 'POST',
      query: query,
      body: body,
      headers: headers,
      pathParams: null,
    );
  }

  /// `POST /{version}/account/stripe/discount`
  ///
  /// Puts a bundle discount code on the account's running subscription.
  /// Body: `{'code': 'LAUNCH30'}`. This changes what the account pays. A
  /// refused code fails with HTTP 400 `CM-ERRORS-ACCOUNT-027` (reason in the
  /// error's `context['reason']`); `CM-ERRORS-PROJECTS-039` when the account
  /// has no subscription.
  Future<Object?> applyBundleDiscount(
      {Map<String, Object?>? query,
      Object? body,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/account/stripe/discount',
      method: 'POST',
      query: query,
      body: body,
      headers: headers,
      pathParams: null,
    );
  }

  /// `GET /{version}/account/trial-availability`
  ///
  /// Asks whether a free Managed Service trial can start in a region now,
  /// before opening a checkout. Query: `{'region': 'nb-eu-germany'}`
  /// (optional). The response carries `limitsOn`, `region`, `trialsOpen`,
  /// `waitlistOpen`, `onWaitlist` and `refusal`:
  /// - `limitsOn` false: this installation has no trial limits; start the
  ///   trial as before.
  /// - `trialsOpen` false: the region's trials are full. Offer to buy now
  ///   without a trial (checkout with `withoutTrial: true`) or, when
  ///   `waitlistOpen` is true, to join the waiting list
  ///   ([joinTrialWaitlist]).
  /// - `onWaitlist`: the owner email is already on the list.
  /// - `refusal`: why this account's trial was refused after checkout
  ///   (`CardAlreadyHadTrial`), or empty.
  ///
  /// A trial checkout in a full region fails with `CM-ERRORS-ACCOUNT-040`.
  /// An invitation token from the waiting list goes in the checkout's
  /// `trialInvite` to start the trial once even when the region is full; an
  /// expired invitation or someone else's fails with `CM-ERRORS-ACCOUNT-042`.
  Future<Object?> getTrialAvailability(
      {Map<String, Object?>? query,
      Object? body,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/account/trial-availability',
      method: 'GET',
      query: query,
      body: body,
      headers: headers,
      pathParams: null,
    );
  }

  /// `POST /{version}/account/trial-waitlist`
  ///
  /// Puts the account owner's email on the trial waiting list for a region.
  /// Body: `{'region': 'nb-eu-germany', 'consent': true,
  /// 'consentVersion': '2026-11'}`. `consent` must be true; `consentVersion`
  /// names the consent text shown. When a slot frees, Norbix emails an
  /// invitation link that is valid for a few days. The response carries
  /// `status` (`added`, `alreadyListed` or `alreadyCustomer` — an email that
  /// already had a trial or pays is never added) and `message`, which can be
  /// shown as is. Errors: `CM-ERRORS-ACCOUNT-044` when the list is switched
  /// off, `CM-ERRORS-ACCOUNT-043` for an unknown region, and a validation
  /// error when `consent` is not true.
  Future<Object?> joinTrialWaitlist(
      {Map<String, Object?>? query,
      Object? body,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/account/trial-waitlist',
      method: 'POST',
      query: query,
      body: body,
      headers: headers,
      pathParams: null,
    );
  }

  /// `GET /{version}/account/stripe/bundles`
  ///
  /// Lists the three Managed Service bundles (`Starter`, `Growth`, `Scale`).
  /// The response carries `bundles`, each with `bundle`, `projectCap` (how
  /// many enabled projects the bundle allows) and the `monthly` and `annual`
  /// prices: `amount` in minor units (cents) and a lower-case `currency`.
  Future<Object?> getManagedServiceBundles(
      {Map<String, Object?>? query, Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/account/stripe/bundles',
      method: 'GET',
      query: query,
      headers: headers,
      pathParams: null,
    );
  }

  /// `POST /{version}/account/stripe/change-bundle`
  ///
  /// Moves the account to another bundle or billing period. Body:
  /// `{'bundle': 'Growth', 'billingPeriod': 'Annual'}` (`bundle` is
  /// `Starter`, `Growth` or `Scale`; `billingPeriod` is `Monthly` or
  /// `Annual`). Refused with `CM-ERRORS-ACCOUNT-023` when the account has
  /// more enabled projects than the new bundle allows.
  Future<Object?> changeManagedServiceBundle(
      {Map<String, Object?>? query,
      Object? body,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/account/stripe/change-bundle',
      method: 'POST',
      query: query,
      body: body,
      headers: headers,
      pathParams: null,
    );
  }

  /// `GET /{version}/account/flex-clusters`
  ///
  /// Lists the account's Norbix-managed Atlas clusters. The response carries
  /// `clusters` (each with `id`, `displayName`, `tierCode` `FLEX` … `M40`,
  /// `nextTierCode` (the next upgrade step, empty when there is none),
  /// `topTierCode` (the plan's highest tier), `status`, its `databases`,
  /// `usage` and `nearLimits`), `canCreateNew`
  /// and, when that is false, `cannotCreateReason` (`TrialOneCluster` or
  /// `ClusterLimitReached`).
  Future<Object?> getFlexClusters(
      {Map<String, Object?>? query, Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/account/flex-clusters',
      method: 'GET',
      query: query,
      headers: headers,
      pathParams: null,
    );
  }

  /// `POST /{version}/account/flex-clusters/{flexClusterId}/upgrade`
  ///
  /// Queues the upgrade of a cluster by one step on the ladder FLEX → M10 →
  /// M20 → M30 → M40, within the plan (trial: FLEX only, Starter: up to M20,
  /// Growth: up to M30, Scale: up to M40). Body: `{'tierCode': <the cluster's
  /// nextTierCode>}`.
  Future<Object?> upgradeFlexCluster(
      {required Object flexClusterId,
      Map<String, Object?>? query,
      Object? body,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/account/flex-clusters/{flexClusterId}/upgrade',
      method: 'POST',
      query: query,
      body: body,
      headers: headers,
      pathParams: <String, Object?>{'flexClusterId': flexClusterId},
    );
  }

  /// `POST /{version}/account/team/member`
  Future<Object?> createTeamMemberFromInvitation(
      {Map<String, Object?>? query,
      Object? body,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/account/team/member',
      method: 'POST',
      query: query,
      body: body,
      headers: headers,
      pathParams: null,
    );
  }

  /// `GET /{version}/account/team/member/{MemberId}`
  ///
  /// One team member (`usr_…`): names, e-mail, phone, account roles and push
  /// devices. Answers `GetTeamMemberResponse` (`result`:
  /// `TeamMemberDetailsDto`).
  Future<Object?> getTeamMember(
      {required Object memberId,
      Map<String, Object?>? query,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/account/team/member/{MemberId}',
      method: 'GET',
      query: query,
      headers: headers,
      pathParams: <String, Object?>{'MemberId': memberId},
    );
  }

  /// `GET /{version}/account/collaborators`
  Future<Object?> getAccountCollaborators(
      {Map<String, Object?>? query, Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/account/collaborators',
      method: 'GET',
      query: query,
      headers: headers,
      pathParams: null,
    );
  }

  /// `GET /{version}/account/profile`
  Future<Object?> getAccountProfile(
      {Map<String, Object?>? query, Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/account/profile',
      method: 'GET',
      query: query,
      headers: headers,
      pathParams: null,
    );
  }

  /// `GET /{version}/account/regions`
  ///
  /// Lists the Norbix regions available to the account. The response carries
  /// `items`, each with `id` (the region code, e.g. "nb-eu-germany") and
  /// optional `continent` and `name`.
  ///
  /// To make requests *target* a given region, set `region` on the client
  /// (`NorbixHub(region: 'nb-eu-germany')` or `client.setRegion(...)`) or per
  /// call (the `region` argument), which sends the `nb-region` header.
  Future<Object?> getAccountRegions(
      {Map<String, Object?>? query,
      Map<String, String>? headers,
      String? region,
      String? language}) {
    return transport.send(
      route: '/{version}/account/regions',
      method: 'GET',
      query: query,
      headers: headers,
      pathParams: null,
      region: region,
      language: language,
    );
  }

  /// `GET /{version}/account/status`
  Future<Object?> getAccountStatus(
      {Map<String, Object?>? query, Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/account/status',
      method: 'GET',
      query: query,
      headers: headers,
      pathParams: null,
    );
  }

  /// `GET /{version}/account/costs/current-month`
  ///
  /// What the account pays this month, in `item` (`CurrentMonthCostsDto`):
  /// `period`, `plan` (bundle, billing period, trial, renewal, projects and
  /// regions), `extraUsage?` (`totalCents`, `waived?`, `lines`), `clusters`
  /// (each with its `databases`), `addOns` and `otherRegions`.
  Future<Object?> getAccountCurrentMonthCosts(
      {Map<String, Object?>? query, Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/account/costs/current-month',
      method: 'GET',
      query: query,
      headers: headers,
      pathParams: null,
    );
  }

  /// `GET /{version}/account/me`
  ///
  /// The signed-in team member's (or owner's) own record — not the
  /// organisation's profile (`getAccountProfile`). The response carries
  /// `item`; `item.generalInfo.phone` is the number "Account users" SMS
  /// campaigns send to.
  Future<Object?> getMyAccountUserProfile(
      {Map<String, Object?>? query, Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/account/me',
      method: 'GET',
      query: query,
      headers: headers,
      pathParams: null,
    );
  }

  /// `GET /{version}/account/me/email-preferences`
  ///
  /// The signed-in person's own e-mail choices, in `item`:
  /// `gettingStartedTips`, `newsAndOffers` and `alwaysSent` (the kinds of
  /// e-mail that are always sent and cannot be turned off).
  Future<Object?> getMyEmailPreferences(
      {Map<String, Object?>? query, Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/account/me/email-preferences',
      method: 'GET',
      query: query,
      headers: headers,
      pathParams: null,
    );
  }

  /// `PUT /{version}/account/me/email-preferences`
  ///
  /// Saves the signed-in person's own e-mail choices. Body:
  /// `{'gettingStartedTips': false, 'newsAndOffers': true}` — both optional;
  /// a field left out keeps its value. Answers the saved choices in `item`,
  /// like [getMyEmailPreferences].
  Future<Object?> updateMyEmailPreferences(
      {Map<String, Object?>? query,
      Object? body,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/account/me/email-preferences',
      method: 'PUT',
      query: query,
      body: body,
      headers: headers,
      pathParams: null,
    );
  }

  /// `POST /{version}/account/stripe/get-portal-url`
  Future<Object?> getStripeBillingPortalUrl(
      {Map<String, Object?>? query,
      Object? body,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/account/stripe/get-portal-url',
      method: 'POST',
      query: query,
      body: body,
      headers: headers,
      pathParams: null,
    );
  }

  /// `POST /{version}/account/payments/stripe/webhook`
  Future<Object?> receiveStripeWebHook(
      {Map<String, Object?>? query,
      Object? body,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/account/payments/stripe/webhook',
      method: 'POST',
      query: query,
      body: body,
      headers: headers,
      pathParams: null,
    );
  }

  /// `GET /{version}/account/verify/resend`
  Future<Object?> resendAccountVerificationToken(
      {Map<String, Object?>? query, Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/account/verify/resend',
      method: 'GET',
      query: query,
      headers: headers,
      pathParams: null,
    );
  }

  /// `POST /{version}/account/team/member/invite`
  Future<Object?> sendInviteToTeamMember(
      {Map<String, Object?>? query,
      Object? body,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/account/team/member/invite',
      method: 'POST',
      query: query,
      body: body,
      headers: headers,
      pathParams: null,
    );
  }

  /// `PUT /{version}/account/profile`
  Future<Object?> updateAccountProfile(
      {Map<String, Object?>? query,
      Object? body,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/account/profile',
      method: 'PUT',
      query: query,
      body: body,
      headers: headers,
      pathParams: null,
    );
  }

  /// `PUT /{version}/account/me/phone`
  ///
  /// Saves or clears the signed-in team member's own phone number. Body:
  /// `{'phone': '+37060000000'}` (E.164: `+`, the country code, then digits);
  /// an empty or missing `phone` clears it. There is no user id: the user is
  /// always the caller. Members without a phone are skipped by "Account
  /// users" SMS campaigns.
  Future<Object?> updateMyAccountUserPhone(
      {Map<String, Object?>? query,
      Object? body,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/account/me/phone',
      method: 'PUT',
      query: query,
      body: body,
      headers: headers,
      pathParams: null,
    );
  }

  /// `GET /{version}/account/verify`
  Future<Object?> verifyAccount(
      {Map<String, Object?>? query, Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/account/verify',
      method: 'GET',
      query: query,
      headers: headers,
      pathParams: null,
    );
  }

  /// `POST /{version}/account/mcp`
  ///
  /// Developer MCP endpoint (Streamable HTTP, MCP revision 2025-11-25): send
  /// one JSON-RPC 2.0 [message] (`initialize`, `tools/list`, `tools/call`,
  /// ...). The `initialize` answer carries the session id in
  /// [McpResponse.sessionId]; pass it as [sessionId] on every later call.
  /// The answer is JSON ([McpResponse.json]) or, for a `tools/call`, an SSE
  /// stream ([McpResponse.body]). [toolsets] filters `tools/list`, e.g.
  /// `ai:campaigns,ai:project-context`. An AI service user key (`nbsu_...`)
  /// as the client's key narrows the tools to that user's scope.
  Future<McpResponse> sendMcpMessage({
    required Map<String, Object?> message,
    String? sessionId,
    String? protocolVersion,
    String? toolsets,
    Map<String, String>? headers,
  }) async {
    return McpResponse(await transport.sendRaw(
      route: '/{version}/account/mcp',
      method: 'POST',
      query: toolsets == null ? null : <String, Object?>{'toolsets': toolsets},
      body: message,
      headers: _mcpHeaders(sessionId, protocolVersion, null, headers),
      accept: 'application/json, text/event-stream',
    ));
  }

  /// `GET /{version}/account/mcp`
  ///
  /// Open the server-to-client SSE stream of the session [sessionId];
  /// [lastEventId] resumes a dropped stream. This SDK has no SSE client: the
  /// future completes only when the server closes the stream, and
  /// [McpResponse.body] holds the raw SSE text.
  Future<McpResponse> openMcpStream({
    required String sessionId,
    String? lastEventId,
    Map<String, String>? headers,
  }) async {
    return McpResponse(await transport.sendRaw(
      route: '/{version}/account/mcp',
      method: 'GET',
      headers: _mcpHeaders(sessionId, null, lastEventId, headers),
      accept: 'text/event-stream',
    ));
  }

  /// `DELETE /{version}/account/mcp`
  ///
  /// End the MCP session [sessionId].
  Future<McpResponse> endMcpSession({
    required String sessionId,
    Map<String, String>? headers,
  }) async {
    return McpResponse(await transport.sendRaw(
      route: '/{version}/account/mcp',
      method: 'DELETE',
      headers: _mcpHeaders(sessionId, null, null, headers),
    ));
  }

  Map<String, String> _mcpHeaders(String? sessionId, String? protocolVersion,
          String? lastEventId, Map<String, String>? extra) =>
      <String, String>{
        if (sessionId != null) 'mcp-session-id': sessionId,
        if (protocolVersion != null) 'mcp-protocol-version': protocolVersion,
        if (lastEventId != null) 'last-event-id': lastEventId,
        ...?extra,
      };

  /// `POST /{version}/account/ai/service-users`
  ///
  /// Create an AI service user (a scoped key for MCP and AI tools). Body: `{'name': '...', 'scope': {...}}`. The answer holds the key once — store it.
  Future<Object?> createAiServiceUser(
      {Map<String, Object?>? query,
      Object? body,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/account/ai/service-users',
      method: 'POST',
      query: query,
      body: body,
      headers: headers,
      pathParams: null,
    );
  }

  /// `GET /{version}/account/ai/service-users`
  ///
  /// List the account's AI service users and their keys (no secrets).
  Future<Object?> listAiServiceUsers(
      {Map<String, Object?>? query,
      Object? body,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/account/ai/service-users',
      method: 'GET',
      query: query,
      body: body,
      headers: headers,
      pathParams: null,
    );
  }

  /// `POST /{version}/account/ai/service-users/{Id}/keys`
  ///
  /// Issue a new key for the service user. Body may carry `{'revokeKeyId': '...'}` to revoke an old key in the same call.
  Future<Object?> rotateAiServiceUserKey(
      {required Object id,
      Map<String, Object?>? query,
      Object? body,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/account/ai/service-users/{Id}/keys',
      method: 'POST',
      query: query,
      body: body,
      headers: headers,
      pathParams: <String, Object?>{'Id': id},
    );
  }

  /// `DELETE /{version}/account/ai/service-users/{Id}/keys/{KeyId}`
  ///
  /// Revoke one key of the service user.
  Future<Object?> revokeAiServiceUserKey(
      {required Object id,
      required Object keyId,
      Map<String, Object?>? query,
      Object? body,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/account/ai/service-users/{Id}/keys/{KeyId}',
      method: 'DELETE',
      query: query,
      body: body,
      headers: headers,
      pathParams: <String, Object?>{'Id': id, 'KeyId': keyId},
    );
  }

  /// `DELETE /{version}/account/ai/service-users/{Id}`
  ///
  /// Delete the service user and all its keys.
  Future<Object?> deleteAiServiceUser(
      {required Object id,
      Map<String, Object?>? query,
      Object? body,
      Map<String, String>? headers}) {
    return transport.send(
      route: '/{version}/account/ai/service-users/{Id}',
      method: 'DELETE',
      query: query,
      body: body,
      headers: headers,
      pathParams: <String, Object?>{'Id': id},
    );
  }
}
