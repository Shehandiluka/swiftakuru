import UIKit
import AudioToolbox

final class KeyboardViewController: UIInputViewController {
    let store = SharedStore.shared
    var theme = KBTheme.named("swift")

    let bgImage = UIImageView()
    let gradient = CAGradientLayer()
    let bar = SuggestionBar()
    let keys = KeyboardView()
    let panelHost = UIView()
    private var heightC: NSLayoutConstraint?
    var panel: UIView?

    var page: KeyPage = .letters
    var shift = 0                       // 0 off, 1 once, 2 caps lock
    var composing = ""                  // roman letters of the Singlish word being typed
    var composedShown = ""              // Sinhala currently shown as marked text
    private var compositionSuspect = false

    private static func endsWith(_ text: String, _ tail: String) -> Bool {
        let a = Array(text.unicodeScalars), b = Array(tail.unicodeScalars)
        return a.count >= b.count && Array(a.suffix(b.count)) == b
    }

    /// The word being typed is still right before the cursor? If the user tapped elsewhere / the box was cleared, start a new word.
    private func verifyComposition() {
        guard compositionSuspect else { return }
        compositionSuspect = false
        guard !composing.isEmpty, !composedShown.isEmpty else { return }
        let ctx = input.documentContextBeforeInput
        let moved: Bool
        if !input.hasText { moved = true }
        else if let c = ctx, !c.isEmpty { moved = !Self.endsWith(c, composedShown) }
        else { moved = false }   // this app doesn't tell us the text — trust our own record
        if moved { composing = ""; composedShown = ""; bestFor = nil; refreshBar() }
    }
    var previousWord: String?
    private var lastSpaceTime: Date?
    private var autocorrected: (original: String, replacement: String)?
    private var deleteTimer: Timer?
    private var deleteCount = 0
    private var lastShiftTap = Date.distantPast
    private var lastDocumentId: UUID?
    private lazy var haptic = UIImpactFeedbackGenerator(style: .light)

    static let barHeight: CGFloat = 44
    var pendingUpdate: AppUpdate?

    // MARK: Secret Chat state
    /// While writing a Secret Chat reply the keys type into this buffer, never into the host app.
    var draft: ChatDraftProxy?
    /// The text proxy every typing path uses: the host app's field, or the Secret Chat draft.
    var input: UITextDocumentProxy { draft ?? textDocumentProxy }
    private var composeStrip: SecretComposeStrip?
    private var draftConversation: String?
    /// Translate & Reply: the reply typed in the strip is translated into this language before it goes into the chat.
    private var translateTarget: Translator.Language?
    private var translateContext = ""
    private var unlockedSecret: (id: String, at: Date)?
    private var barTopC: NSLayoutConstraint!
    static let composeHeight: CGFloat = 44

    /// Singlish is turned off automatically for e-mail / URL fields
    /// Sinhala typed with the Wijesekara layout (instead of Singlish)
    var wijesekara: Bool {
        guard store.layout == "singlish", store[bool: SharedStore.K.wijesekara] else { return false }
        let kt = input.keyboardType ?? .default
        return !(kt == .URL || kt == .emailAddress)
    }
    /// set when ෙ (kombuva) was just typed: the next consonant goes in front of it, like writing on paper
    private var kombuPending = false
    /// the last Singlish word space finished, so one backspace can bring it back for editing (undo)
    private var lastCommit: (roman: String, word: String, taught: Bool)?
    /// don't use the taught word for this spelling (after the user undid it)
    private var suppressTaught: String?

    var singlish: Bool {
        guard store.layout == "singlish", !store[bool: SharedStore.K.wijesekara] else { return false }
        let kt = input.keyboardType ?? .default
        return !(kt == .URL || kt == .emailAddress)
    }
    var live: Bool { store[bool: SharedStore.K.livePreview] }
    /// Every page (letters, numbers, අ pages, emoji, AI…) uses exactly this height, so the keyboard never jumps.
    var keyArea: CGFloat {
        let screen = UIScreen.main.bounds.size
        let landscape = screen.width > screen.height
        let h = CGFloat(store.keyHeight) * (landscape ? 0.76 : 1)
        return h * CGFloat(store[bool: SharedStore.K.numberRow] ? 5 : 4)
    }

    override func viewWillTransition(to size: CGSize, with coordinator: UIViewControllerTransitionCoordinator) {
        super.viewWillTransition(to: size, with: coordinator)
        coordinator.animate(alongsideTransition: nil) { [weak self] _ in self?.applySettings() }
    }

    // MARK: lifecycle
    private static var crashCatcherOn = false
    private var laidOut = false

