# Technical architecture

```
                 ┌────────────── iPhone / iPad ──────────────┐
                 │                                            │
 Swift Akuru app (SwiftUI) ──┐                    ┌── Keyboard extension (UIKit, UIInputViewController)
   App/  TranslateUI/        │   App Group         │     Keyboard/
                             ├── group.store.swiftpaypos.swiftakuru ──┤
 Share extension ────────────┘  • UserDefaults suite (settings, K.*)  │
   Share/  TranslateUI/          • files: words.json (WordStore+LM),  │
                                   clipboard.json, theme photo, …     │
                 │                                            │
                 └────────── Shared/ (compiled into every target) ────┘
                              Singlish, WordStore, PersonalLM, SharedStore, Theme,
                              Translator, AIClient, Chat/* (ChatCrypto, ChatDB, SecureStore…)
                                         │ HTTPS (only on a user action; keyboard needs Full Access)
                                         ▼
                 Cloudflare Worker `swiftakuru-chat` (repo swift-websites, chat.swiftlk.com/src/app.js)
                   D1 (accounts, sessions, chat, usage_counters) · R2 (backups, media) · Gemini · KLIPY
```

## Typing pipeline (keyboard)

1. Key tap → `KeyboardViewController.typeChar`.
2. Singlish mode keeps a Latin **composition**.
3. `Singlish.convert` (longest match, 3 → 1 chars, vowels / consonants / specials tables) turns it into Sinhala, shown as marked text.
4. `WordStore.sinhalaSuggestions(roman:context:)` merges three sources:
   - the base dictionary (`si_words.tsv`, ~ frequency ranked)
   - the user's learned words
   - the PersonalLM context score (interpolated Kneser-Ney, 4-gram)
5. Space or a tap on a candidate commits the word. `learn(...)` updates the counts, and saves are debounced to the App Group file.
6. English mode: `englishSuggestions` gives completions plus a correction (edit distance + char LM). `nextWords` predicts the next word after a commit.

## AI / translate

- `AIClient.run(action, text)`:
  1. POSTs `/v1/app/ai {action, text}`; the server picks the prompt (allow-list) and calls Gemini.
  2. If the server fails and the user saved their own key (Keychain / App Group), it calls Gemini or OpenAI directly with the client prompt.
- `Translator`:
  - `/v1/app/translate`, `/reply`, `/voice`.
  - 32 languages (`Translator.all`).
  - Language detection is done by the model (returned as `code`).
- Server limits per install id **and** per IP (`guard`): `LIMITS = {trReq 200, ai 60, gifs 300, voice 25 …}` per day, plus a monthly character cap.

## Chat

- Phone OTP → session.
- Identity: an X25519 key in the Keychain.
- Messages: HPKE Auth mode (CryptoKit, iOS 17+), with AAD that binds the id, conversation, sender, recipient and time.
- Local DB: `ChatDB` (SQLite). App lock: `SecretPIN` (salted hash, lockout) or Face ID.

## Storage map

| Data | Where | Leaves the device? |
|---|---|---|
| Settings | App Group UserDefaults | No |
| Learned words, LM | App Group `words.json` | Only as an opt-in backup after sign-in |
| Clipboard history | App Group `clipboard.json` | No |
| Own AI key, chat keys, session tokens | Keychain (SecureStore) | No |
| Chat messages | Local SQLite; relay holds ciphertext until delivered | Ciphertext only |

## platform-v3 additions (see IMPLEMENTATION_PLAN)

- `Shared/AIClient.swift`: more actions, with a fallback to `ask` when an older server rejects a new action.
- `Shared/TranslationHistory.swift`: local history and favourites in the App Group.
- `Shared/VoiceInbox.swift`: hand-off of dictated text from the app to the keyboard.
- `App/VoiceTypingView.swift`: SFSpeechRecognizer, only for locales the device reports.
- `App/ClipboardManagerView.swift`: search, pin and delete over the keyboard's `clipboard.json`.
- `App/OnboardingView.swift`: first-run setup and Full Access explanation.
