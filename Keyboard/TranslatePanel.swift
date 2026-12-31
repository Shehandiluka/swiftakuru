import UIKit
import AVFoundation
import UniformTypeIdentifiers

/// 🌐 Translate & Reply.
/// Copy (or select) a message from any chat → it is translated into your language → tap "Reply",
/// type your answer in Sinhala / Singlish / English → it goes into the chat in *their* language.
/// Voice messages: copy the voice note (Forward → Share → Copy) → Paste here → heard, written down and translated.
final class TranslatePanel: UIView, ThemedPanel {
    weak var kb: KeyboardViewController?
    private var theme: KBTheme
    private let source = UISegmentedControl(items: ["📋 Copied", "Selected", "Typed"])
    private let langButton = UIButton(type: .system)
    private let result = UITextView()
    private let spinner = UIActivityIndicatorView(style: .medium)
    /// Apple's own Paste button: reading the clipboard through it never shows the "Allow Paste?" question.
    private lazy var pasteButton: UIPasteControl = {
        let c = UIPasteControl.Configuration()
        c.displayMode = .iconAndLabel
        c.cornerStyle = .capsule
        c.baseBackgroundColor = theme.accent
        c.baseForegroundColor = .white
        let b = UIPasteControl(configuration: c)
        b.target = self
        return b
    }()
    private let buttons = UIStackView()
    private let picker = UIScrollView()
    private let pickerStack = UIStackView()
    private var pickerFor: PickerMode = .mine
    private enum PickerMode { case mine, reply }

    private var sourceText = ""
    private var last: Translator.Result?
    private var task: Task<Void, Never>?
    private static let speech = AVSpeechSynthesizer()

    init(kb: KeyboardViewController) {
        self.kb = kb
        theme = kb.theme
        super.init(frame: .zero)
        guard kb.hasFullAccess else { addFill(fullAccessMessage(theme)); return }
        build()
    }
    required init?(coder: NSCoder) { fatalError() }

