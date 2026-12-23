import UIKit

/// ⋯ More: everything that left the slim toolbar — Private mode, Settings, Emoji, GIF & Stickers, Secret Chat, the app.
final class MorePanel: UIView, ThemedPanel {
    weak var kb: KeyboardViewController?
    private var theme: KBTheme
    private let scroll = UIScrollView()
    private let stack = UIStackView()

    init(kb: KeyboardViewController) {
        self.kb = kb
        theme = kb.theme
        super.init(frame: .zero)
        scroll.translatesAutoresizingMaskIntoConstraints = false
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.spacing = 8
        addSubview(scroll); scroll.addSubview(stack)
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: topAnchor), scroll.bottomAnchor.constraint(equalTo: bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: leadingAnchor), scroll.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 8),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -8),
            stack.leadingAnchor.constraint(equalTo: scroll.frameLayoutGuide.leadingAnchor, constant: 10),
            stack.trailingAnchor.constraint(equalTo: scroll.frameLayoutGuide.trailingAnchor, constant: -10),
        ])
        build()
    }
    required init?(coder: NSCoder) { fatalError() }

    func applyTheme(_ t: KBTheme) { theme = t; stack.arrangedSubviews.forEach { $0.removeFromSuperview() }; build() }

    private func build() {
        guard let kb = kb else { return }
        let st = SharedStore.shared

        // Private mode row
        let row = UIStackView(); row.axis = .horizontal; row.alignment = .center; row.spacing = 10
        let icon = UIImageView(image: UIImage(systemName: st.privateMode ? "eye.slash.fill" : "eye.slash"))
        icon.tintColor = st.privateMode ? .systemOrange : theme.specialText
        icon.widthAnchor.constraint(equalToConstant: 26).isActive = true
        let l = UILabel()
        l.numberOfLines = 2
        l.font = .systemFont(ofSize: 14, weight: .semibold)
        l.textColor = theme.keyText
        l.text = "Private mode\n"
        let sub = NSMutableAttributedString(string: "Private mode\n", attributes: [.font: UIFont.systemFont(ofSize: 15, weight: .semibold), .foregroundColor: theme.keyText])
        sub.append(NSAttributedString(string: "වචන ඉගෙනගන්නේ නැහැ · clipboard save නැහැ · AI/GIF off", attributes: [.font: UIFont.systemFont(ofSize: 11), .foregroundColor: theme.hint]))
        l.attributedText = sub
        let sw = UISwitch(); sw.isOn = st.privateMode; sw.onTintColor = .systemOrange
        sw.addTarget(self, action: #selector(privateSwitched(_:)), for: .valueChanged)
        row.addArrangedSubview(icon); row.addArrangedSubview(l); row.addArrangedSubview(sw)
        row.isLayoutMarginsRelativeArrangement = true
        row.layoutMargins = UIEdgeInsets(top: 6, left: 10, bottom: 6, right: 10)
        row.backgroundColor = theme.key.withAlphaComponent(0.55)
        row.layer.cornerRadius = 12
        row.heightAnchor.constraint(equalToConstant: 54).isActive = true
        stack.addArrangedSubview(row)

        if let u = kb.pendingUpdate {
            let up = pill("⬇️ v\(u.version) ready — app එක open කරන්න", theme: theme, filled: true, size: 13)
            up.backgroundColor = .systemOrange
            up.accessibilityIdentifier = "logo.long"
            up.addTarget(self, action: #selector(tile(_:)), for: .touchUpInside)
            up.heightAnchor.constraint(equalToConstant: 36).isActive = true
            stack.addArrangedSubview(up)
        }

        var tiles: [(String, String, String)] = [
            ("settings", "gearshape", "Settings"),
            ("emoji", "face.smiling", "Emoji"),
            ("gif", "photo.on.rectangle.angled", "GIF & Stickers"),
            ("clipboard", "doc.on.clipboard", "Clipboard"),
        ]
        if kb.hasFullAccess && ChatService.signedInHint && kb.draft == nil { tiles.append(("secret", "lock", "Secret Chat")) }
        tiles.append(("logo.long", "app.badge", "Swift Akuru app"))

        var line: UIStackView?
        for (i, t) in tiles.enumerated() {
            if i % 3 == 0 {
                let r = UIStackView(); r.axis = .horizontal; r.spacing = 8; r.distribution = .fillEqually
                r.heightAnchor.constraint(equalToConstant: 64).isActive = true
                stack.addArrangedSubview(r); line = r
            }
            line?.addArrangedSubview(makeTile(t.0, t.1, t.2))
        }
        if let r = line, r.arrangedSubviews.count < 3 {
            for _ in r.arrangedSubviews.count..<3 { r.addArrangedSubview(UIView()) }
        }
    }

    private func makeTile(_ id: String, _ sym: String, _ title: String) -> UIButton {
        let b = UIButton(type: .system)
        b.backgroundColor = theme.key.withAlphaComponent(0.55)
        b.layer.cornerRadius = 12
        b.tintColor = theme.accent
        var cfg = UIButton.Configuration.plain()
        cfg.image = UIImage(systemName: sym, withConfiguration: UIImage.SymbolConfiguration(pointSize: 18, weight: .medium))
        cfg.imagePlacement = .top
        cfg.imagePadding = 5
        cfg.attributedTitle = AttributedString(title, attributes: AttributeContainer([.font: UIFont.systemFont(ofSize: 12, weight: .medium), .foregroundColor: theme.keyText]))
        b.configuration = cfg
        b.accessibilityIdentifier = id
        b.addTarget(self, action: #selector(tile(_:)), for: .touchUpInside)
        return b
    }

    @objc private func tile(_ b: UIButton) {
        guard let id = b.accessibilityIdentifier, let kb = kb else { return }
        kb.feedbackTick()
        if id == "gif" {
            if SharedStore.shared.privateMode { kb.flash("🕶️ Private mode ON — GIF off"); return }
            kb.showPanel(GifPanel(kb: kb, mode: .gif)); return
        }
        kb.tool(id)
    }

    @objc private func privateSwitched(_ sw: UISwitch) {
        SharedStore.shared.privateMode = sw.isOn
        kb?.feedbackTick()
        kb?.applySettings()
        kb?.flash(sw.isOn ? "🕶️ Private mode ON" : "Private mode OFF")
        applyTheme(theme)
    }
}
