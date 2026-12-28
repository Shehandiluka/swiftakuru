# iOS limitations that shape Swift Akuru

These are Apple platform rules. Swift Akuru does not try to get around any of them; each row says what we do instead.

| Limitation | Effect on a keyboard | What Swift Akuru does |
|---|---|---|
| Keyboard extensions cannot use the microphone | No voice typing button inside the keyboard | Voice typing lives in the app (Apple Speech). The text is handed to the keyboard through the App Group and shown as a one-tap "insert" chip |
| `SFSpeechRecognizer` supports only some locales, and Sinhala is not one of them on current iOS versions | Sinhala dictation is not possible with Apple Speech | The Voice Typing screen lists only the locales `SFSpeechRecognizer.supportedLocales()` reports on that device (English, Hebrew and Tamil where available) and says plainly when Sinhala is missing. Whether a locale also works offline is shown per locale (`supportsOnDeviceRecognition`) |
| Network access from a keyboard needs **Allow Full Access** | AI, translate, GIFs, sounds, App Group writes and clipboard reads need it | Typing, suggestions, learning, themes and emoji work without it. Panels that need it explain why and how to turn it on |
| Secure text fields (passwords) and some apps (banking, etc.) force the system keyboard | Swift Akuru is not shown there | Nothing to do; this protects users. The keyboard also never stores text from fields with `.password`, OTP or credit-card content types |
| A keyboard sees only the text around the cursor (`documentContextBefore/AfterInput`, often only the current sentence or paragraph) | AI / translate of "typed" text may get only part of a long message | The panels also offer **Copied** and **Selected** sources; Selected uses `selectedText` (iOS 16+) |
| A keyboard cannot read other apps' messages | No automatic "reply to the last WhatsApp message" | Reply works only on text the user copies, selects, shares (share extension) or types |
| Pasteboard access shows the system paste banner, and the keyboard reads it only with Full Access | Clipboard history records only what was copied while the keyboard was open and allowed to read it | We never claim full clipboard history. Items marked concealed, transient or one-time code are skipped |
| Keyboard extensions have a tight memory limit (about 60–70 MB in practice) | Large dictionaries or animated themes can crash the keyboard | The dictionary is a compact TSV loaded lazily. Animated (RGB) themes use one Core Animation layer. Keyboard health (MoreView) records memory warnings |
| A keyboard cannot open URLs or other apps through public API | The "open the app" buttons in the keyboard use the responder chain | Kept to a minimum: Settings, Secret Chat, the app |
| No background execution in a keyboard | No sync while the keyboard is closed | Backup and sync run in the app (sign-in, auto backup when the app opens) |
| Sticker sending: iOS has no API for a keyboard to send an image as a sticker | GIFs and stickers are copied, and the user pastes them | The panel copies the image (`UIPasteboard`); "copied, paste it" feedback is shown |
| iCloud (CloudKit) needs an iCloud container on the developer account | Can't be added from CI alone | BLOCKED: needs the owner to create the container in the developer portal. Our server backup works today |
| In-app purchases need products in App Store Connect, agreements and tax / banking | Can't sell Premium yet | BLOCKED: needs the owner's decisions (what is Premium, prices) and the Paid Apps agreement |
| `UITextInputMode.activeInputModes … identifier` is undocumented | Used only to show "Keyboard ON" | Kept (accepted by App Review in 2.1.5); if it breaks, the chip shows "?" instead of a wrong answer |