    private func addFill(_ v: UIView) {
        v.translatesAutoresizingMaskIntoConstraints = false
        addSubview(v)
        NSLayoutConstraint.activate([v.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12), v.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
                                     v.topAnchor.constraint(equalTo: topAnchor, constant: 6), v.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -6)])
    }

    private func build() {
        guard let kb = kb else { return }
        let selected = kb.textDocumentProxy.selectedText ?? ""
        source.setEnabled(!selected.isEmpty, forSegmentAt: 1)
        source.selectedSegmentIndex = !selected.isEmpty ? 1 : ((UIPasteboard.general.hasStrings || clipboardHasMedia) ? 0 : 2)
        source.selectedSegmentTintColor = theme.accent
        source.setTitleTextAttributes([.foregroundColor: theme.specialText, .font: UIFont.systemFont(ofSize: 12)], for: .normal)
        source.setTitleTextAttributes([.foregroundColor: UIColor.white, .font: UIFont.systemFont(ofSize: 12, weight: .semibold)], for: .selected)
        source.addTarget(self, action: #selector(sourceChanged), for: .valueChanged)

        langButton.titleLabel?.font = .systemFont(ofSize: 13, weight: .semibold)
        langButton.setTitleColor(.white, for: .normal)
        langButton.backgroundColor = theme.accent
        langButton.layer.cornerRadius = 8
        langButton.contentEdgeInsets = UIEdgeInsets(top: 0, left: 8, bottom: 0, right: 8)
        langButton.addTarget(self, action: #selector(pickMine), for: .touchUpInside)
        updateLangButton()

        result.backgroundColor = theme.key.withAlphaComponent(0.6)
        result.isEditable = false
        result.layer.cornerRadius = 10
        result.textContainerInset = UIEdgeInsets(top: 6, left: 8, bottom: 6, right: 8)
        spinner.color = theme.accent
        spinner.hidesWhenStopped = true

        buttons.axis = .horizontal
        buttons.spacing = 6
        buttons.distribution = .fillProportionally
        for (t, sel, filled) in [("💬 Reply", #selector(reply), true), ("🌐▾", #selector(pickReply), false), ("🔊", #selector(listen), false),
                                 ("Copy", #selector(copyOut), false), ("Insert", #selector(insertOut), false)] {
            let b = pill(t, theme: theme, filled: filled, size: 14)
            b.addTarget(self, action: sel, for: .touchUpInside)
            buttons.addArrangedSubview(b)
        }

        picker.isHidden = true
        picker.backgroundColor = theme.background.withAlphaComponent(0.98)
        picker.layer.cornerRadius = 10
        pickerStack.axis = .vertical
        pickerStack.spacing = 6
        pickerStack.translatesAutoresizingMaskIntoConstraints = false
        picker.addSubview(pickerStack)

        pasteConfiguration = UIPasteConfiguration(acceptableTypeIdentifiers: [UTType.plainText.identifier, UTType.utf8PlainText.identifier, UTType.text.identifier,
                                                                              UTType.audio.identifier, "org.xiph.opus", "org.xiph.ogg-audio", "public.mpeg-4-audio", "public.mp3",
                                                                              UTType.fileURL.identifier, UTType.data.identifier])
        pasteButton.isHidden = true
        for v in [source, langButton, result, spinner, pasteButton, buttons, picker] as [UIView] { v.translatesAutoresizingMaskIntoConstraints = false; addSubview(v) }
        NSLayoutConstraint.activate([
            source.topAnchor.constraint(equalTo: topAnchor, constant: 2), source.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8), source.heightAnchor.constraint(equalToConstant: 28),
            langButton.leadingAnchor.constraint(equalTo: source.trailingAnchor, constant: 6), langButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            langButton.centerYAnchor.constraint(equalTo: source.centerYAnchor), langButton.heightAnchor.constraint(equalToConstant: 28), langButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 92),
            result.topAnchor.constraint(equalTo: source.bottomAnchor, constant: 6), result.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8), result.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            result.bottomAnchor.constraint(equalTo: buttons.topAnchor, constant: -6),
            spinner.centerXAnchor.constraint(equalTo: result.centerXAnchor), spinner.centerYAnchor.constraint(equalTo: result.centerYAnchor),
            pasteButton.centerXAnchor.constraint(equalTo: result.centerXAnchor), pasteButton.bottomAnchor.constraint(equalTo: result.bottomAnchor, constant: -10),
            pasteButton.heightAnchor.constraint(equalToConstant: 40), pasteButton.widthAnchor.constraint(equalToConstant: 150),
            buttons.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8), buttons.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            buttons.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4), buttons.heightAnchor.constraint(equalToConstant: 34),
            picker.topAnchor.constraint(equalTo: topAnchor), picker.bottomAnchor.constraint(equalTo: bottomAnchor), picker.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4), picker.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
            pickerStack.topAnchor.constraint(equalTo: picker.contentLayoutGuide.topAnchor, constant: 6), pickerStack.bottomAnchor.constraint(equalTo: picker.contentLayoutGuide.bottomAnchor, constant: -6),
            pickerStack.leadingAnchor.constraint(equalTo: picker.contentLayoutGuide.leadingAnchor, constant: 6), pickerStack.trailingAnchor.constraint(equalTo: picker.contentLayoutGuide.trailingAnchor, constant: -6),
            pickerStack.widthAnchor.constraint(equalTo: picker.frameLayoutGuide.widthAnchor, constant: -12),
        ])
        // the panel is on screen first, then the clipboard is read (it may show iOS's paste question)
        DispatchQueue.main.async { [weak self] in self?.sourceChanged() }
    }

    func applyTheme(_ t: KBTheme) { theme = t }

    override func paste(itemProviders: [NSItemProvider]) {
        // a voice message (audio) first — WhatsApp's voice note is an .opus file
        if let found = Self.audioProvider(itemProviders) {
            loadAudio(found.0, type: found.1); return
        }
        guard let p = itemProviders.first(where: { $0.canLoadObject(ofClass: NSString.self) }) else {
            // unknown type: load the bytes and recognise the audio by its header (OggS, ftyp, ID3, RIFF…)
            if let p = itemProviders.first, let t = p.registeredTypeIdentifiers.first(where: { !$0.hasPrefix("public.image") && $0 != "public.url" }) ?? p.registeredTypeIdentifiers.first {
                DispatchQueue.main.async { self.pasteButton.isHidden = true; self.show(note: "🎧 Voice message එක අහනවා…"); self.spinner.startAnimating() }
                let types = p.registeredTypeIdentifiers.joined(separator: ", ")
                let handle: (Data?) -> Void = { [weak self] data in
                    DispatchQueue.main.async {
                        guard let self = self else { return }
                        if let d = data, let e = Self.sniff(d) { self.runVoice(d, ext: e) }
                        else { self.spinner.stopAnimating(); self.show(note: "මේක voice message එකක් විදියට හඳුනගන්න බැරි වුණා. (\(types))", error: true) }
                    }
                }
                if t == UTType.fileURL.identifier {
                    _ = p.loadObject(ofClass: URL.self) { url, _ in handle(url.flatMap { try? Data(contentsOf: $0) }) }
                } else {
                    p.loadDataRepresentation(forTypeIdentifier: t) { d, _ in handle(d) }
                }
                return
            }
            DispatchQueue.main.async { self.show(note: "Copy කරපු දේ text එකක් හෝ voice message එකක් නෙවෙයි.", error: true) }
            return
        }
        _ = p.loadObject(ofClass: NSString.self) { [weak self] obj, _ in
            guard let s = (obj as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty else { return }
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.pasteButton.isHidden = true
                ClipboardStore.shared.add(s)
                self.sourceText = s
                self.run()
            }
        }
    }

    // MARK: voice messages
    private static let audioExts = ["opus", "ogg", "oga", "m4a", "mp4", "aac", "mp3", "mpeg", "wav", "flac", "aiff", "aif", "amr", "webm"]
    private static func isAudio(_ id: String) -> Bool {
        if let t = UTType(id), t.conforms(to: .audio) { return true }
        let l = id.lowercased()
        return ["opus", "ogg", "audio", "m4a", "mp3", "aac", "wav"].contains { l.contains($0) }
    }
    private static func audioProvider(_ ps: [NSItemProvider]) -> (NSItemProvider, String)? {
        for p in ps {
            if let t = p.registeredTypeIdentifiers.first(where: isAudio) { return (p, t) }
            if p.registeredTypeIdentifiers.contains(UTType.fileURL.identifier), let name = p.suggestedName?.lowercased(),
               audioExts.contains((name as NSString).pathExtension) { return (p, UTType.fileURL.identifier) }
        }
        return nil
    }
    private static func ext(forType t: String, name: String?) -> String {
        if let n = name?.lowercased(), audioExts.contains((n as NSString).pathExtension) { return (n as NSString).pathExtension }
        if let e = UTType(t)?.preferredFilenameExtension { return e }
        let l = t.lowercased()
        return l.contains("opus") || l.contains("ogg") ? "ogg" : l.contains("mp3") ? "mp3" : l.contains("wav") ? "wav" : "m4a"
    }

    private func loadAudio(_ p: NSItemProvider, type: String) {
        DispatchQueue.main.async { [weak self] in
            self?.pasteButton.isHidden = true; self?.last = nil
            self?.show(note: "🎧 Voice message එක අහනවා…"); self?.spinner.startAnimating()
        }
        let name = p.suggestedName
        let done: (Data?) -> Void = { [weak self] data in
            DispatchQueue.main.async {
                guard let self = self else { return }
                guard let data = data, !data.isEmpty else { self.spinner.stopAnimating(); self.show(note: "Voice message එක කියවන්න බැරි වුණා.", error: true); return }
                self.runVoice(data, ext: Self.sniff(data) ?? Self.ext(forType: type, name: name))
            }
        }
        if type == UTType.fileURL.identifier {
            _ = p.loadObject(ofClass: URL.self) { url, _ in
                guard let url = url else { done(nil); return }
                let ok = url.startAccessingSecurityScopedResource(); defer { if ok { url.stopAccessingSecurityScopedResource() } }
                done(try? Data(contentsOf: url))
            }
        } else {
            p.loadDataRepresentation(forTypeIdentifier: type) { data, _ in done(data) }
        }
    }

    /// Audio format from the first bytes of the file.
    private static func sniff(_ d: Data) -> String? {
        guard d.count > 12 else { return nil }
        let b = [UInt8](d.prefix(12))
        if b[0...3] == [0x4F, 0x67, 0x67, 0x53] { return "ogg" }                       // OggS (WhatsApp .opus)
        if b[4...7] == [0x66, 0x74, 0x79, 0x70] { return "m4a" }                       // ....ftyp
        if b[0...2] == [0x49, 0x44, 0x33] || (b[0] == 0xFF && b[1] & 0xE0 == 0xE0) { return "mp3" }
        if b[0...3] == [0x52, 0x49, 0x46, 0x46] { return "wav" }                       // RIFF
        if b[0...3] == [0x66, 0x4C, 0x61, 0x43] { return "flac" }
        if b[0...4] == [0x23, 0x21, 0x41, 0x4D, 0x52] { return "amr" }                 // #!AMR
        return nil
    }

    private func runVoice(_ data: Data, ext: String) {
        task?.cancel()
        guard data.count <= 2_200_000 else { spinner.stopAnimating(); show(note: "Voice message එක දිග වැඩියි (විනාඩි 2ක් පමණ උපරිමය).", error: true); return }
        let target = Translator.myLanguage
        Translator.touch(target)
        spinner.startAnimating()
        task = Task { [weak self] in
            do {
                let r = try await Translator.translateVoice(data, mime: Translator.mime(forExtension: ext), to: target)
                await MainActor.run {
                    guard let self = self else { return }
                    self.spinner.stopAnimating()
                    self.sourceText = "🎤 " + (r.transcript ?? "")
                    self.last = r; self.render()
                }
            } catch {
                await MainActor.run { self?.spinner.stopAnimating(); self?.show(note: error.localizedDescription, error: true) }
            }
        }
    }

    /// Something that looks like a voice message is on the clipboard (checking the types doesn't ask "Allow Paste?").
    private var clipboardHasAudio: Bool {
        UIPasteboard.general.types.contains(where: Self.isAudio)
    }
    /// Something other than text is on the clipboard (WhatsApp may copy a voice note as a plain file) — offer Paste.
    private var clipboardHasMedia: Bool {
        let pb = UIPasteboard.general
        return clipboardHasAudio || (!pb.hasStrings && !pb.hasImages && pb.numberOfItems > 0)
    }

    private func updateLangButton() { langButton.setTitle("→ \(Translator.myLanguage.native) ▾", for: .normal) }

    // MARK: source & translate
    @objc private func sourceChanged() {
        guard let kb = kb else { return }
        pasteButton.isHidden = true
        switch source.selectedSegmentIndex {
        case 0:
            // Reading the clipboard ourselves makes iOS ask "Allow Paste?" every time, unless the user turned on
            // Settings → Swift Akuru → Paste from Other Apps → Allow (then "auto save" is ON in our settings).
            if clipboardHasMedia {
                last = nil
                show(note: "🎤 Copy කරපු voice message එක translate කරන්න පහළ Paste ඔබන්න 👇")
                pasteButton.isHidden = false
                return
            }
            if SharedStore.shared[bool: SharedStore.K.clipAuto] {
                sourceText = UIPasteboard.general.string ?? ""
            } else {
                last = nil
                guard UIPasteboard.general.hasStrings else {
                    show(note: Self.howTo)
                    return
                }
                show(note: "Copy කරපු message එක translate කරන්න පහළ Paste ඔබන්න 👇")
                pasteButton.isHidden = false
                return
            }
        case 1: sourceText = kb.textDocumentProxy.selectedText ?? ""
        default: sourceText = kb.textDocumentProxy.documentContextBeforeInput ?? ""
        }
        sourceText = sourceText.trimmingCharacters(in: .whitespacesAndNewlines)
        #if SHOTS
        sourceText = shotClean(sourceText)
        #endif
        last = nil
        guard !sourceText.isEmpty else {
            show(note: Self.howTo)
            return
        }
        run()
    }

    #if SHOTS
    func shotTyped() { source.selectedSegmentIndex = 2; sourceChanged() }
    /// demo video: translate the typed message, then open the reply box
    func shotReply() { reply() }
    #endif

    private static let howTo = "Text message: long-press → Copy කරලා මෙතනට එන්න.\nVoice message: long-press → Forward → ↗ Share → Copy කරලා මෙතනට එන්න."

    private func run() {
        task?.cancel()
        let text = String(sourceText.prefix(4000)), target = Translator.myLanguage
        Translator.touch(target)
        show(note: "")
        spinner.startAnimating()
        task = Task { [weak self] in
            do {
                let r = try await Translator.translate(text, to: target)
                await MainActor.run { self?.spinner.stopAnimating(); self?.last = r; self?.render() }
            } catch {
                await MainActor.run { self?.spinner.stopAnimating(); self?.show(note: error.localizedDescription, error: true) }
            }
        }
    }

    private func show(note: String, error: Bool = false) {
        result.attributedText = NSAttributedString(string: note, attributes: [.font: UIFont.systemFont(ofSize: 14), .foregroundColor: error ? UIColor.systemRed : theme.hint])
    }

    private func render() {
        guard let r = last else { return }
        let out = NSMutableAttributedString()
        let from = r.source?.native ?? (r.sourceName.isEmpty ? "?" : r.sourceName)
        out.append(NSAttributedString(string: "\(from) → \(Translator.myLanguage.native)\n", attributes: [.font: UIFont.systemFont(ofSize: 11, weight: .semibold), .foregroundColor: theme.accent]))
        out.append(NSAttributedString(string: r.translation + "\n", attributes: [.font: UIFont.systemFont(ofSize: 17, weight: .medium), .foregroundColor: theme.keyText]))
        out.append(NSAttributedString(string: sourceText.prefix(300) + (sourceText.count > 300 ? "…" : ""), attributes: [.font: UIFont.systemFont(ofSize: 12), .foregroundColor: theme.hint]))
        result.attributedText = out
        result.setContentOffset(.zero, animated: false)
    }

    // MARK: actions
    @objc private func reply() {
        guard let kb = kb else { return }
        let target = replyTarget
        kb.beginTranslateReply(to: target, context: sourceText)
    }

    private var chosenReply: Translator.Language?
    private var replyTarget: Translator.Language {
        if let c = chosenReply { return c }
        if let s = last?.source, s != Translator.myLanguage { return s }
        return Translator.recent.first { $0 != Translator.myLanguage } ?? Translator.language("en")!
    }

    @objc private func listen() {
        guard let r = last else { return }
        let u = AVSpeechUtterance(string: r.translation)
        u.voice = AVSpeechSynthesisVoice(language: Translator.myLanguage.code)
        Self.speech.stopSpeaking(at: .immediate)
        Self.speech.speak(u)
    }
    @objc private func copyOut() {
        guard let r = last else { return }
        UIPasteboard.general.string = r.translation
        kb?.flash("✓ Copied")
    }
    @objc private func insertOut() {
        guard let r = last else { return }
        kb?.insertFromPanel(r.translation)
        kb?.closePanel()
    }

    // MARK: language picker (last used on top)
    @objc private func pickMine() { openPicker(.mine) }
    @objc private func pickReply() { openPicker(.reply) }

    private func openPicker(_ mode: PickerMode) {
        pickerFor = mode
        pickerStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let title = UILabel()
        title.text = mode == .mine ? "Messages translate කරන්නේ මේ භාෂාවට:" : "Reply එක යවන්නේ මේ භාෂාවෙන්:"
        title.font = .systemFont(ofSize: 12, weight: .semibold)
        title.textColor = theme.hint
        pickerStack.addArrangedSubview(title)
        let current = mode == .mine ? Translator.myLanguage : replyTarget
        var row: UIStackView?
        for (i, l) in Translator.ordered.enumerated() {
            if i % 3 == 0 {
                let r = UIStackView(); r.axis = .horizontal; r.spacing = 6; r.distribution = .fillEqually
                r.heightAnchor.constraint(equalToConstant: 42).isActive = true
                pickerStack.addArrangedSubview(r); row = r
            }
            let b = pill(l.native, theme: theme, filled: l == current, size: 14)
            // the language in its own script + the country in English underneath
            let t = NSMutableAttributedString(string: l.native + "\n", attributes: [.font: UIFont.systemFont(ofSize: 14, weight: .semibold), .foregroundColor: l == current ? UIColor.white : theme.keyText])
            t.append(NSAttributedString(string: l.country, attributes: [.font: UIFont.systemFont(ofSize: 10), .foregroundColor: l == current ? UIColor.white.withAlphaComponent(0.85) : theme.hint]))
            b.setAttributedTitle(t, for: .normal)
            b.titleLabel?.numberOfLines = 2
            b.titleLabel?.textAlignment = .center
            b.titleLabel?.adjustsFontSizeToFitWidth = true
            b.tag = i
            b.addTarget(self, action: #selector(choose(_:)), for: .touchUpInside)
            row?.addArrangedSubview(b)
        }
        if let r = row { while r.arrangedSubviews.count < 3 { r.addArrangedSubview(UIView()) } }
        picker.setContentOffset(.zero, animated: false)
        picker.isHidden = false
    }

    @objc private func choose(_ b: UIButton) {
        let l = Translator.ordered[b.tag]
        picker.isHidden = true
        if pickerFor == .mine {
            Translator.myLanguage = l
            updateLangButton()
            if !sourceText.isEmpty { run() }
        } else {
            Translator.touch(l)
            chosenReply = l
            reply()
        }
    }
}
