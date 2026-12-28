import UIKit

protocol ThemedPanel: AnyObject { func applyTheme(_ t: KBTheme) }

/// The strip above the keys: suggestions, or a toolbar, or a panel title with a back button.
final class SuggestionBar: UIView {
    var theme = KBTheme.named("swift") { didSet { backgroundColor = theme.id == "photo" ? theme.bar : .clear } }
    var onPick: ((String) -> Void)?
    var onTool: ((String) -> Void)?
    var lastEmoji: [String] = []
    private let scroll = UIScrollView()
    private let stack = UIStackView()
    private var items: [String] = []
    private var backAction: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        scroll.showsHorizontalScrollIndicator = false
        scroll.translatesAutoresizingMaskIntoConstraints = false
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .horizontal
        stack.distribution = .fillEqually
        stack.alignment = .fill
        stack.spacing = 2
        addSubview(scroll)
        scroll.addSubview(stack)
        NSLayoutConstraint.activate([
            scroll.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4), scroll.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
            scroll.topAnchor.constraint(equalTo: topAnchor, constant: 4), scroll.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -2),
            stack.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor), stack.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor), stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            stack.heightAnchor.constraint(equalTo: scroll.frameLayoutGuide.heightAnchor),
            stack.widthAnchor.constraint(greaterThanOrEqualTo: scroll.frameLayoutGuide.widthAnchor),
        ])
    }
    required init?(coder: NSCoder) { fatalError() }

    private func clear() {
        statusText = nil
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        scroll.contentOffset = .zero
    }

    func showSuggestions(_ all: [String], primary: Int) {
        // at most 3 suggestions; the highlighted one is always kept
        var list = Array(all.prefix(3)), primary = primary
        if primary >= 3, all.indices.contains(primary) {
            list = [all[primary]] + all.enumerated().filter { $0.offset != primary }.map { $0.element }.prefix(2)
            primary = 0
        }
        clear()
        items = list
        stack.distribution = .fillEqually
        for (i, s) in list.enumerated() {
            let b = UIButton(type: .system)
            b.setTitle(s, for: .normal)
            b.titleLabel?.font = Singlish.isSinhala(s) ? .systemFont(ofSize: 19, weight: i == 0 ? .semibold : .regular) : .systemFont(ofSize: 17, weight: i == primary ? .semibold : .regular)
            b.titleLabel?.lineBreakMode = .byTruncatingTail
            b.setTitleColor(i == primary ? .white : theme.specialText, for: .normal)
            b.backgroundColor = i == primary ? theme.accent : (i == 0 && Singlish.isSinhala(s) ? theme.key.withAlphaComponent(0.55) : .clear)
            b.layer.cornerRadius = 8
            b.tag = i
            b.addTarget(self, action: #selector(tapItem(_:)), for: .touchUpInside)
            let minW = b.widthAnchor.constraint(greaterThanOrEqualToConstant: 60)
            minW.priority = UILayoutPriority(999)
            minW.isActive = true
            stack.addArrangedSubview(b)
        }
    }

    /// Next-word predictions after a space, with a small button on the left that brings back the tools.
    private var toolsAction: (() -> Void)?
    func showPredictions(_ words: [String], tools: @escaping () -> Void) {
        clear()
        items = words
        toolsAction = tools
        stack.distribution = .fill
        let t = UIButton(type: .system)
        t.setImage(SuggestionBar.icon("square.grid.2x2"), for: .normal)
        t.tintColor = theme.specialText
        t.accessibilityLabel = "Tools"
        t.widthAnchor.constraint(equalToConstant: 44).isActive = true
        t.addTarget(self, action: #selector(tapTools), for: .touchUpInside)
        stack.addArrangedSubview(t)
        let inner = UIStackView()
        inner.axis = .horizontal
        inner.distribution = .fillEqually
        inner.spacing = 4
        for (i, s) in words.enumerated() {
            let b = UIButton(type: .system)
            b.setTitle(s, for: .normal)
            b.titleLabel?.font = Singlish.isSinhala(s) ? .systemFont(ofSize: 18) : .systemFont(ofSize: 17)
            b.titleLabel?.lineBreakMode = .byTruncatingTail
            b.setTitleColor(theme.specialText, for: .normal)
            b.backgroundColor = theme.key.withAlphaComponent(0.35)
            b.layer.cornerRadius = 8
            b.tag = i
            b.addTarget(self, action: #selector(tapItem(_:)), for: .touchUpInside)
            inner.addArrangedSubview(b)
        }
        stack.addArrangedSubview(inner)
    }
    @objc private func tapTools() { toolsAction?() }

    @objc private func tapItem(_ b: UIButton) {
        guard items.indices.contains(b.tag) else { return }
        onPick?(items[b.tag])
    }

    /// Slim toolbar (like Android 2.x): logo · ✨ AI · 📋 · 🌐 · අ · ⋯ More · hide. Settings, GIF, Secret Chat and
    /// Private mode live in the ⋯ panel.
    func showToolbar(clipboard: Bool, update: Bool = false, secret: Bool = false, privateOn: Bool = false, voice: Bool = false) {
        clear()
        items = []
        stack.distribution = .fillEqually
        var tools: [(String, String?, String)] = [
            ("logo", nil, ""), ("ai", "sparkles", ""), ("clipboard", clipboard ? "doc.on.clipboard.fill" : "doc.on.clipboard", ""),
            ("translate", "character.bubble", ""),
            ("sinhala", nil, "අ"), ("more", update ? "arrow.down.circle.fill" : "ellipsis.circle", ""), ("hide", "keyboard.chevron.compact.down", ""),
        ]
        if privateOn { tools.insert(("private", "eye.slash.fill", ""), at: 1) }
        if voice { tools.insert(("voice", "mic.fill", ""), at: 1) }   // text dictated in the app is waiting
        for (id, sym, text) in tools {
            let b = UIButton(type: .system)
            if id == "logo" {
                // Swift Akuru logo: long-press opens the app
                b.setImage(UIImage(named: "kblogo")?.withRenderingMode(.alwaysOriginal), for: .normal)
                b.imageView?.contentMode = .scaleAspectFit
                b.imageEdgeInsets = UIEdgeInsets(top: 4, left: 4, bottom: 4, right: 4)   // the logo is shown bigger than the icons
                let lp = UILongPressGestureRecognizer(target: self, action: #selector(longTool(_:)))
                lp.minimumPressDuration = 0.45
                b.addGestureRecognizer(lp)
            } else if let s = sym { b.setImage(SuggestionBar.icon(s), for: .normal) } else {
                b.setTitle(text, for: .normal); b.titleLabel?.font = .systemFont(ofSize: 19, weight: .medium)
            }
            b.tintColor = ((id == "more" && update) || id == "private") ? UIColor.systemOrange : ((id == "ai" || id == "voice" || (id == "translate" && ClipboardStore.shared.pending)) ? theme.accent : theme.specialText)
            b.setTitleColor(theme.specialText, for: .normal)
            b.accessibilityIdentifier = id
            b.accessibilityLabel = id == "voice" ? "Voice typing text insert" : id
            b.addTarget(self, action: #selector(tapTool(_:)), for: .touchUpInside)
            stack.addArrangedSubview(b)
        }
    }

    /// Text is selected: quick Cut / Copy / Paste / Select all / AI / Translate.
    func showSelection(canPaste: Bool) {
        clear()
        items = []
        stack.distribution = .fillEqually
        var tools: [(String, String)] = [("sel.cut", "scissors"), ("sel.copy", "doc.on.doc")]
        if canPaste { tools.append(("sel.paste", "doc.on.clipboard")) }
        tools += [("ai", "sparkles"), ("translate", "character.bubble"), ("sel.done", "xmark")]
        for (id, sym) in tools {
            let b = UIButton(type: .system)
            b.setImage(SuggestionBar.icon(sym), for: .normal)
            b.tintColor = (id == "ai" || id == "translate") ? theme.accent : theme.specialText
            b.accessibilityIdentifier = id
            b.accessibilityLabel = id == "voice" ? "Voice typing text insert" : id
            b.addTarget(self, action: #selector(tapTool(_:)), for: .touchUpInside)
            stack.addArrangedSubview(b)
        }
    }

    /// Every toolbar icon drawn into the same box (the size of the ⚙️ gear), so they all look the same size.
    private static var iconCache: [String: UIImage] = [:]
    static func icon(_ name: String) -> UIImage? {
        if let i = iconCache[name] { return i }
        guard let sym = UIImage(systemName: name, withConfiguration: UIImage.SymbolConfiguration(pointSize: 40, weight: .regular)) else { return nil }
        let box: CGFloat = 22
        let k = min(box / sym.size.width, box / sym.size.height)
        let sz = CGSize(width: sym.size.width * k, height: sym.size.height * k)
        let img = UIGraphicsImageRenderer(size: CGSize(width: box, height: box)).image { _ in
            sym.withTintColor(.black, renderingMode: .alwaysOriginal).draw(in: CGRect(x: (box - sz.width) / 2, y: (box - sz.height) / 2, width: sz.width, height: sz.height))
        }.withRenderingMode(.alwaysTemplate)
        iconCache[name] = img
        return img
    }

    @objc private func tapTool(_ b: UIButton) { if let id = b.accessibilityIdentifier { onTool?(id) } }
    @objc private func longTool(_ g: UILongPressGestureRecognizer) {
        guard g.state == .began, let id = (g.view as? UIButton)?.accessibilityIdentifier else { return }
        onTool?(id + ".long")
    }

    func showTitle(_ title: String, back: @escaping () -> Void) {
        clear()
        items = []
        backAction = back
        stack.distribution = .fill
        let b = UIButton(type: .system)
        b.setImage(UIImage(systemName: "chevron.left"), for: .normal)
        b.setTitle("  ABC", for: .normal)
        b.tintColor = theme.specialText
        b.setTitleColor(theme.specialText, for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 16, weight: .semibold)
        b.addTarget(self, action: #selector(tapBack), for: .touchUpInside)
        b.widthAnchor.constraint(equalToConstant: 90).isActive = true
        let l = UILabel()
        l.text = title
        l.textColor = theme.specialText
        l.font = .systemFont(ofSize: 16, weight: .bold)
        l.textAlignment = .center
        let spacer = UIView()
        spacer.widthAnchor.constraint(equalToConstant: 90).isActive = true
        stack.addArrangedSubview(b); stack.addArrangedSubview(l); stack.addArrangedSubview(spacer)
    }
    @objc private func tapBack() { backAction?() }

    /// A short message that can't be tapped or picked (never typed into the chat).
    private(set) var statusText: String?
    func showStatus(_ text: String) {
        clear()
        items = []
        statusText = text
        stack.distribution = .fill
        let l = UILabel()
        l.text = text
        l.textColor = theme.specialText
        l.font = .systemFont(ofSize: 15, weight: .semibold)
        l.textAlignment = .center
        l.adjustsFontSizeToFitWidth = true
        l.minimumScaleFactor = 0.7
        l.isUserInteractionEnabled = false
        stack.addArrangedSubview(l)
    }
}
