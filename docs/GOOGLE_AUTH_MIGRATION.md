# V18 Google-only authentication decision

Owner override, 2026-12-09. Supersedes earlier phone/email/OTP acceptance requirements.

## Product

- One **Continue with Google** action for new and returning users.
- Trainer applications use the same Google identity in **Connect → Profile → Request trainer review**. Approval remains server-controlled.
- No public phone/SMS, email/OTP, country selector, passwords or separate registration. No generic Clerk authentication component that could expose those methods.
- Inter, graphite and warm peach; legal links, provider-unavailable recovery, callback failure/retry and cancel/start-over remain.
- Apple implementation is retained behind `YOUCAN_ENABLE_APPLE_SIGN_IN`, false by default, plus the Clerk provider setting. Enable only for an owner-approved App Store release. No paid provider was enabled.

## Existing account preservation — required before Clerk disablement

Use **Application A only**, `app_3N8Hppv2IGKejPdvGTo05Vi3fo9`, development instance `ins_3N8Hpt8jY8P1vOO9IFzoiR6dbvL`.

1. Inventory existing accounts privately: original Clerk ID, verified identifiers, connected Google identities, trainer approval and relationship counts. Do not commit the inventory or tokens.
2. Verify Clerk's account-linking policy with an existing verified-email account and a Google identity using that verified email. Confirm that Google returns the **original ID**, not a duplicate; confirm the same Connect records and trainer role.
3. For phone-only, different-email or otherwise unlinked users, retain the existing Clerk recovery method until the owner has arranged authenticated account linking. Link Google while authenticated to the original account using Clerk's supported account-connection flow. Never merge users or copy roles based only on a client-supplied email.
4. Confirm every affected account has a working Google identity or an explicitly retained recovery path. Only then disable legacy sign-in/sign-up strategies in Clerk.
5. Remove required phone, password, username and unnecessary registration fields. Keep Google-provided verified identity; do not bypass Clerk verification or MFA already protecting an account.
6. Re-test new and existing Google users after the configuration change. Keep a private rollback record of provider settings. Never delete/recreate users or change their IDs.

**Current status:** public UI simplified; remote Clerk settings and account migration **not yet verified or changed by this implementation**. Disabling existing methods without these checks would strand users and is prohibited by the owner requirement.

**Account-linking audit (2026-12-09, authorized dev instance only, sanitized):** the instance has five users - four email test accounts and one phone-only account. The phone-only account has a phone identity only: no email address, no social account and no password. No Google identity exists in the instance yet. Consequently a Google sign-in would not match the phone-only user automatically (Clerk matches by identifier; there is no email on record). Migration options, in order of safety: (1) the user adds the same email to the existing account and then signs in with Google; (2) the owner links identities from the Clerk dashboard; (3) no action, and the user keeps using a legacy method. Do not disable legacy methods until the chosen path is executed and the original user ID, data and roles are verified intact. No production-instance users are reachable from this checkout, so production migration remains unverified.

## Callback/session implementation

- `OAuthCallbacks` separates received, queued, processing, consumed, failed, retryable, cancelled and logout-invalidated states. Queued callbacks run after auth initialization. Exchanges are serialized.
- Logout invalidates synchronously, waits for an already-sent exchange, then signs out; late callbacks cannot activate the dashboard.
- The SDK parser's unconditional `true` is not treated as success. Validate callback origin/nonce and pending OAuth attempt; observe SDK error events; reconcile only the session created by that attempt.
- The SDK client-refresh timer stays disabled. Token polling stays on; `SessionValidity` handles session deadlines and definitive token rejection without treating an outage or an old session's response as current-session revocation.
- App callback diagnostics contain state names, never callback URLs, nonces, identities or tokens. Do not publish raw provider/network traces.

## Mandatory live acceptance (each on localhost and iOS)

All rows below are **UNVERIFIED for real Google authentication** until evidence is recorded. Prior email OTP evidence does not satisfy them.

| Journey | Required result |
| --- | --- |
| New Google account | Single Google action → account/session → dashboard; no extra phone/password/registration |
| Existing Google account | Original Clerk ID and existing records/roles preserved |
| Existing legacy account linking | Original ID, trainer approval and relationships survive Google connection |
| Return from external browser | One callback exchange, active session, stable dashboard |
| Refresh / app restart | Same identity restored; no welcome loop |
| Logout + delayed callback | Welcome stays signed out |
| Account switching | New identity; previous account's local/private data remains inaccessible |
| Connect | Shared root session; no repeated sign-in |
| Provider cancellation/outage | Clear recovery; no false success or silent bounce |
| Trainer onboarding | Same Google identity; application does not grant approval |

Web uses `http://localhost:8650` serving compiled Flutter output. The Clerk JS adapter is implemented and the Google handshake from localhost is runtime-verified (welcome renders with no console errors; the Google action reaches Google's OAuth consent for the instance's client). Completion of the return journey, reload persistence, logout, account switching and Connect reuse still require the owner's Google account selection. Do not manually forge development cookies or weaken security.