    override func viewDidLoad() {
        if !Self.crashCatcherOn { Self.crashCatcherOn = true; KBDiag.installCrashCatcher() }
        KBDiag.mark("load")
        super.viewDidLoad()
        view.clipsToBounds = false
        gradient.startPoint = CGPoint(x: 0, y: 0); gradient.endPoint = CGPoint(x: 1, y: 1)
        view.layer.insertSublayer(gradient, at: 0)
        bgImage.contentMode = .scaleAspectFill
        bgImage.clipsToBounds = true
        for v in [bgImage, bar, keys, panelHost] as [UIView] { v.translatesAutoresizingMaskIntoConstraints = false; view.addSubview(v) }
        keys.overlay = view
        keys.onKey = { [weak self] s, e in self?.handle(s, e) }
        // smart touch: a tap between two letters goes to the one you are more likely to want next
        keys.nextLetterProbability = { [weak self] letter in
            guard let self = self, self.page == .letters, self.store[bool: SharedStore.K.smartTouch] else { return nil }
            return WordStore.shared.pNextChar(letter, prefix: self.letterPrefix)
        }
        bar.onPick = { [weak self] s in self?.pickSuggestion(s) }
        bar.onTool = { [weak self] t in self?.tool(t) }
        barTopC = bar.topAnchor.constraint(equalTo: view.topAnchor)
        NSLayoutConstraint.activate([
            bgImage.leadingAnchor.constraint(equalTo: view.leadingAnchor), bgImage.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bgImage.topAnchor.constraint(equalTo: view.topAnchor), bgImage.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            bar.leadingAnchor.constraint(equalTo: view.leadingAnchor), bar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            barTopC, bar.heightAnchor.constraint(equalToConstant: Self.barHeight),
            keys.leadingAnchor.constraint(equalTo: view.leadingAnchor), keys.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            keys.topAnchor.constraint(equalTo: bar.bottomAnchor),
            keys.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -3),
            panelHost.leadingAnchor.constraint(equalTo: view.leadingAnchor), panelHost.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            panelHost.topAnchor.constraint(equalTo: bar.bottomAnchor), panelHost.bottomAnchor.constraint(equalTo: keys.bottomAnchor),
        ])
        panelHost.isHidden = true
        applySettings()
        // Give iOS the keyboard height right away (not only when it appears): a missing height at first layout
        // is a known cause of third-party keyboards showing up blank.
        (inputView as? UIInputView)?.allowsSelfSizing = true
        ensureHeight()
        KBDiag.mark("loaded")
    }

    override func didReceiveMemoryWarning() {
        super.didReceiveMemoryWarning()
        KBDiag.memoryWarning()
        // give memory back so iOS does not close the keyboard
        if panel is EmojiPanel || panel is GifPanel || panel is TranslatePanel { closePanel() }
        bar.lastEmoji = []
    }

    /// iOS ignores a height constraint added before the keyboard is on screen (it then squeezes it to ~216 pt),
    /// so it is (re)applied here and in viewDidAppear.
    private func ensureHeight() {
        let want = Self.barHeight + keyArea + 3 + (draft != nil ? Self.composeHeight : 0)
        if heightC == nil {
            let h = view.heightAnchor.constraint(equalToConstant: want)
            h.priority = UILayoutPriority(999)
            h.isActive = true
            heightC = h
        } else if heightC?.constant != want {
            heightC?.constant = want
        }
        view.setNeedsLayout()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        KBDiag.mark("appear")
        ensureHeight()
        keys.scheduleNameGlow()
        #if SHOTS
        runShotScript()
        #endif
    }

    #if SHOTS
    /// demo video: send the reply typed in the translate-reply box
    func shotSendReply() { sendTranslateDraft() }
    // App Store screenshot builds only: draw the panels as they look with "Allow Full Access" ON.
    override var hasFullAccess: Bool { true }
    #endif

    override func viewWillAppear(_ animated: Bool) {
        KBDiag.mark("willAppear")
        super.viewWillAppear(animated)
        ensureHeight()
        applySettings()
        let kt = textDocumentProxy.keyboardType ?? .default
        if ([.numberPad, .decimalPad, .phonePad, .asciiCapableNumberPad] as [UIKeyboardType]).contains(kt) { page = .numbers; rebuildKeys() }
        updateAutoCap()
        refreshBar()
        WordStore.shared.reloadIfChanged()
        updatePrivacy()
        store.defaults.set(hasFullAccess, forKey: "kb.fullAccess")   // the app shows setup help only while needed
        updateSeason()
        pendingUpdate = UpdateChecker.cached()
        if hasFullAccess {
            // after the keys are drawn, so a clipboard alert can never leave the keyboard half-built
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
                guard let self = self else { return }
                if ClipboardStore.shared.capture(), self.composing.isEmpty { self.refreshBar() }
            }
            Task { [weak self] in
                let u = await UpdateChecker.check()
                await MainActor.run { guard let self = self else { return }; if u != self.pendingUpdate { self.pendingUpdate = u; self.refreshBar() } }
            }
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        if draft != nil { endSecretCompose(reopen: false) }
        unlockedSecret = nil          // Secret Chat locks whenever the keyboard goes away
        if panel is SecretChatPanel { closePanel() }
        commitComposition()
        WordStore.shared.save()
        store.backupSettings()
        KBDiag.mark("disappear")
        keys.stopNameGlow()
        super.viewWillDisappear(animated)
    }

    override func viewWillLayoutSubviews() {
        if !laidOut { KBDiag.mark("layout") }
        super.viewWillLayoutSubviews()
    }

    override func viewDidLayoutSubviews() {
        if !laidOut { laidOut = true; KBDiag.mark("laidOut") }
        super.viewDidLayoutSubviews()
        gradient.frame = view.bounds
    }

    /// (re)reads settings: theme, layout, sizes
    func applySettings() {
        theme = KBTheme.named(store.themeId)
        if let g = theme.gradient { gradient.colors = g.map { $0.cgColor }; gradient.isHidden = false } else { gradient.isHidden = true }
        view.backgroundColor = theme.background
        if theme.id == "photo", let img = UIImage(contentsOfFile: store.customBackgroundURL.path) {
            bgImage.image = img; bgImage.isHidden = false
        } else { bgImage.image = nil; bgImage.isHidden = true }
        KeyStyle.reload()
        updatePrivacy()
        keys.theme = theme
        keys.nameGlowEnabled = true   // always on (not a user setting)
        bar.theme = theme
        if heightC != nil { ensureHeight() }
        rebuildKeys()
        refreshBar()
        (panel as? ThemedPanel)?.applyTheme(theme)
    }

    func rebuildKeys() {
        let globe = needsInputModeSwitchKey
        let specs: [[KeySpec]]
        switch page {
        case .letters where wijesekara: specs = KeyLayout.wijesekara(upper: shift > 0, numberRow: store[bool: SharedStore.K.numberRow], showGlobe: globe)
        case .letters: specs = KeyLayout.letters(singlish: singlish, upper: shift > 0, numberRow: store[bool: SharedStore.K.numberRow], hints: store[bool: SharedStore.K.keyHints], showGlobe: globe)
        case .numbers, .symbols: specs = KeyLayout.numbersPage(symbols: page == .symbols, singlish: singlish || wijesekara, showGlobe: globe)
        case .sinhala1, .sinhala2, .sinhala3: specs = KeyLayout.sinhalaPage(page, showGlobe: globe)
        }
        keys.shiftState = shift
        keys.setRows(specs)
        // return key label
        for b in keys.rows.flatMap({ $0 }) {
            if b.spec.kind == .ret { b.label.text = returnLabel() }
            if b.spec.kind == .globe { b.addTarget(self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents) }
        }
    }

    private func returnLabel() -> String {
        switch input.returnKeyType ?? .default {
        case .go: return "go"
        case .search, .google, .yahoo: return "search"
        case .send: return "send"
        case .done: return "done"
        case .next: return "next"
        case .join: return "join"
        case .route: return "route"
        case .`continue`: return "continue"
        default: return "return"
        }
    }

    // MARK: key handling
    func handle(_ s: KeySpec, _ e: KeyboardView.Event) {
        if case .down = e { verifyComposition(); toolsPinned = false }
        switch e {
        case .down:
            feedback(s)
            if s.kind == .backspace { backspaceDown() }
        case .up:
            tap(s)
        case .alt(let a):
            typeAlt(a)
        case .cursor(let d):
            if !composing.isEmpty { commitComposition() }
            // move by whole letters: a Sinhala letter with its vowel sign / hal / ZWJ is one step
            let side = d > 0 ? (input.documentContextAfterInput ?? "") : (input.documentContextBeforeInput ?? "")
            let chars = d > 0 ? Array(side.prefix(abs(d))) : Array(side.suffix(abs(d)))
            let units = chars.reduce(0) { $0 + String($1).utf16.count }
            let off = chars.count == abs(d) ? units : (units + abs(d) - chars.count)
            if off > 0 { input.adjustTextPosition(byCharacterOffset: d > 0 ? off : -off) }
            if store[bool: SharedStore.K.haptics], hasFullAccess { UISelectionFeedbackGenerator().selectionChanged() }
        case .cursorEnd:
            stopDelete()
            refreshBar()
        }
    }

    private func tap(_ s: KeySpec) {
        switch s.kind {
        case .char(let c): typeChar(c)
        case .space:
            space()
            // like the iPhone keyboard: after a number or symbol, space goes back to the letters
            if page == .numbers || page == .symbols { page = .letters; rebuildKeys(); updateAutoCap() }
        case .ret:
            if draft != nil { if translateTarget != nil { sendTranslateDraft() } else { sendSecretDraft() }; return }
            commitComposition()
            input.insertText("\n")
            previousWord = nil
            updateAutoCap(); refreshBar()
        case .backspace: stopDelete()
        case .shift: shiftTap()
        case .globe: break
        case .emoji: showPanel(EmojiPanel(kb: self))
        case .lang:
            commitComposition()
            store.layout = store.layout == "singlish" ? "english" : "singlish"
            page = .letters; shift = 0
            rebuildKeys(); updateAutoCap(); refreshBar()
        case .page(let p):
            commitComposition()
            page = p
            rebuildKeys(); refreshBar()
        case .spacer: break
        }
    }

    private func shiftTap() {
        let now = Date()
        if now.timeIntervalSince(lastShiftTap) < 0.3 { shift = 2 } else { shift = shift == 0 ? 1 : 0 }
        lastShiftTap = now
        rebuildKeys()
    }

    private func releaseShiftOnce() {
        if shift == 1 { shift = 0; rebuildKeys() }
    }

    func typeChar(_ c: String) {
        autocorrected = nil
        lastCommit = nil
        if wijesekara, page == .letters { typeWijesekara(c); return }
        if singlish, page == .letters, c.count == 1, let ch = c.first, ch.isASCII, ch.isLetter {
            deleting = false
            composing += c
            updateComposition()
            releaseShiftOnce()
            return
        }
        commitComposition()
        if !singlish, c.count == 1, ",.!?;:".contains(c) {
            // finishing an English word with punctuation → learn it
            let w = currentWord()
            if !w.isEmpty { WordStore.shared.learn(w, previous: previousWord); previousWord = w }
        }
        input.insertText(c)
        if page == .letters { releaseShiftOnce() }
        if ".!?".contains(c) { previousWord = nil }
        updateAutoCap()
        refreshBar()
    }

    /// Wijesekara typing. ෙ is pressed before the letter (as written); Unicode needs it after, so it is moved.
    private func typeWijesekara(_ c: String) {
        let consonant = c.unicodeScalars.first.map { (0x0D9A...0x0DC6).contains($0.value) } ?? false
        if c == "ෙ" {
            if kombuPending, (input.documentContextBeforeInput ?? "").hasSuffix("ෙ") {
                input.deleteBackward(); input.insertText("ෛ")       // ෙ twice → ෛ (kombu deka)
            } else {
                input.insertText("ෙ"); kombuPending = true
            }
        } else if consonant, kombuPending, let before = input.documentContextBeforeInput, before.hasSuffix("ෙ") || before.hasSuffix("ෛ") {
            let sign = before.hasSuffix("ෛ") ? "ෛ" : "ෙ"
            input.deleteBackward()
            input.insertText(c + sign)
            kombuPending = false
        } else {
            input.insertText(c)
            kombuPending = false
        }
        releaseShiftOnce()
        refreshBar()
    }

    private func typeAlt(_ a: KeyAlt) {
        feedbackTick()
        if a.direct { typeCharDirect(a.value); return }
        deleting = false
        composing += a.value
        updateComposition()
        releaseShiftOnce()
    }

    private func typeCharDirect(_ s: String) {
        commitComposition()
        input.insertText(s)
        releaseShiftOnce()
        refreshBar()
    }

    // MARK: Singlish composition
    // The Sinhala word being typed is inserted as normal text and replaced in place on every key.
    // (Marked text behaves differently in each app — in some, the following space landed before the word.)
    func updateComposition() {
        refreshBar()   // works out the best word for this spelling (what you taught it, else the direct conversion)
        let si = bestFor?.roman == composing ? bestFor!.word : Singlish.convert(composing)
        if live { replaceTail(old: composedShown, with: si); composedShown = si }
    }

    /// The word space would type for the current Singlish (learned best word, else the direct conversion).
    private var bestFor: (roman: String, word: String)?
    /// true while letters are being removed with backspace: the field shows exactly what is left of your spelling
    /// and no other words are suggested (they jumped around with every letter deleted).
    private var deleting = false
    /// the tools button on the prediction bar was tapped: keep the tools until the next key
    private var toolsPinned = false

    func commitComposition(word: String? = nil, chosen: Bool = false) {
        guard !composing.isEmpty else { return }
        let best = bestFor?.roman == composing ? bestFor?.word : nil
        let w = word ?? best ?? Singlish.convert(composing)
        if word == nil { lastCommit = (composing, w, w != Singlish.convert(composing)) } else { lastCommit = nil }
        suppressTaught = nil
        if live { replaceTail(old: composedShown, with: w) } else { input.insertText(w) }
        WordStore.shared.learn(w, roman: composing, previous: previousWord, chosen: chosen, rejected: chosen ? best : nil)
        bestFor = nil
        deleting = false
        previousWord = w
        composing = ""
        composedShown = ""
    }

    private func cancelComposition() {
        if live && !composedShown.isEmpty { replaceTail(old: composedShown, with: "") }
        composing = ""; composedShown = ""; deleting = false
    }

    private static func str(_ s: ArraySlice<Unicode.Scalar>) -> String {
        var v = String.UnicodeScalarView()
        v.append(contentsOf: s)
        return String(v)
    }

    /// Replaces `old` (which is right before the cursor) with `new`, touching only the part that changed.
    private func replaceTail(old: String, with new: String) {
        guard old != new else { return }
        let proxy = input
        let oldS = Array(old.unicodeScalars), newS = Array(new.unicodeScalars)
        var common = 0
        while common < oldS.count, common < newS.count, oldS[common] == newS[common] { common += 1 }
        let toRemove = oldS.count - common
        if toRemove > 0 {
            let before = Array((proxy.documentContextBeforeInput ?? "").unicodeScalars)
            if before.count >= oldS.count, Array(before.suffix(oldS.count)) == oldS {
                // delete until the context is short enough, then put back anything deleted too far
                let target = before.count - toRemove
                var current = before.count
                var steps = 0
                while current > target, steps < toRemove + 3 {
                    proxy.deleteBackward(); steps += 1
                    let now = (proxy.documentContextBeforeInput ?? "").unicodeScalars.count
                    if now >= current { break } // this app doesn't report changes right away
                    current = now
                }
                if current <= target {
                    if current < target { proxy.insertText(Self.str(before[current..<target])) }
                    if common < newS.count { proxy.insertText(Self.str(newS[common...])) }
                    return
                }
                // fallback: remove the rest of the old word (by characters) and type the new word in full
                let rest = old.count - steps
                if rest > 0 { for _ in 0..<rest { proxy.deleteBackward() } }
                proxy.insertText(new)
                return
            }
            // no usable context: replace the whole word
            for _ in 0..<old.count { proxy.deleteBackward() }
            proxy.insertText(new)
            return
        }
        if common < newS.count { proxy.insertText(Self.str(newS[common...])) }
    }

    // MARK: space / autocorrect / shortcuts
    private func space() {
        let shortcuts = store.shortcuts
        if !composing.isEmpty {
            if let exp = shortcuts[composing] {
                cancelComposition()
                input.insertText(exp + " ")
            } else {
                let roman = composing
                commitComposition()
                input.insertText(" ")
                bar.lastEmoji = store[bool: SharedStore.K.emojiSuggest] ? EmojiData.suggestions(for: roman) + EmojiData.suggestions(for: previousWord ?? "") : []
            }
            lastSpaceTime = Date()
            refreshBar()
            return
        }
        let word = currentWord()
        if !word.isEmpty, let exp = shortcuts[word] {
            for _ in 0..<word.count { input.deleteBackward() }
            input.insertText(exp + " ")
            refreshBar(); return
        }
        // double space → ". "
        if store[bool: SharedStore.K.doubleSpace], let t = lastSpaceTime, Date().timeIntervalSince(t) < 0.9 {
            let ctx = input.documentContextBeforeInput ?? ""
            if ctx.hasSuffix(" "), let prev = ctx.dropLast().last, prev.isLetter || prev.isNumber || Singlish.isSinhala(String(prev)) {
                input.deleteBackward()
                input.insertText(". ")
                lastSpaceTime = nil
                previousWord = nil
                updateAutoCap(); refreshBar()
                return
            }
        }
        var finalWord = word
        if !singlish, !WordStore.paused, store[bool: SharedStore.K.autocorrect], (input.autocorrectionType ?? .default) != .no, word.count >= 2, word.allSatisfy({ $0.isLetter || $0 == "'" }) {
            let (_, corr) = WordStore.shared.englishSuggestions(partial: word)
            if let c = corr, c.lowercased() != word.lowercased() {
                replaceCurrentWord(word, with: c)
                autocorrected = (word, c)
                finalWord = c
            }
        }
        if !finalWord.isEmpty { WordStore.shared.learn(finalWord, previous: previousWord); previousWord = finalWord }
        input.insertText(" ")
        lastSpaceTime = Date()
        bar.lastEmoji = store[bool: SharedStore.K.emojiSuggest] ? EmojiData.suggestions(for: finalWord) : []
        updateAutoCap()
        refreshBar()
    }

    private func replaceCurrentWord(_ word: String, with new: String) {
        for _ in 0..<word.count { input.deleteBackward() }
        input.insertText(new)
    }

    /// letters right before the cursor (English / already committed text)
    func currentWord() -> String {
        let ctx = input.documentContextBeforeInput ?? ""
        var w = ""
        for ch in ctx.reversed() {
            if ch.isLetter || ch.isNumber || ch == "'" || ch == "@" || ch == "\u{0DCA}" || ch == "\u{200D}" || Singlish.isSinhala(String(ch)) { w.insert(ch, at: w.startIndex) } else { break }
        }
        return w
    }

    // MARK: delete
    private func backspaceDown() {
        // Undo: one backspace right after space brings the last Singlish word back to editing (and if space had
        // swapped in a word you taught, you get your own spelling back and it is taught a little less).
        // "Smart backspace" (off by default): backspace just deletes — the word you wrote never changes
        let smart = store[bool: SharedStore.K.smartBackspace]
        if !smart { lastCommit = nil; autocorrected = nil }
        if smart, singlish, composing.isEmpty, let lc = lastCommit, (input.documentContextBeforeInput ?? "").hasSuffix(lc.word + " ") {
            lastCommit = nil
            for _ in 0..<(lc.word.count + 1) { input.deleteBackward() }
            if lc.taught { WordStore.shared.untaught(lc.word, roman: lc.roman); suppressTaught = lc.roman }
            // the word stays exactly as it was on screen — only the space goes, and you keep editing that word
            guard let r = Singlish.toRoman(lc.word) else { input.insertText(lc.word); refreshBar(); feedbackTick(); return }
            composing = r
            composedShown = ""
            deleting = true
            updateComposition()
            feedbackTick()
            return
        }
        if let ac = autocorrected, (input.documentContextBeforeInput ?? "").hasSuffix(ac.replacement + " ") {
            for _ in 0..<(ac.replacement.count + 1) { input.deleteBackward() }
            input.insertText(ac.original)
            WordStore.shared.learn(ac.original, previous: nil) // never correct this word again
            WordStore.shared.learn(ac.original, previous: nil)
            autocorrected = nil
            refreshBar()
            return
        }
        autocorrected = nil
        deleteOnce()
        deleteCount = 0
        deleteTimer?.invalidate()
        deleteTimer = Timer.scheduledTimer(withTimeInterval: 0.45, repeats: false) { [weak self] _ in
            guard let self = self else { return }
            self.deleteTimer = Timer.scheduledTimer(withTimeInterval: 0.08, repeats: true) { [weak self] _ in
                guard let self = self else { return }
                self.deleteCount += 1
                if self.deleteCount > 20 { self.deleteWord() } else { self.deleteOnce() }
                self.feedbackTick()
            }
        }
    }

    private func stopDelete() {
        deleteTimer?.invalidate(); deleteTimer = nil
    }

    private func deleteOnce() {
        if !composing.isEmpty {
            // remove the last Sinhala letter you can see (not the last Latin key) so the rest of the word never changes
            deleting = true
            let shown = live && !composedShown.isEmpty ? composedShown : Singlish.convert(composing)
            let left = Singlish.dropLastLetter(shown)
            if left.isEmpty { deleting = false; cancelComposition(); refreshBar(); return }
            if let r = Singlish.toRoman(left) { composing = r; bestFor = nil; updateComposition() }
            else {
                if live { replaceTail(old: composedShown, with: left) } else { input.insertText(left) }
                composing = ""; composedShown = ""; deleting = false; refreshBar()
            }
            return
        }
        input.deleteBackward()
        updateAutoCap()
        refreshBar()
    }

    private func deleteWord() {
        if !composing.isEmpty { cancelComposition(); refreshBar(); return }
        let ctx = input.documentContextBeforeInput ?? ""
        var n = 0
        var seenWord = false
        for ch in ctx.reversed() {
            if ch == " " || ch == "\n" { if seenWord { break } } else { seenWord = true }
            n += 1
        }
        for _ in 0..<max(1, n) { input.deleteBackward() }
        refreshBar()
    }

    // MARK: auto-capitalization
    func updateAutoCap() {
        guard page == .letters, !singlish, shift != 2 else { return }
        guard store[bool: SharedStore.K.autoCap], (input.autocapitalizationType ?? .sentences) != .none else {
            if shift == 1 { shift = 0; rebuildKeys() }
            return
        }
        let ctx = input.documentContextBeforeInput ?? ""
        let trimmed = ctx.trimmingCharacters(in: .whitespaces)
        let want = ctx.isEmpty || ctx.hasSuffix("\n") || ((trimmed.hasSuffix(".") || trimmed.hasSuffix("!") || trimmed.hasSuffix("?")) && ctx.hasSuffix(" "))
        let newShift = want ? 1 : 0
        if newShift != shift { shift = newShift; rebuildKeys() }
    }

    // MARK: suggestion bar
    func refreshBar() {
        if panel != nil { return }
        if !composing.isEmpty, deleting {
            let direct = Singlish.convert(composing)
            bestFor = (composing, direct)
            bar.showSuggestions([direct], primary: 0)
            return
        }
        if !composing.isEmpty {
            let sug = WordStore.shared.sinhalaSuggestions(roman: composing, context: contextWords())
            var list = sug.list, primary = sug.primary
            if list.isEmpty { primary = -1 }
            bestFor = list.first.map { (composing, $0) }
            if suppressTaught == composing {
                let direct = Singlish.convert(composing)
                bestFor = (composing, direct)
                list.removeAll { $0 == direct }; list.insert(direct, at: 0); list = Array(list.prefix(3))
            }
            if list.count < 3, store[bool: SharedStore.K.emojiSuggest] { list += EmojiData.suggestions(for: composing).prefix(3 - list.count) }
            bar.showSuggestions(list, primary: primary)
            return
        }
        // text is selected → Cut / Copy / Paste / AI / Translate
        let selNow = textDocumentProxy.selectedText ?? ""
        if selNow.isEmpty { dismissedSelection = nil }
        if let sel = textDocumentProxy.selectedText, !sel.isEmpty, draft == nil, sel != dismissedSelection {
            bar.showSelection(canPaste: hasFullAccess && UIPasteboard.general.hasStrings)
            return
        }
        if !singlish, page == .letters {
            let w = currentWord()
            if wijesekara, !w.isEmpty, Singlish.isSinhala(w), !WordStore.paused {
                // typed Sinhala: complete the word from your words + the dictionary
                let list = WordStore.shared.sinhalaCompletions(prefix: w, context: contextWords())
                if !list.isEmpty { bar.showSuggestions(list, primary: -1); return }
            }
            if !w.isEmpty, !Singlish.isSinhala(w), !WordStore.paused {   // no suggestions in private fields
                let (list, corr) = WordStore.shared.englishSuggestions(partial: w)
                var items = corr == nil ? WordStore.shared.rankByContext(list, context: contextWords()) : list
                if store[bool: SharedStore.K.emojiSuggest] { items += EmojiData.suggestions(for: w).prefix(2) }
                if !items.isEmpty {
                    bar.showSuggestions(items, primary: corr.flatMap { items.firstIndex(of: $0) } ?? -1)
                    return
                }
            }
        }
        // after a space: the words you usually write next (your own language model), with a button for the tools
        if store[bool: SharedStore.K.nextWord], !WordStore.paused, !toolsPinned, panel == nil {
            let before = input.documentContextBeforeInput ?? ""
            if before.hasSuffix(" "), !before.hasSuffix("  ") {
                let ctx = contextWords()
                let wantSinhala = singlish || wijesekara || ctx.last.map(Singlish.isSinhala) == true
                let next = WordStore.shared.nextWords(context: ctx, max: 6).filter { Singlish.isSinhala($0) == wantSinhala }.prefix(3)
                if !next.isEmpty {
                    bar.showPredictions(Array(next)) { [weak self] in self?.toolsPinned = true; self?.refreshBar() }
                    return
                }
            }
        }
        bar.showToolbar(clipboard: hasFullAccess && (!ClipboardStore.shared.items.isEmpty || ClipboardStore.shared.pending), update: pendingUpdate != nil,
                        secret: false, privateOn: store.privateMode, voice: VoiceInbox.pending() != nil)
    }

    private func pickSuggestion(_ s: String) {
        verifyComposition()
        feedbackTick()
        let isEmoji = s.unicodeScalars.first.map { $0.properties.isEmojiPresentation || $0.properties.isEmoji && $0.value > 0x2000 } ?? false
        if !composing.isEmpty {
            if isEmoji { commitComposition(); input.insertText(" " + s); refreshBar(); return }
            commitComposition(word: s, chosen: s != bestFor?.word)
            input.insertText(" ")
            lastSpaceTime = Date()
            bar.lastEmoji = []
            refreshBar()
            return
        }
        if isEmoji { input.insertText(s); bar.lastEmoji = []; refreshBar(); return }
        let w = currentWord()
        if !w.isEmpty, !singlish {
            replaceCurrentWord(w, with: s)
        } else {
            input.insertText(s)
        }
        input.insertText(" ")
        WordStore.shared.learn(s, previous: previousWord)
        previousWord = s
        lastSpaceTime = Date()
        updateAutoCap()
        refreshBar()
    }

    /// Opens the Swift Akuru app (keyboards have no official API for this; this walks to the app object).
    func openContainingApp() {
        guard let url = URL(string: "swiftakuru://open") else { return }
        let sel = NSSelectorFromString("openURL:options:completionHandler:")
        var r: UIResponder? = self
        while let x = r {
            if x.responds(to: sel), String(describing: type(of: x)).contains("Application") {
                typealias Open = @convention(c) (AnyObject, Selector, NSURL, NSDictionary, AnyObject?) -> Void
                let f = unsafeBitCast(x.method(for: sel), to: Open.self)
                f(x, sel, url as NSURL, NSDictionary(), nil)
                return
            }
            r = x.next
        }
        extensionContext?.open(url, completionHandler: nil)
    }

    // MARK: seasons
    private lazy var seasonView: SeasonEffectView = {
        let v = SeasonEffectView()
        v.translatesAutoresizingMaskIntoConstraints = false
        view.insertSubview(v, aboveSubview: keys)
        NSLayoutConstraint.activate([v.topAnchor.constraint(equalTo: keys.topAnchor), v.bottomAnchor.constraint(equalTo: keys.bottomAnchor),
                                     v.leadingAnchor.constraint(equalTo: keys.leadingAnchor), v.trailingAnchor.constraint(equalTo: keys.trailingAnchor)])
        return v
    }()

    func updateSeason() {
        let s = Season.current()
        if s == nil && seasonView.season == nil { return }
        seasonView.show(s)
        if hasFullAccess { Season.refreshRemoteIfNeeded() }
        // greet once a day
        guard let s = s else { return }
        let key = "seasonGreeted." + s.id
        let day = Int(Date().timeIntervalSince1970 / 86400)
        if store.defaults.integer(forKey: key) != day, store.defaults.string(forKey: "seasonPreview") == nil {
            store.defaults.set(day, forKey: key)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
                guard let self = self, self.composing.isEmpty, self.panel == nil else { return }
                self.flash(s.greeting)
            }
        }
    }

    // MARK: privacy
    /// Password, one-time-code, card, email, URL, phone and number fields: no learning, no suggestions, no AI shortcuts.
    /// (iOS itself never shows third-party keyboards in password fields; this also covers fields apps mark less strictly.)
    var sensitiveField: Bool {
        let p = textDocumentProxy
        if p.isSecureTextEntry == true { return true }
        if let kt = p.keyboardType, [.numberPad, .phonePad, .decimalPad, .asciiCapableNumberPad, .emailAddress, .URL, .namePhonePad].contains(kt) { return true }
        if let ct = p.textContentType ?? nil {
            let raw = ct.rawValue.lowercased()
            if [UITextContentType.password, .newPassword, .oneTimeCode, .creditCardNumber, .username, .emailAddress, .telephoneNumber, .URL].contains(ct)
                || raw.contains("creditcard") || raw.contains("password") { return true }
        }
        return false
    }
    private func updatePrivacy() { WordStore.paused = sensitiveField || store.privateMode }

    /// `textDocumentProxy.documentIdentifier` is declared non-optional, but iOS sometimes has no document yet
    /// (keyboard just loading, field not attached). Reading it directly then crashed the keyboard → blank keyboard.
    /// Read it through Objective-C so a missing id is simply nil.
    private var safeDocumentId: UUID? {
        let proxy = textDocumentProxy as AnyObject
        let sel = NSSelectorFromString("documentIdentifier")
        guard proxy.responds(to: sel), let v = proxy.perform(sel)?.takeUnretainedValue() else { return nil }
        return (v as? NSUUID).map { $0 as UUID } ?? (v as? UUID)
    }

    /// The last (up to 3) finished words before the cursor — the context the language model predicts from.
    func contextWords() -> [String] {
        var before = input.documentContextBeforeInput ?? ""
        if !composedShown.isEmpty, before.hasSuffix(composedShown) { before.removeLast(composedShown.count) }
        else if !singlish, !currentWord().isEmpty { before.removeLast(min(before.count, currentWord().count)) }
        // only the current sentence
        if let r = before.lastIndex(where: { ".?!\n।".contains($0) }) { before = String(before[before.index(after: r)...]) }
        return before.split(whereSeparator: { $0.isWhitespace }).suffix(3).map(String.init)
    }

    /// The letters of the word being typed, for next-letter prediction ("^" = start of word).
    var letterPrefix: String {
        if !composing.isEmpty { return "^" + composing.lowercased() }
        if !singlish { return "^" + currentWord().lowercased() }
        return "^"
    }

    // MARK: toolbar & panels
    /// the selection the user closed the selection bar for (so the normal bar comes back)
    private var dismissedSelection: String?

    override func selectionDidChange(_ textInput: UITextInput?) {
        super.selectionDidChange(textInput)
        if composing.isEmpty, panel == nil { refreshBar() }
    }

    func tool(_ t: String) {
        feedbackTick()
        let offline = ["translate", "gif"]
        if store.privateMode, offline.contains(t) { flash("🕶️ Private mode ON — ⋯ වලින් OFF කරන්න"); return }
        switch t {
        case "voice":
            // text dictated in the app (Voice typing) — inserted once, only when the user taps 🎤
            if let v = VoiceInbox.pending() { insertFromPanel(v.text); VoiceInbox.markUsed(v.id); if hasFullAccess { VoiceInbox.clear() } }
            refreshBar()
        case "more": showPanel(MorePanel(kb: self))
        case "private": showPanel(MorePanel(kb: self))
        case "gif": showPanel(GifPanel(kb: self, mode: .gif))
        case "sel.cut", "sel.copy":
            guard let sel = textDocumentProxy.selectedText, !sel.isEmpty else { refreshBar(); return }
            guard hasFullAccess else { flash("Copy කරන්න \"Allow Full Access\" ඕන"); return }
            UIPasteboard.general.string = sel
            if t == "sel.cut" { input.deleteBackward() }
            flash(t == "sel.cut" ? "✓ Cut" : "✓ Copied")
        case "sel.paste":
            if let s = UIPasteboard.general.string, !s.isEmpty { input.insertText(s) }
            refreshBar()
        case "sel.done":
            dismissedSelection = textDocumentProxy.selectedText
            refreshBar()
        case "emoji": showPanel(EmojiPanel(kb: self))
        case "logo": flash("Swift Akuru app එකට යන්න logo එක ඔබාගෙන ඉන්න")
        case "logo.long": openContainingApp()
        case "clipboard": showPanel(ClipboardPanel(kb: self))
        case "ai": showPanel(AIPanel(kb: self))
        case "translate": showPanel(TranslatePanel(kb: self))
        case "settings": showPanel(SettingsPanel(kb: self))
        case "sinhala": commitComposition(); page = page.isSinhala ? .letters : .sinhala1; rebuildKeys()
        case "secret": openSecretChat()
        case "hide": dismissKeyboard()
        default: break
        }
    }

    func showPanel(_ p: UIView) {
        commitComposition()
        panel?.removeFromSuperview()
        panel = p
        p.translatesAutoresizingMaskIntoConstraints = false
        panelHost.addSubview(p)
        NSLayoutConstraint.activate([
            p.leadingAnchor.constraint(equalTo: panelHost.leadingAnchor), p.trailingAnchor.constraint(equalTo: panelHost.trailingAnchor),
            p.topAnchor.constraint(equalTo: panelHost.topAnchor), p.bottomAnchor.constraint(equalTo: panelHost.bottomAnchor),
        ])
        panelHost.isHidden = false
        keys.isHidden = true
        bar.showTitle(panelTitle(p)) { [weak self] in self?.closePanel() }
    }

    private func panelTitle(_ p: UIView) -> String {
        switch p {
        case is EmojiPanel: return "Emoji"
        case is GifPanel: return "GIF & Stickers"
        case is ClipboardPanel: return "Clipboard"
        case is AIPanel: return "✨ Swift AI"
        case is TranslatePanel: return "🌐 Translate & Reply"
        case is SettingsPanel: return "Settings"
        case is SecretChatPanel: return "🔒 Secret Chat"
        case is MorePanel: return "⋯ More"
        default: return ""
        }
    }

    func closePanel() {
        if panel is SecretChatPanel { unlockedSecret = nil }
        panel?.removeFromSuperview()
        panel = nil
        panelHost.isHidden = true
        keys.isHidden = false
        refreshBar()
    }

    /// Shows a short status in the bar, then puts back what was there (suggestions or the panel title).
    func flash(_ text: String) {
        bar.showStatus(text)
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { [weak self] in
            guard let self = self, self.bar.statusText == text else { return }
            if let p = self.panel { self.bar.showTitle(self.panelTitle(p)) { [weak self] in self?.closePanel() } } else { self.refreshBar() }
        }
    }

    func insertFromPanel(_ s: String) {
        commitComposition()
        input.insertText(s)
    }

    // MARK: feedback
    private func feedback(_ s: KeySpec) {
        if store[bool: SharedStore.K.sound] {
            let id: SystemSoundID = s.kind == .backspace ? 1155 : (s.isSpecial ? 1156 : 1104)
            AudioServicesPlaySystemSound(id)
        }
        feedbackTick()
    }
    func feedbackTick() {
        if store[bool: SharedStore.K.haptics], hasFullAccess { haptic.impactOccurred(intensity: 0.6) }
    }

    // MARK: UITextInputDelegate
    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        let docId = safeDocumentId
        if docId != lastDocumentId {
            lastDocumentId = docId
            updatePrivacy()
            if draft != nil { endSecretCompose(reopen: false) }
            // a new text box → start fresh (but some apps change this id while you type: keep the word if it's still there)
            let ctx = input.documentContextBeforeInput
            if composing.isEmpty || composedShown.isEmpty || !(ctx.map { Self.endsWith($0, composedShown) } ?? true) { composing = ""; composedShown = "" }
            previousWord = nil
            let kt = textDocumentProxy.keyboardType ?? .default
            if ([.numberPad, .decimalPad, .phonePad, .asciiCapableNumberPad] as [UIKeyboardType]).contains(kt) { page = .numbers } else if page == .numbers { page = .letters }
            rebuildKeys()
        }
        // the user moved the cursor / the app changed the text while a word was being composed
        // Some apps (TikTok…) report the text late, so a check right now can wrongly think the cursor moved and break the word
        // (maa → මඅ). Just mark it; the real check happens on the next key press, with the app's text up to date.
        if !composing.isEmpty, live, !composedShown.isEmpty { compositionSuspect = true }
        if hasFullAccess, ClipboardStore.shared.capture() { if composing.isEmpty { refreshBar() } }
        else if composing.isEmpty, panel == nil, !(textDocumentProxy.selectedText ?? "").isEmpty || dismissedSelection != nil { refreshBar() }
        updateAutoCap()
    }

    // MARK: Secret Chat
    private func openSecretChat() {
        commitComposition()
        var unlocked: String?
        if let u = unlockedSecret, Date().timeIntervalSince(u.at) < 120 { unlocked = u.id } else { unlockedSecret = nil }
        showPanel(SecretChatPanel(kb: self, unlockedConversation: unlocked))
    }

    func secretUnlocked(conversationId: String) { unlockedSecret = (conversationId, Date()) }

    func lockSecretChat() {
        unlockedSecret = nil
        closePanel()
    }

    func beginSecretCompose(conversationId: String, partner: String) {
        commitComposition()
        unlockedSecret = (conversationId, Date())
        panel?.removeFromSuperview(); panel = nil
        panelHost.isHidden = true; keys.isHidden = false
        let d = ChatDraftProxy()
        draft = d
        draftConversation = conversationId
        let strip = SecretComposeStrip(theme: theme, partner: partner)
        let placeholder = "🔒 \(partner) ට reply…"
        d.onChange = { [weak strip] t in strip?.show(t, placeholder: placeholder) }
        strip.onSend = { [weak self] in self?.sendSecretDraft() }
        strip.onCancel = { [weak self] in self?.endSecretCompose(reopen: true) }
        strip.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(strip)
        NSLayoutConstraint.activate([strip.topAnchor.constraint(equalTo: view.topAnchor, constant: 4),
                                     strip.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 6),
                                     strip.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -6),
                                     strip.heightAnchor.constraint(equalToConstant: Self.composeHeight - 6)])
        composeStrip = strip
        barTopC.constant = Self.composeHeight
        page = .letters; shift = 0
        ensureHeight(); rebuildKeys(); updateAutoCap(); refreshBar()
    }

    private func sendSecretDraft() {
        guard let d = draft, let cid = draftConversation else { return }
        commitComposition()
        let text = d.text
        endSecretCompose(reopen: true)
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        Task { @MainActor [weak self] in
            await ChatService.shared.send(text, in: cid)
            (self?.panel as? SecretChatPanel)?.applyTheme(self?.theme ?? KBTheme.named("swift"))
        }
    }

    // MARK: Translate & Reply
    func beginTranslateReply(to lang: Translator.Language, context: String) {
        commitComposition()
        panel?.removeFromSuperview(); panel = nil
        panelHost.isHidden = true; keys.isHidden = false
        let d = ChatDraftProxy()
        d.returnKeyType = .send
        draft = d
        draftConversation = nil
        translateTarget = lang
        translateContext = context
        let placeholder = "🌐 \(lang.native) reply — සිංහල / Singlish / English type කරන්න…"
        let strip = SecretComposeStrip(theme: theme, partner: lang.native)
        strip.show("", placeholder: placeholder)
        d.onChange = { [weak strip] t in strip?.show(t, placeholder: placeholder) }
        strip.onSend = { [weak self] in self?.sendTranslateDraft() }
        strip.onCancel = { [weak self] in self?.endSecretCompose(reopen: false) }
        strip.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(strip)
        NSLayoutConstraint.activate([strip.topAnchor.constraint(equalTo: view.topAnchor, constant: 4),
                                     strip.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 6),
                                     strip.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -6),
                                     strip.heightAnchor.constraint(equalToConstant: Self.composeHeight - 6)])
        composeStrip = strip
        barTopC.constant = Self.composeHeight
        page = .letters; shift = 0
        ensureHeight(); rebuildKeys(); updateAutoCap(); refreshBar()
    }

    private var translating = false
    private func sendTranslateDraft() {
        guard let d = draft, let lang = translateTarget, !translating else { return }
        commitComposition()
        let text = d.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        translating = true
        composeStrip?.status("⏳ \(lang.native) වලට translate කරනවා…")
        let context = translateContext
        Task { @MainActor [weak self] in
            do {
                let out = try await Translator.reply(text, to: lang, context: context)
                guard let self = self else { return }
                self.translating = false
                self.endSecretCompose(reopen: false)
                self.textDocumentProxy.insertText(out)
                self.flash("✓ \(lang.native) වලින් දැම්මා — Send ඔබන්න")
            } catch {
                guard let self = self else { return }
                self.translating = false
                self.composeStrip?.status("⚠️ " + error.localizedDescription)
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
                    guard let self = self, let d = self.draft else { return }
                    self.composeStrip?.show(d.text, placeholder: "")
                }
            }
        }
    }

    /// Leaves compose mode. The draft is discarded (never inserted into the host app).
    func endSecretCompose(reopen: Bool) {
        translateTarget = nil; translateContext = ""
        composing = ""; composedShown = ""
        draft?.clear()
        draft = nil
        composeStrip?.removeFromSuperview(); composeStrip = nil
        barTopC.constant = 0
        let cid = draftConversation
        draftConversation = nil
        ensureHeight(); rebuildKeys(); updateAutoCap(); refreshBar()
        if reopen, let c = cid { unlockedSecret = (c, Date()); showPanel(SecretChatPanel(kb: self, unlockedConversation: c)) }
    }
}
