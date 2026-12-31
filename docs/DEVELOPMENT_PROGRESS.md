# Development progress: platform-v3

Status words:

- **COMPLETED**: implemented, built in CI and tested (unit tests and/or a simulator screenshot).
- **PARTIAL**: works, but part of the brief is still missing.
- **BLOCKED**: needs something only the owner can provide.
- **NOT IMPLEMENTED**: not built yet.

Last update: 2026-12-28.

| Brief § | Feature | Status | Evidence / what's left |
|---|---|---|---|
| 2 | Audit + 7 documents | COMPLETED | docs/*.md |
| 3 | Singlish, Wijesekara, English, mixed typing, suggestions, next word, personal dictionary, numbers/symbols, emoji | COMPLETED (existing) | SinglishTests (38 cases on the real engine), LearningTests, PersonalLMTests; screens 70–79 of the crawl |
| 3 | Automatic spelling correction | PARTIAL | English autocorrect only; Sinhala relies on suggestions + learning |
| 3 | Long-press alternatives | PARTIAL | Key hints + Shift for aspirated letters; no long-press popup |
| 4 | Swift AI 2.0 (fix, improve, rewrite, shorter, expand, summary, formal, professional, friendly, casual, emoji, translate, 6 reply styles, caption, email, message, ask) | COMPLETED in app; server actions BLOCKED on deploy | AIActionTests. Until the server patch is deployed, new actions go through `ask` (real AI, 120-word server cap) |
| 4 | Keys never in the app, rate limits, loading/error states, no fake results | COMPLETED (existing) | SECURITY_REVIEW |
| 5 | Personalised prediction, user controls | COMPLETED (existing) | Privacy tab toggles, PersonalLM tests |
| 6 | Voice typing | PARTIAL by design | App screen: Apple Speech (live, device-reported locales, on-device where supported) + Swift Akuru server (Sinhala). Screen and language menu checked in the simulator (crawl 007, 008, 034). 🎤 hand-off button in the keyboard: logic unit-tested (VoiceInboxTests), but it **can't be checked in the simulator** (there the App Group isn't shared between app and keyboard); needs a check on a real iPhone with Full Access. A keyboard can't use the mic (IOS_LIMITATIONS) |
| 7 | Translate 2.0: 32 languages, detection, copy, history, favourites | COMPLETED | TranslationHistoryTests |
| 7 | Offline translation | NOT IMPLEMENTED | Apple Translation has no Sinhala; see plan |
| 8 | AI reply assistant (tones, Sinhala/English) | COMPLETED | 6 reply actions, list UI in the keyboard |
| 9 | Studio: themes, photo background, key shape/borders/size/gap/font, sound, haptics, light/dark | COMPLETED (existing) | |
| 9 | Custom colours / save custom themes / key-press animations | NOT IMPLEMENTED | Needs a design pass |
| 10 | GIF search, Sinhala stickers, favourites, recent | COMPLETED (existing) | |
| 10 | Animated Sinhala sticker packs / custom collections | NOT IMPLEMENTED | Needs original artwork |
| 11 | Clipboard 2.0: history, pin, search, delete, snippets (Text shortcuts) | COMPLETED | Clipboard manager screen + keyboard reload fix; ClipboardFileTests |
| 11 | Categories | NOT IMPLEMENTED | |
| 12 | Privacy & security (Keychain, data deletion, private mode, minimisation) | COMPLETED (existing) + fixes | Privacy manifest (PrivacyManifestTests), honest chat wording |
| 13 | Personal dictionary backup | COMPLETED (existing, server backup) | |
| 13 | iCloud / CloudKit sync | BLOCKED | Needs an iCloud container |
| 14 | Language learning | NOT IMPLEMENTED | Needs licensed vocabulary data |
| 15 | Swift Chat / Secret Chat | COMPLETED (existing) | Wording no longer implies an audit that hasn't happened |
| 16 | Swift News: Sinhala/English, search, bookmarks, share | COMPLETED | Categories need server support |
| 17 | Sign in / out / delete account | COMPLETED (existing) | |
| 17 | Subscriptions (StoreKit 2) | BLOCKED | Needs owner decisions + Paid Apps agreement |
| 18 | Onboarding + keyboard setup guide with an honest Full Access explanation | COMPLETED | OnboardingView; Account → Setup guide |
| 19 | Keyboard engineering (UIInputViewController, proxy, App Group, memory) | COMPLETED (existing) | |
| 20 | Backend: authorisation, rate limits, validation | COMPLETED (existing); S1 fix BLOCKED on deploy | server/ai-actions-v2.patch |
| 20 | Sign in with Apple token revocation | BLOCKED | Needs a SIWA key |
| 21 | Tests + CI | COMPLETED | ci.yml on every branch push |
| 22 | App Store prep | COMPLETED (live app); 2.2.0 waits for 2.1.6 approval | |

## Log

- **2026-12-28.**
  - CI green: 64 tests, 0 failures; app + keyboard + share build OK.
  - Simulator crawl of the new screens: voice typing, translate history, news save/share, clipboard manager, setup guide pages 1–4, AI panel with the new actions.
  - Audit and docs.
  - `ci.yml`; the baseline run was green (39 tests).
  - Implementation commit with AI 2.0, translation history, voice typing, clipboard manager, news, onboarding, manifest and honesty fixes, plus new tests.
