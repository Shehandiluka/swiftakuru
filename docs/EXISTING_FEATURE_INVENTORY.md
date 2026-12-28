# Existing feature inventory (before platform-v3)

Every item was checked in the code and, where a screen exists, in the simulator crawl from 2026-12-27 (89 screens, `allscreens` branch).
Status meanings:

- **Working**: in code and seen working.
- **Partial**: some of it exists.
- **Missing**: not in the code.

## Keyboard extension

| Feature | Status | Where |
|---|---|---|
| Singlish → Sinhala phonetic typing (composition shown, Sinhala candidates) | Working | Shared/Singlish.swift, Keyboard/KeyboardViewController.swift |
| Wijesekara layout | Working | Keyboard/KeyLayout.swift, `K.wijesekara` |
| Direct Sinhala letter pages (අ 1/3–3/3) | Working | KeyPage .sinhala1–3 |
| English typing, auto-capitalisation, double-space full stop | Working | KeyboardViewController |
| English autocorrect | Working | WordStore.englishSuggestions |
| Sinhala suggestions, completions, next word | Working | WordStore + Resources/si_words.tsv, si_bigrams.tsv |
| Personal learning (4-gram word LM, 5-gram char LM) | Working | Shared/PersonalLM.swift |
| Smart backspace (default off) | Working | `K.smartBackspace` |
| Numbers / symbols pages, number row | Working | |
| Long-press alternatives | Partial | Sinhala hints on keys + shift for aspirated letters; no long-press popup menu |
| Emoji panel with search, emoji suggestions | Working | Keyboard/Panels.swift, Shared/EmojiNames.swift |
| GIF search, Sinhala stickers, ★ recent / favourites | Working | Keyboard/GifPanel.swift (KLIPY via server) |
| Clipboard history: pin, auto-delete days, secrets never saved | Working | Keyboard/ClipboardStore.swift |
| Swift AI panel (fix, rewrite, formal, friendly, shorter, reply, ask, emoji, translate) | Working | Keyboard/Panels.swift AIPanel, Shared/AIClient.swift |
| Translate & Reply panel (copied / selected / typed text, 32 languages) | Working | Keyboard/TranslatePanel.swift |
| Selection bar (cut, copy, paste, AI, translate) | Working | Keyboard/SuggestionBar.swift |
| Private mode | Working | `K.privateMode` |
| Secret Chat from the keyboard | Working | Keyboard/SecretChatPanel.swift |
| Key style (size, gap, font, shape, borders, hints), sound, vibration | Working | SettingsPanel, Studio |
| Themes (17) + photo background | Working | Shared/Theme.swift |
| Seasonal effects (Christmas, Avurudu, Vesak, Poson) | Working | Shared/Seasons.swift (calendar only) |
| Voice typing | Missing | Not possible in a keyboard extension (see IOS_LIMITATIONS) |

## App

| Feature | Status | Where |
|---|---|---|
| 5 tabs: Home, Studio, Smart, Privacy, Account; System/Dark/Light | Working | App/MainTabs.swift |
| Keyboard ON / Full Access status chips, "Type කරලා බලන්න" box, stats | Working | App/HomeView.swift |
| Onboarding / setup guide | Partial | Status chips + "no laptop" guide; no first-run walkthrough |
| Translate & Reply (text, paste, voice file) | Working | TranslateUI/TranslateView.swift |
| Translation history / favourites | Missing | |
| Swift AI settings (server AI free; own Gemini/OpenAI key optional) | Working | SwiftAkuruApp.swift AISettingsView |
| Swift News (Sinhala / English) | Partial | Read only; no search, bookmarks or share |
| Text shortcuts, learned words, keyboard health, dictionary data, updates, about | Working | MoreView |
| Singlish guide | Working | GuideView |
| Sign in with Apple / Google, backup of learned words, delete account | Working | App/AppAccount.swift + server `/v1/app/*` |
| Swift Chat (phone OTP), Secret Chat (PIN / Face ID, HPKE) | Working | App/ChatViews.swift, Shared/Chat/* |
| Clipboard manager in the app | Missing | Keyboard panel only |
| Voice typing | Missing | |
| Language learning | Missing | |
| Subscriptions | Missing | No StoreKit |
| iCloud sync | Missing | Server backup instead |

## Server (Cloudflare Worker, D1 + R2)

| Endpoint group | Status |
|---|---|
| `/v1/app/ai` (Gemini, allow-listed actions, per-install and per-IP daily limits) | Working |
| Translate, reply, voice-note translate, GIF proxy (KLIPY), news | Working |
| Apple / Google auth (RS256 verify, aud check), sessions, backup (R2, 6 MB cap), delete | Working |
| Chat: OTP, key directory, message relay, reports | Working |
