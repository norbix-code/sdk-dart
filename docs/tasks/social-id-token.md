# Social sign-in: provider ID token, no OAuth modes
This file: /Users/djovaisas/Projects/norbix/worktrees/norbix-dart/feat/social-id-token/docs/tasks/social-id-token.md (branch feat/social-id-token)

## Goal
Follow the gateway's new social sign-in contract (gateway branch feat/social-portal-native, unreleased): no `mode`, `returnUrl` = the app link, and a native sign-in with a provider ID token.
Not in scope: regenerated DTOs (`oAuthModes` / `nativeClientIds` / `appReturnUrls` come with the typegen step), publishing, running on a device.

## Plan
1. [done] feat(sdk-dart:membership:social): `mode` removed from `socialSignInUrl` and `beginSocialSignIn`; `beginSocialSignIn` takes a required `returnUrl`
2. [done] feat(sdk-dart:membership:social): `users.signInWithIdToken` → POST /v3/membership/auth/social/{provider}/id-token → `SocialSignedIn`; `NorbixNonce.make()` (raw + sha256 hex)
3. [done] test(sdk-dart:membership:social): FakeHttpDriver tests for the id-token call and the nonce; mode tests changed to returnUrl
4. [done] docs(sdk-dart:membership:social): README — Flutter native (sign_in_with_apple, google_sign_in, flutter_facebook_auth), then flutter_web_auth_2 with returnUrl
5. [done] release(sdk-dart): pull request open, not merged (waits for the gateway release) — https://github.com/norbix-code/sdk-dart/pull/91

## Changes
| file (absolute, branch) | what changed | step |
|------|--------------|------|
| /Users/djovaisas/Projects/norbix/worktrees/norbix-dart/feat/social-id-token/lib/src/api/resources/users.dart (feat/social-id-token) | no mode; begin takes returnUrl; signInWithIdToken; shared `_signedIn` | 1, 2 |
| /Users/djovaisas/Projects/norbix/worktrees/norbix-dart/feat/social-id-token/lib/src/core/social.dart (feat/social-id-token) | `NorbixNonce` | 2 |
| /Users/djovaisas/Projects/norbix/worktrees/norbix-dart/feat/social-id-token/test/api/users_social_id_token_test.dart (feat/social-id-token) | new: 9 tests | 3 |
| /Users/djovaisas/Projects/norbix/worktrees/norbix-dart/feat/social-id-token/test/api/users_social_test.dart, users_social_native_test.dart (feat/social-id-token) | mode → returnUrl; blank returnUrl refused | 3 |
| /Users/djovaisas/Projects/norbix/worktrees/norbix-dart/feat/social-id-token/README.md (feat/social-id-token) | social sign-in section rewritten | 4 |

## Findings
- decision(sdk-dart:membership:social): `beginSocialSignIn` makes `returnUrl` required: without it the gateway lands on the Admin Portal, never in the app — done
- chore(sdk-dart): `dart format` on lib/test reformats 9 files nobody touched here (hub membership/triggers, several hub tests) — left out of this branch, open
- Breaking: `mode` parameters removed (released as a minor version until launch).

## Rejected / moved out
- none

## Needs you
- [ ] blocked(sdk-dart:release): merge only after the gateway branch feat/social-portal-native is released — needs you · action: say "merge" when the gateway is live

## Open questions
- none
