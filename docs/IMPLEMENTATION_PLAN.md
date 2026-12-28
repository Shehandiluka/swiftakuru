# Implementation plan: platform-v3

Principles:

- Keep everything that works.
- Do nothing fake.
- Every change builds and passes CI.
- `main` is untouched until 2.1.6 clears App Review and the owner approves.

## Phase 1: this branch (in progress)

| # | Work | Files | Done when |
|---|---|---|---|
| 1 | Branch CI (tests + simulator build) | .github/workflows/ci.yml | green on push |
| 2 | Compliance and honesty fixes (A1–A3) | Shared/Resources/PrivacyInfo.xcprivacy, App/HomeView.swift, App/ChatViews.swift | CI green, screens checked |
| 3 | Swift AI 2.0 actions: improve, expand, casual, summarize, caption, email, message, and tone replies (friendly / professional / short / detailed / formal) | Shared/AIClient.swift, Keyboard/Panels.swift, server patch | unit tests for prompts and fallback; real result in the simulator |
| 4 | Old-server fallback: a new action that gets `bad_request` is retried as `ask` with the same instruction (still a real AI result) | Shared/AIClient.swift | unit test |
| 5 | Translate 2.0: local history (last 100) + favourites + clear | Shared/TranslationHistory.swift, TranslateUI/TranslateView.swift | unit tests |
| 6 | Voice typing in the app (Apple Speech, device-reported locales only), plus a hand-off chip in the keyboard | App/VoiceTypingView.swift, Shared/VoiceInbox.swift, Keyboard/* | build + unit test for the inbox |
| 7 | Clipboard manager in the app (search, pin, delete, clear) over the keyboard's store | App/ClipboardManagerView.swift, Shared/ClipboardFile.swift | unit tests |
| 8 | First-run onboarding / setup guide, with an honest Full Access explanation | App/OnboardingView.swift | screenshot |
| 9 | Swift News search + bookmarks (local) | App/MainTabs.swift NewsView | screenshot |
| 10 | Engine tests: Singlish conversion table, prediction learning | Tests/SinglishTests.swift, Tests/PredictionTests.swift | CI green |

## Phase 2: needs the owner (BLOCKED until then)

| Work | What is needed |
|---|---|
| Deploy server patch (AI 2.0 actions, S1 fix) | Owner approval to deploy `swiftakuru-chat` |
| Premium / StoreKit 2 | Decide what is Premium, prices, Paid Apps agreement + tax/banking in ASC, then products in ASC |
| iCloud sync of learned words (CloudKit) | iCloud container on the developer account |
| Sign in with Apple token revocation (S2) | "Sign in with Apple" key (.p8) from the developer portal, stored as a Worker secret |
| Ship 2.2.0 | 2.1.6 approved first; owner OK to merge and upload |

## Phase 3: later (NOT IMPLEMENTED yet, with reasons)

| Work | Why not now |
|---|---|
| Language learning (daily words, meanings, exercises) | Needs a licensed Sinhala–English vocabulary with meanings and example sentences; we must not invent dictionary content |
| Long-press popup alternatives on every key | Sizeable keyboard UI work; Shift + key hints cover aspirated letters today |
| Custom theme designer (colours per key, save themes) | Studio has presets + photo background; the designer needs design work first |
| Translation offline (Apple Translation framework, iOS 17.4+/18) | `TranslationSession` must be shown from SwiftUI with downloaded language packs; Sinhala is not among Apple's languages |
| Animated Sinhala sticker packs | Needs original artwork and licensing |
| News categories | Needs the news feed to carry categories (server) |
