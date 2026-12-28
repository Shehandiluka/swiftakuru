# Security review

Method: entry points and trust boundaries were mapped first, then each data flow was traced from untrusted input to sink, following the VibeSec checklist.

Scope:

- iOS app, keyboard and share extension.
- The Worker routes the app uses (`swift-websites/chat.swiftlk.com/src/app.js`).

Only verified findings are listed. Each has a location, why it matters, and the fix.

## Trust boundaries

1. **Keyboard ↔ host app.** The host can see only the text the keyboard inserts. The keyboard reads `documentContext*`, `selectedText` and (with Full Access) the pasteboard.
2. **App / keyboard ↔ server.** HTTPS to `swiftakuru-chat.shehandsandeep.workers.dev`.
   - Anonymous calls carry a random install id.
   - Account calls carry a bearer session token (Keychain). The server stores only `sha256(token)`.
3. **Server ↔ third parties.** Gemini, KLIPY and Google OAuth; keys are Worker secrets only.

## Verified good

- **No secrets in the app.** The Gemini, KLIPY and Google client secret live in Worker env / D1 config. The user's optional own AI key is stored in the Keychain.
- **Sensitive input is not learned.** Secure fields, password / OTP / card / e-mail / phone content types and number pads are excluded (`KeyboardViewController.swift:786-795`).
- **Clipboard history skips secrets.** It skips concealed / transient / password-manager items, 4–8 digit OTPs and card numbers (`ClipboardStore.isSensitive`).
- **Rate limiting.**
  - AI, translate, voice and GIF calls are limited per install **and** per IP (`guard`, app.js:121), with a monthly character cap.
  - OTP and backup endpoints have their own `limit` keys.
- **Sign-in.**
  - Google uses Authorization Code + PKCE + state and checks aud / iss / exp. Accounts are keyed by provider + `sub`, never linked by e-mail.
  - Apple: the RS256 signature is checked against Apple's JWKS, with an explicit `alg` check and aud = bundle id.
- **Account deletion** removes sessions, the backup object and the account row in one batch.
- **Chat crypto** uses only CryptoKit (HPKE X25519 / HKDF / ChaCha20-Poly1305) with an honest limits note (`ChatCrypto.swift:13-15`). Tests cover tamper, replay, wrong key and impersonation (`Tests/SecretChatTests.swift`).
- **The Secret PIN** is stored as a salted hash with escalating lockout (tests: `testStoredAsHashNotPlaintext`, `testBruteForceLockout`).

## Findings

| # | Severity | Where | Issue | Exploit / impact | Fix | Status |
|---|---|---|---|---|---|---|
| S1 | Low | app.js `aiRoute` (`AI_ACTIONS[b.action]`) | The allow-list lookup accepts prototype keys (`constructor`, `toString`, `__proto__`). | `{"action":"constructor","text":"x"}` passes the check, and `make(text)` returns a String object that is sent to Gemini. There is no data exposure, but the allow-list is not doing its job. | `Object.hasOwn(AI_ACTIONS, b.action)` | Fixed in server patch `server/ai-actions-v2.patch`; **deploy needs owner approval** |
| S2 | Medium (App Review) | Account deletion with Sign in with Apple | Apple asks apps that offer Sign in with Apple to **revoke** the user's Apple tokens when the account is deleted (`/auth/revoke`). We never exchange the authorization code, so we hold no Apple refresh token to revoke. | The rule may be enforced during review. | Server: exchange `authorizationCode` at sign-in using a Sign in with Apple private key, keep the refresh token encrypted, and call `/auth/revoke` on delete. | BLOCKED: needs a "Sign in with Apple" key (.p8) created by the owner in the developer portal |
| S3 | Low (compliance) | `PrivacyInfo.xcprivacy` | No File Timestamp reason, although `WordStore` reads modification dates. `NSPrivacyCollectedDataTypes` is empty but the App Store label lists data types. | Apple sends an ITMS-91053 warning; the manifest does not match the label. | Add `NSPrivacyAccessedAPICategoryFileTimestamp` with reason `C617.1`, and list the collected types to match the label. | Fixed on platform-v3 |
| S4 | Info | Chat wording | The UI says "end-to-end encrypted". The construction is sound but unaudited and has no post-compromise security. | Over-claim. | The wording now says it is encrypted on the device with Apple CryptoKit and not yet independently audited. | Fixed on platform-v3 |

## Not findings (checked)

- **CORS `*`.** Auth uses bearer headers, not cookies, so a cross-site request carries no credentials.
- **Install-id rotation to dodge limits.** It is bounded by the per-IP cap (`ipFactor` 3×).

## Rules for new code on platform-v3

- New server actions go through the same `guard`, and inputs are capped at 3000 chars.
- No new keys in the app.
- Voice typing runs on-device when the locale supports it (`requiresOnDeviceRecognition` when available). Otherwise Apple's speech service is used, and the screen says so.
- Translation history stays local in the App Group and can be cleared. It is never sent anywhere.
