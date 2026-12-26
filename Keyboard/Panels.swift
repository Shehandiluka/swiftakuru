import UIKit

// MARK: - helpers
func pill(_ title: String, theme t: KBTheme, filled: Bool = false, size: CGFloat = 14) -> UIButton {
    let b = UIButton(type: .system)
    b.setTitle(title, for: .normal)
    b.titleLabel?.font = .systemFont(ofSize: size, weight: .semibold)
    b.setTitleColor(filled ? .white : t.keyText, for: .normal)
    b.backgroundColor = filled ? t.accent : t.key
    b.layer.cornerRadius = 10
    b.contentEdgeInsets = UIEdgeInsets(top: 6, left: 12, bottom: 6, right: 12)
    return b
}

func infoLabel(_ text: String, theme t: KBTheme) -> UILabel {
    let l = UILabel()
    l.text = text
    l.numberOfLines = 0
    l.textAlignment = .center
    l.font = .systemFont(ofSize: 14)
    l.textColor = t.specialText
    return l
}

func fullAccessMessage(_ t: KBTheme) -> UILabel {
    infoLabel("මේ feature එකට \"Allow Full Access\" ඕන.\nSettings → General → Keyboard → Keyboards → Swift Akuru → Allow Full Access ON කරන්න.\n(ඔයා type කරන දේවල් අපි කොහෙවත් යවන්නේ නැහැ — AI එකට යවන්නේ ඔයා AI button එක ඔබපු text එක විතරයි.)", theme: t)
}

// MARK: - Emoji
/// iPhone-style emoji picker: search bar, one continuous scroll (Frequently Used + categories with headers),
/// and a bottom bar with ABC, category icons that jump/track the scroll, and a repeating delete key.
final class EmojiPanel: UIView, ThemedPanel, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    weak var kb: KeyboardViewController?
    private var theme: KBTheme
    private var sections: [(name: String, cat: Int, emojis: [String])] = []   // cat: 0 = recents, 1... = EmojiData.categories
    private let layout = UICollectionViewFlowLayout()
    private var grid: UICollectionView!
    private let browse = UIView()
    private let searchBar = UIButton(type: .custom)
    private let gifButton = UIButton(type: .custom)
    private let stickerButton = UIButton(type: .custom)
    private let bottom = UIStackView()
    private var catButtons: [UIButton] = []
    private var currentCat = -1
    private var deleteTimer: Timer?
    private var lastWidth: CGFloat = 0

    // search mode
    private let searchView = UIView()
    private let field = UIView()
    private let queryLabel = UILabel()
    private let resultsLayout = UICollectionViewFlowLayout()
    private var resultsView: UICollectionView!
    private let emptyLabel = UILabel()
    private var results: [String] = []
    private var query = ""

    private static let symbols = ["clock", "face.smiling", "hand.raised", "heart", "pawprint", "fork.knife", "soccerball", "car", "lightbulb", "flag"]

    init(kb: KeyboardViewController) {
        self.kb = kb
        theme = kb.theme
        super.init(frame: .zero)
        buildSections()
        buildBrowse()
        buildSearch()
        searchView.isHidden = true
    }
    required init?(coder: NSCoder) { fatalError() }

    private func buildSections() {
        sections = []
        let recent = SharedStore.shared.recentEmoji
        if !recent.isEmpty { sections.append(("FREQUENTLY USED", 0, recent)) }
        for (i, c) in EmojiData.categories.enumerated() { sections.append((c.name.uppercased(), i + 1, c.emojis)) }
    }

    // MARK: browse
    private func buildBrowse() {
        browse.translatesAutoresizingMaskIntoConstraints = false
        addSubview(browse)
        pin(browse, to: self)

        // search bar
        searchBar.translatesAutoresizingMaskIntoConstraints = false
        searchBar.layer.cornerRadius = 10
        searchBar.contentHorizontalAlignment = .left
        searchBar.titleLabel?.font = .systemFont(ofSize: 16)
        searchBar.setTitle("  Search Emoji", for: .normal)
        searchBar.setImage(UIImage(systemName: "magnifyingglass", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .medium)), for: .normal)
        searchBar.contentEdgeInsets = UIEdgeInsets(top: 0, left: 12, bottom: 0, right: 12)
        searchBar.addTarget(self, action: #selector(openSearch), for: .touchUpInside)
        browse.addSubview(searchBar)
        gifButton.setTitle("GIF", for: .normal)
        gifButton.titleLabel?.font = .systemFont(ofSize: 13, weight: .heavy)
        gifButton.layer.cornerRadius = 8
        gifButton.accessibilityLabel = "GIFs"
        gifButton.addTarget(self, action: #selector(openGifs), for: .touchUpInside)
        stickerButton.setTitle("ස්ටිකර්", for: .normal)
        stickerButton.titleLabel?.font = .systemFont(ofSize: 13, weight: .bold)
        stickerButton.layer.cornerRadius = 8
        stickerButton.accessibilityLabel = "Sinhala stickers"
        stickerButton.addTarget(self, action: #selector(openStickers), for: .touchUpInside)
        for b in [gifButton, stickerButton] { b.translatesAutoresizingMaskIntoConstraints = false; browse.addSubview(b) }

        // grid
        layout.scrollDirection = .vertical
        layout.minimumInteritemSpacing = 0
        layout.minimumLineSpacing = 0
        layout.sectionInset = UIEdgeInsets(top: 0, left: 6, bottom: 8, right: 6)
        grid = UICollectionView(frame: .zero, collectionViewLayout: layout)
        grid.backgroundColor = .clear
        grid.showsVerticalScrollIndicator = false
        grid.register(EmojiCell.self, forCellWithReuseIdentifier: "e")
        grid.register(EmojiHeader.self, forSupplementaryViewOfKind: UICollectionView.elementKindSectionHeader, withReuseIdentifier: "h")
        grid.dataSource = self
        grid.delegate = self
        grid.translatesAutoresizingMaskIntoConstraints = false
        browse.addSubview(grid)
        let lp = UILongPressGestureRecognizer(target: self, action: #selector(longPress(_:)))
        lp.minimumPressDuration = 0.35
        grid.addGestureRecognizer(lp)

        // bottom bar: ABC · categories · delete
        bottom.axis = .horizontal
        bottom.alignment = .center
        bottom.distribution = .fill
        bottom.spacing = 0
        bottom.translatesAutoresizingMaskIntoConstraints = false
        browse.addSubview(bottom)

        let abc = UIButton(type: .system)
        abc.setTitle("ABC", for: .normal)
        abc.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        abc.addTarget(self, action: #selector(backToLetters), for: .touchUpInside)
        abc.widthAnchor.constraint(equalToConstant: 46).isActive = true
        bottom.addArrangedSubview(abc)

        let cats = UIStackView()
        cats.axis = .horizontal
        cats.distribution = .fillEqually
        for (i, sym) in Self.symbols.enumerated() {
            let b = UIButton(type: .system)
            b.setImage(UIImage(systemName: sym, withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .regular)), for: .normal)
            b.tag = i
            b.layer.cornerRadius = 14
            b.heightAnchor.constraint(equalToConstant: 28).isActive = true
            b.addTarget(self, action: #selector(tapCat(_:)), for: .touchUpInside)
            b.accessibilityLabel = i == 0 ? "Frequently used" : EmojiData.categories[i - 1].name
            catButtons.append(b)
            cats.addArrangedSubview(b)
        }
        bottom.addArrangedSubview(cats)

        let del = UIButton(type: .system)
        del.setImage(UIImage(systemName: "delete.left", withConfiguration: UIImage.SymbolConfiguration(pointSize: 17, weight: .regular)), for: .normal)
        del.widthAnchor.constraint(equalToConstant: 46).isActive = true
        del.accessibilityLabel = "Delete"
        del.addTarget(self, action: #selector(deleteDown), for: .touchDown)
        del.addTarget(self, action: #selector(deleteUp), for: [.touchUpInside, .touchUpOutside, .touchCancel])
        bottom.addArrangedSubview(del)

        NSLayoutConstraint.activate([
            searchBar.topAnchor.constraint(equalTo: browse.topAnchor, constant: 4),
            searchBar.leadingAnchor.constraint(equalTo: browse.leadingAnchor, constant: 8),
            searchBar.trailingAnchor.constraint(equalTo: gifButton.leadingAnchor, constant: -6),
            searchBar.heightAnchor.constraint(equalToConstant: 34),
            gifButton.centerYAnchor.constraint(equalTo: searchBar.centerYAnchor),
            gifButton.widthAnchor.constraint(equalToConstant: 44), gifButton.heightAnchor.constraint(equalToConstant: 30),
            stickerButton.leadingAnchor.constraint(equalTo: gifButton.trailingAnchor, constant: 6),
            stickerButton.trailingAnchor.constraint(equalTo: browse.trailingAnchor, constant: -8),
            stickerButton.centerYAnchor.constraint(equalTo: searchBar.centerYAnchor),
            stickerButton.widthAnchor.constraint(equalToConstant: 60), stickerButton.heightAnchor.constraint(equalToConstant: 30),
            grid.topAnchor.constraint(equalTo: searchBar.bottomAnchor, constant: 2),
            grid.leadingAnchor.constraint(equalTo: browse.leadingAnchor),
            grid.trailingAnchor.constraint(equalTo: browse.trailingAnchor),
            grid.bottomAnchor.constraint(equalTo: bottom.topAnchor),
            bottom.leadingAnchor.constraint(equalTo: browse.leadingAnchor, constant: 2),
            bottom.trailingAnchor.constraint(equalTo: browse.trailingAnchor, constant: -2),
            bottom.bottomAnchor.constraint(equalTo: browse.bottomAnchor, constant: -2),
            bottom.heightAnchor.constraint(equalToConstant: 36),
        ])
        applyColors()
        highlight(sections.first?.cat ?? 1)
    }

    private func pin(_ v: UIView, to p: UIView) {
        NSLayoutConstraint.activate([
            v.topAnchor.constraint(equalTo: p.topAnchor), v.bottomAnchor.constraint(equalTo: p.bottomAnchor),
            v.leadingAnchor.constraint(equalTo: p.leadingAnchor), v.trailingAnchor.constraint(equalTo: p.trailingAnchor),
        ])
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let w = grid.bounds.width
        guard w > 0, abs(w - lastWidth) > 0.5 else { return }
        lastWidth = w
        let cols: CGFloat = w > 560 ? 12 : 8
        let side = floor((w - 12) / cols)
        layout.itemSize = CGSize(width: side, height: side)
        layout.headerReferenceSize = CGSize(width: w, height: 24)
        layout.invalidateLayout()
        grid.reloadData()
    }

    func applyTheme(_ t: KBTheme) { theme = t; applyColors(); grid.reloadData(); resultsView.reloadData() }

    private func applyColors() {
        let fieldBg = theme.dark ? UIColor.white.withAlphaComponent(0.1) : UIColor.black.withAlphaComponent(0.07)
        searchBar.backgroundColor = fieldBg
        searchBar.tintColor = theme.hint
        searchBar.setTitleColor(theme.hint, for: .normal)
        for b in [gifButton, stickerButton] { b.backgroundColor = fieldBg; b.setTitleColor(theme.specialText, for: .normal) }
        field.backgroundColor = fieldBg
        queryLabel.textColor = theme.keyText
        emptyLabel.textColor = theme.hint
        for v in bottom.arrangedSubviews { v.tintColor = theme.specialText }
        catButtons.forEach { $0.tintColor = theme.specialText }
        highlight(currentCat)
        for row in keyRows { for b in row { styleKey(b) } }
    }

    private func highlight(_ cat: Int) {
        currentCat = cat
        let sel = theme.dark ? UIColor.white.withAlphaComponent(0.16) : UIColor.black.withAlphaComponent(0.1)
        for b in catButtons { b.backgroundColor = b.tag == cat ? sel : .clear }
    }

    @objc private func tapCat(_ b: UIButton) {
        kb?.feedbackTick()
        guard let s = sections.firstIndex(where: { $0.cat == b.tag }) else { return }
        highlight(b.tag)
        grid.layoutIfNeeded()
        if let a = layout.layoutAttributesForSupplementaryView(ofKind: UICollectionView.elementKindSectionHeader, at: IndexPath(item: 0, section: s)) {
            let maxY = max(0, grid.contentSize.height - grid.bounds.height)
            grid.setContentOffset(CGPoint(x: 0, y: min(a.frame.minY, maxY)), animated: false)
        }
    }

    func scrollViewDidScroll(_ sv: UIScrollView) {
        guard sv === grid, sv.isTracking || sv.isDecelerating || sv.isDragging else { return }
        let p = CGPoint(x: 20, y: sv.contentOffset.y + 30)
        if let ip = grid.indexPathForItem(at: p) ?? grid.indexPathsForVisibleItems.min(), ip.section < sections.count {
            let c = sections[ip.section].cat
            if c != currentCat { highlight(c) }
        }
    }

    @objc private func openGifs() { kb?.feedbackTick(); if let kb = kb { kb.showPanel(GifPanel(kb: kb, mode: .gif)) } }
    @objc private func openStickers() { kb?.feedbackTick(); if let kb = kb { kb.showPanel(GifPanel(kb: kb, mode: .stickers)) } }

    @objc private func backToLetters() { kb?.feedbackTick(); kb?.closePanel() }

    @objc private func deleteDown() {
        deleteOnce()
        deleteTimer?.invalidate()
        deleteTimer = Timer.scheduledTimer(withTimeInterval: 0.45, repeats: false) { [weak self] _ in
            self?.deleteTimer = Timer.scheduledTimer(withTimeInterval: 0.09, repeats: true) { [weak self] _ in self?.deleteOnce() }
        }
    }
    @objc private func deleteUp() { deleteTimer?.invalidate(); deleteTimer = nil }
    private func deleteOnce() { kb?.textDocumentProxy.deleteBackward(); kb?.feedbackTick() }

    private func pick(_ e: String) {
        kb?.insertFromPanel(e)
        kb?.feedbackTick()
        var r = SharedStore.shared.recentEmoji
        r.removeAll { $0 == e }
        r.insert(e, at: 0)
        SharedStore.shared.recentEmoji = r
    }

    // MARK: collection views
    func numberOfSections(in cv: UICollectionView) -> Int { cv === grid ? sections.count : 1 }
    func collectionView(_ cv: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        cv === grid ? sections[section].emojis.count : results.count
    }
    func collectionView(_ cv: UICollectionView, cellForItemAt ip: IndexPath) -> UICollectionViewCell {
        let c = cv.dequeueReusableCell(withReuseIdentifier: "e", for: ip) as! EmojiCell
        if cv === grid {
            c.label.text = toned(sections[ip.section].emojis[ip.item])
            c.label.font = .systemFont(ofSize: floor(layout.itemSize.width * 0.74))
        } else {
            c.label.text = results[ip.item]
            c.label.font = .systemFont(ofSize: 30)
        }
        return c
    }
    func collectionView(_ cv: UICollectionView, viewForSupplementaryElementOfKind kind: String, at ip: IndexPath) -> UICollectionReusableView {
        let h = cv.dequeueReusableSupplementaryView(ofKind: kind, withReuseIdentifier: "h", for: ip) as! EmojiHeader
        h.label.text = sections[ip.section].name
        h.label.textColor = theme.hint
        return h
    }
    func collectionView(_ cv: UICollectionView, didSelectItemAt ip: IndexPath) {
        pick(cv === grid ? toned(sections[ip.section].emojis[ip.item]) : toned(results[ip.item]))
    }

    // MARK: skin tones — long-press an emoji that has them; the choice is remembered for that emoji
    private var tonePopup: UIView?
    private static func base(_ e: String) -> String {
        String(String.UnicodeScalarView(e.unicodeScalars.filter { !(0x1F3FB...0x1F3FF).contains($0.value) }))
    }
    private static func toneBase(_ e: String) -> String? {
        if EmojiNames.tones[e] != nil { return e }
        let b = base(e)
        if EmojiNames.tones[b] != nil { return b }
        let withVS = b.unicodeScalars.count == 1 ? b + "\u{FE0F}" : b
        return EmojiNames.tones[withVS] != nil ? withVS : nil
    }
    private func toned(_ e: String) -> String {
        guard EmojiNames.tones[e] != nil, let m = SharedStore.shared.defaults.dictionary(forKey: SharedStore.K.skinTone) as? [String: String], let v = m[e] else { return e }
        return v
    }
    @objc private func longPress(_ g: UILongPressGestureRecognizer) {
        guard g.state == .began, let ip = grid.indexPathForItem(at: g.location(in: grid)), let cell = grid.cellForItem(at: ip) else { return }
        guard let b = Self.toneBase(sections[ip.section].emojis[ip.item]), let variants = EmojiNames.tones[b] else { return }
        kb?.feedbackTick()
        showTones(base: b, options: [b] + variants, over: cell.convert(cell.bounds, to: self))
    }
    private func showTones(base: String, options: [String], over r: CGRect) {
        tonePopup?.removeFromSuperview()
        let shade = UIControl(frame: bounds)
        shade.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        shade.addTarget(self, action: #selector(hideTones), for: .touchUpInside)
        let box = UIStackView()
        box.axis = .horizontal
        box.distribution = .fillEqually
        box.spacing = 2
        box.isLayoutMarginsRelativeArrangement = true
        box.layoutMargins = UIEdgeInsets(top: 4, left: 6, bottom: 4, right: 6)
        box.backgroundColor = theme.dark ? UIColor(white: 0.22, alpha: 1) : .white
        box.layer.cornerRadius = 12
        box.layer.shadowColor = UIColor.black.cgColor
        box.layer.shadowOpacity = 0.35
        box.layer.shadowRadius = 8
        box.layer.shadowOffset = CGSize(width: 0, height: 3)
        for o in options {
            let btn = UIButton(type: .system)
            btn.setTitle(o, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 30)
            btn.accessibilityValue = base
            btn.addTarget(self, action: #selector(pickTone(_:)), for: .touchUpInside)
            box.addArrangedSubview(btn)
        }
        let w = min(bounds.width - 12, CGFloat(options.count) * 46 + 12), h: CGFloat = 52
        var x = r.midX - w / 2
        x = max(6, min(x, bounds.width - w - 6))
        let y = max(2, r.minY - h - 4)
        box.frame = CGRect(x: x, y: y, width: w, height: h)
        shade.addSubview(box)
        addSubview(shade)
        tonePopup = shade
    }
    @objc private func hideTones() { tonePopup?.removeFromSuperview(); tonePopup = nil }
    @objc private func pickTone(_ b: UIButton) {
        guard let e = b.currentTitle, let base = b.accessibilityValue else { return }
        var m = (SharedStore.shared.defaults.dictionary(forKey: SharedStore.K.skinTone) as? [String: String]) ?? [:]
        if e == base { m.removeValue(forKey: base) } else { m[base] = e }
        SharedStore.shared.defaults.set(m, forKey: SharedStore.K.skinTone)
        hideTones()
        pick(e)
        grid.reloadData()
    }

    // MARK: search mode — the panel shows its own small keyboard that types into the search field
    private var keyRows: [[UIButton]] = []

    private func buildSearch() {
        searchView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(searchView)
        pin(searchView, to: self)

        field.layer.cornerRadius = 10
        field.translatesAutoresizingMaskIntoConstraints = false
        let glass = UIImageView(image: UIImage(systemName: "magnifyingglass", withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .medium)))
        glass.tintColor = theme.hint
        glass.translatesAutoresizingMaskIntoConstraints = false
        queryLabel.font = .systemFont(ofSize: 16)
        queryLabel.translatesAutoresizingMaskIntoConstraints = false
        let close = UIButton(type: .system)
        close.setImage(UIImage(systemName: "xmark.circle.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 16)), for: .normal)
        close.tintColor = theme.hint
        close.accessibilityLabel = "Close search"
        close.addTarget(self, action: #selector(closeSearch), for: .touchUpInside)
        close.translatesAutoresizingMaskIntoConstraints = false
        field.addSubview(glass); field.addSubview(queryLabel); field.addSubview(close)
        searchView.addSubview(field)

        resultsLayout.scrollDirection = .horizontal
        resultsLayout.itemSize = CGSize(width: 44, height: 44)
        resultsLayout.minimumLineSpacing = 0
        resultsLayout.sectionInset = UIEdgeInsets(top: 0, left: 6, bottom: 0, right: 6)
        resultsView = UICollectionView(frame: .zero, collectionViewLayout: resultsLayout)
        resultsView.backgroundColor = .clear
        resultsView.showsHorizontalScrollIndicator = false
        resultsView.register(EmojiCell.self, forCellWithReuseIdentifier: "e")
        resultsView.dataSource = self
        resultsView.delegate = self
        resultsView.translatesAutoresizingMaskIntoConstraints = false
        searchView.addSubview(resultsView)

        emptyLabel.text = "No emoji found"
        emptyLabel.font = .systemFont(ofSize: 14)
        emptyLabel.textAlignment = .center
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        searchView.addSubview(emptyLabel)

        let rows = UIStackView()
        rows.axis = .vertical
        rows.distribution = .fillEqually
        rows.spacing = 6
        rows.translatesAutoresizingMaskIntoConstraints = false
        searchView.addSubview(rows)
        let letters = ["qwertyuiop", "asdfghjkl", "zxcvbnm"]
        for (ri, line) in letters.enumerated() {
            let row = UIStackView()
            row.axis = .horizontal
            row.distribution = .fillEqually
            row.spacing = 5
            row.isLayoutMarginsRelativeArrangement = true
            let inset: CGFloat = ri == 0 ? 3 : (ri == 1 ? 20 : 38)
            row.layoutMargins = UIEdgeInsets(top: 0, left: inset, bottom: 0, right: inset)
            var btns: [UIButton] = []
            for ch in line {
                let b = UIButton(type: .custom)
                b.setTitle(String(ch), for: .normal)
                b.titleLabel?.font = .systemFont(ofSize: 19)
                b.addTarget(self, action: #selector(typeKey(_:)), for: .touchUpInside)
                row.addArrangedSubview(b); btns.append(b)
            }
            keyRows.append(btns)
            rows.addArrangedSubview(row)
        }
        let last = UIStackView()
        last.axis = .horizontal
        last.spacing = 6
        last.isLayoutMarginsRelativeArrangement = true
        last.layoutMargins = UIEdgeInsets(top: 0, left: 3, bottom: 0, right: 3)
        let done = UIButton(type: .custom); done.setTitle("Emoji", for: .normal); done.titleLabel?.font = .systemFont(ofSize: 15, weight: .medium)
        done.addTarget(self, action: #selector(closeSearch), for: .touchUpInside)
        let space = UIButton(type: .custom); space.setTitle("space", for: .normal); space.titleLabel?.font = .systemFont(ofSize: 15)
        space.addTarget(self, action: #selector(typeSpace), for: .touchUpInside)
        let back = UIButton(type: .custom); back.setImage(UIImage(systemName: "delete.left", withConfiguration: UIImage.SymbolConfiguration(pointSize: 16)), for: .normal)
        back.addTarget(self, action: #selector(searchBackspace), for: .touchUpInside)
        done.widthAnchor.constraint(equalToConstant: 72).isActive = true
        back.widthAnchor.constraint(equalToConstant: 56).isActive = true
        [done, space, back].forEach { last.addArrangedSubview($0) }
        keyRows.append([done, space, back])
        rows.addArrangedSubview(last)

        NSLayoutConstraint.activate([
            field.topAnchor.constraint(equalTo: searchView.topAnchor, constant: 4),
            field.leadingAnchor.constraint(equalTo: searchView.leadingAnchor, constant: 8),
            field.trailingAnchor.constraint(equalTo: searchView.trailingAnchor, constant: -8),
            field.heightAnchor.constraint(equalToConstant: 34),
            glass.leadingAnchor.constraint(equalTo: field.leadingAnchor, constant: 10),
            glass.centerYAnchor.constraint(equalTo: field.centerYAnchor),
            queryLabel.leadingAnchor.constraint(equalTo: glass.trailingAnchor, constant: 8),
            queryLabel.centerYAnchor.constraint(equalTo: field.centerYAnchor),
            queryLabel.trailingAnchor.constraint(lessThanOrEqualTo: close.leadingAnchor, constant: -6),
            close.trailingAnchor.constraint(equalTo: field.trailingAnchor, constant: -6),
            close.centerYAnchor.constraint(equalTo: field.centerYAnchor),
            close.widthAnchor.constraint(equalToConstant: 30),
            resultsView.topAnchor.constraint(equalTo: field.bottomAnchor, constant: 2),
            resultsView.leadingAnchor.constraint(equalTo: searchView.leadingAnchor),
            resultsView.trailingAnchor.constraint(equalTo: searchView.trailingAnchor),
            resultsView.heightAnchor.constraint(equalToConstant: 46),
            emptyLabel.centerXAnchor.constraint(equalTo: resultsView.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: resultsView.centerYAnchor),
            rows.topAnchor.constraint(equalTo: resultsView.bottomAnchor, constant: 2),
            rows.leadingAnchor.constraint(equalTo: searchView.leadingAnchor),
            rows.trailingAnchor.constraint(equalTo: searchView.trailingAnchor),
            rows.bottomAnchor.constraint(equalTo: searchView.bottomAnchor, constant: -4),
        ])
        for row in keyRows { for b in row { styleKey(b) } }
        updateSearch()
    }

    private func styleKey(_ b: UIButton) {
        let special = b.currentTitle == nil || b.currentTitle == "Emoji"
        b.backgroundColor = special ? theme.special : theme.key
        b.setTitleColor(special ? theme.specialText : theme.keyText, for: .normal)
        b.tintColor = theme.specialText
        b.layer.cornerRadius = 6
    }

    @objc private func openSearch() {
        kb?.feedbackTick()
        query = ""
        updateSearch()
        browse.isHidden = true
        searchView.isHidden = false
    }
    @objc private func closeSearch() {
        kb?.feedbackTick()
        searchView.isHidden = true
        browse.isHidden = false
        // show what was just picked under Frequently Used
        let hadRecents = sections.first?.cat == 0
        buildSections()
        grid.reloadData()
        if !hadRecents, sections.first?.cat == 0 { highlight(0) }
    }
    @objc private func typeKey(_ b: UIButton) { guard let t = b.currentTitle else { return }; kb?.feedbackTick(); query += t; updateSearch() }
    @objc private func typeSpace() { kb?.feedbackTick(); if !query.isEmpty, !query.hasSuffix(" ") { query += " "; updateSearch() } }
    @objc private func searchBackspace() { kb?.feedbackTick(); if !query.isEmpty { query.removeLast(); updateSearch() } }

    private func updateSearch() {
        let q = query.trimmingCharacters(in: .whitespaces)
        if q.isEmpty {
            queryLabel.text = "Search Emoji"
            queryLabel.textColor = theme.hint
            results = Array(SharedStore.shared.recentEmoji.prefix(30))
        } else {
            queryLabel.text = query + "▏"
            queryLabel.textColor = theme.keyText
            results = EmojiData.search(q)
        }
        emptyLabel.isHidden = !(results.isEmpty && !q.isEmpty)
        resultsView?.reloadData()
        resultsView?.setContentOffset(.zero, animated: false)
    }
}

final class EmojiCell: UICollectionViewCell {
    let label = UILabel()
    override init(frame: CGRect) {
        super.init(frame: frame)
        label.font = .systemFont(ofSize: 30)
        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.6
        label.frame = contentView.bounds
        label.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        contentView.addSubview(label)
    }
    required init?(coder: NSCoder) { fatalError() }
    override var isHighlighted: Bool { didSet { contentView.transform = isHighlighted ? CGAffineTransform(scaleX: 1.18, y: 1.18) : .identity } }
}

final class EmojiHeader: UICollectionReusableView {
    let label = UILabel()
    override init(frame: CGRect) {
        super.init(frame: frame)
        label.font = .systemFont(ofSize: 11, weight: .semibold)
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            label.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4),
        ])
    }
    required init?(coder: NSCoder) { fatalError() }
}

// MARK: - Clipboard
final class ClipboardPanel: UIView, ThemedPanel, UITableViewDataSource, UITableViewDelegate {
    weak var kb: KeyboardViewController?
    private var theme: KBTheme
    private let table = UITableView(frame: .zero, style: .plain)
    private var items: [ClipboardStore.Item] = []

    init(kb: KeyboardViewController) {
        self.kb = kb
        theme = kb.theme
        super.init(frame: .zero)
        guard kb.hasFullAccess else { addCentered(fullAccessMessage(theme)); return }
        items = ClipboardStore.shared.sorted
        table.backgroundColor = .clear
        table.separatorColor = theme.special
        table.dataSource = self
        table.delegate = self
        table.rowHeight = 52
        table.translatesAutoresizingMaskIntoConstraints = false
        let clear = pill("Clear", theme: theme, size: 13)
        clear.addTarget(self, action: #selector(clearAll), for: .touchUpInside)
        clear.translatesAutoresizingMaskIntoConstraints = false
        let hint = UILabel()
        hint.text = "Tap = paste · swipe ← = pin / delete"
        hint.font = .systemFont(ofSize: 12)
        hint.textColor = theme.hint
        hint.translatesAutoresizingMaskIntoConstraints = false
        addSubview(table); addSubview(clear); addSubview(hint)
        NSLayoutConstraint.activate([
            hint.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12), hint.centerYAnchor.constraint(equalTo: clear.centerYAnchor),
            clear.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8), clear.topAnchor.constraint(equalTo: topAnchor, constant: 2),
            table.topAnchor.constraint(equalTo: clear.bottomAnchor, constant: 2), table.leadingAnchor.constraint(equalTo: leadingAnchor),
            table.trailingAnchor.constraint(equalTo: trailingAnchor), table.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
        let empty = infoLabel("Copy කරපු දේවල් මෙතන save වෙනවා.\nමොනවා හරි copy කරලා බලන්න.", theme: theme)
        if items.isEmpty { addCentered(empty) }
        // the user opened the clipboard, so read the new copy now — after the panel is on screen
        DispatchQueue.main.async { [weak self] in
            guard let self = self, ClipboardStore.shared.capture(userInitiated: true) else { return }
            self.items = ClipboardStore.shared.sorted
            empty.removeFromSuperview()
            self.table.reloadData()
        }
    }
    required init?(coder: NSCoder) { fatalError() }

    private func addCentered(_ l: UILabel) {
        l.translatesAutoresizingMaskIntoConstraints = false
        addSubview(l)
        NSLayoutConstraint.activate([l.centerXAnchor.constraint(equalTo: centerXAnchor), l.centerYAnchor.constraint(equalTo: centerYAnchor), l.widthAnchor.constraint(equalTo: widthAnchor, constant: -32)])
    }

    func applyTheme(_ t: KBTheme) { theme = t; table.reloadData() }

    @objc private func clearAll() { ClipboardStore.shared.clearUnpinned(); items = ClipboardStore.shared.sorted; table.reloadData() }

    func tableView(_ tv: UITableView, numberOfRowsInSection section: Int) -> Int { items.count }
    func tableView(_ tv: UITableView, cellForRowAt ip: IndexPath) -> UITableViewCell {
        let c = tv.dequeueReusableCell(withIdentifier: "c") ?? UITableViewCell(style: .default, reuseIdentifier: "c")
        let it = items[ip.row]
        c.backgroundColor = .clear
        c.textLabel?.text = (it.pinned ? "📌 " : "") + it.text.replacingOccurrences(of: "\n", with: " ")
        c.textLabel?.numberOfLines = 2
        c.textLabel?.font = .systemFont(ofSize: 15)
        c.textLabel?.textColor = theme.keyText
        c.selectedBackgroundView = UIView()
        c.selectedBackgroundView?.backgroundColor = theme.key
        return c
    }
    func tableView(_ tv: UITableView, didSelectRowAt ip: IndexPath) {
        tv.deselectRow(at: ip, animated: true)
        kb?.insertFromPanel(items[ip.row].text)
        kb?.feedbackTick()
    }
    func tableView(_ tv: UITableView, trailingSwipeActionsConfigurationForRowAt ip: IndexPath) -> UISwipeActionsConfiguration? {
        let it = items[ip.row]
        let del = UIContextualAction(style: .destructive, title: "Delete") { [weak self] _, _, done in
            ClipboardStore.shared.remove(it.text)
            self?.items = ClipboardStore.shared.sorted
            self?.table.reloadData()
            done(true)
        }
        let pin = UIContextualAction(style: .normal, title: it.pinned ? "Unpin" : "Pin") { [weak self] _, _, done in
            ClipboardStore.shared.togglePin(it.text)
            self?.items = ClipboardStore.shared.sorted
            self?.table.reloadData()
            done(true)
        }
        pin.backgroundColor = theme.accent
        return UISwipeActionsConfiguration(actions: [del, pin])
    }
}

// MARK: - AI
final class AIPanel: UIView, ThemedPanel {
    weak var kb: KeyboardViewController?
    private var theme: KBTheme
    private let sourceSeg = UISegmentedControl(items: ["ලියපු text", "Select කළ", "Clipboard"])
    private let actions = UIScrollView()
    private let actionStack = UIStackView()
    private let result = UITextView()
    private let replyStack = UIStackView()
    private let buttons = UIStackView()
    private let spinner = UIActivityIndicatorView(style: .medium)
    private var sourceText = ""
    private var lastAction: AIClient.Action?
    private var output = ""
    private var task: Task<Void, Never>?

    init(kb: KeyboardViewController) {
        self.kb = kb
        theme = kb.theme
        super.init(frame: .zero)
        guard kb.hasFullAccess else { addFill(fullAccessMessage(theme)); return }
        if SharedStore.shared.privateMode { addFill(infoLabel("🕶️ Private mode ON — AI off කරලා තියෙන්නේ.\n⋯ More → Private mode OFF කරන්න.", theme: theme)); return }
        build()
    }
    required init?(coder: NSCoder) { fatalError() }

    func applyTheme(_ t: KBTheme) { theme = t }

    private func addFill(_ v: UIView, insets: CGFloat = 12) {
        v.translatesAutoresizingMaskIntoConstraints = false
        addSubview(v)
        NSLayoutConstraint.activate([v.leadingAnchor.constraint(equalTo: leadingAnchor, constant: insets), v.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -insets), v.topAnchor.constraint(equalTo: topAnchor, constant: 6), v.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -6)])
    }

    private func buildNoKey() {
        let st = UIStackView()
        st.axis = .vertical; st.spacing = 10; st.alignment = .center
        st.addArrangedSubview(infoLabel("✨ Swift AI — translate, grammar fix, reply ideas, ask anything.\n\n1) aistudio.google.com එකෙන් FREE Gemini API key එකක් ගන්න\n2) Key එක copy කරලා පහළ button එක ඔබන්න", theme: theme))
        let b = pill("📋 Paste API key from clipboard", theme: theme, filled: true)
        b.addTarget(self, action: #selector(pasteKey), for: .touchUpInside)
        st.addArrangedSubview(b)
        addFill(st)
    }

    @objc private func pasteKey() {
        guard let k = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines), k.count > 20, !k.contains(" ") else {
            kb?.flash("Clipboard එකේ API key එකක් නැහැ"); return
        }
        let st = SharedStore.shared
        let isOpenAI = k.hasPrefix("sk-")
        st[string: SharedStore.K.aiProvider] = isOpenAI ? "openai" : "gemini"
        st[string: isOpenAI ? SharedStore.K.aiKeyOpenAI : SharedStore.K.aiKeyGemini] = k
        subviews.forEach { $0.removeFromSuperview() }
        build()
    }

    private func build() {
        guard let kb = kb else { return }
        let proxy = kb.textDocumentProxy
        let selected = proxy.selectedText ?? ""
        sourceSeg.selectedSegmentIndex = selected.isEmpty ? 0 : 1
        sourceSeg.setEnabled(!selected.isEmpty, forSegmentAt: 1)
        sourceSeg.selectedSegmentTintColor = theme.accent
        sourceSeg.setTitleTextAttributes([.foregroundColor: theme.specialText, .font: UIFont.systemFont(ofSize: 12)], for: .normal)
        sourceSeg.setTitleTextAttributes([.foregroundColor: UIColor.white, .font: UIFont.systemFont(ofSize: 12, weight: .semibold)], for: .selected)
        sourceSeg.addTarget(self, action: #selector(sourceChanged), for: .valueChanged)

        actions.showsHorizontalScrollIndicator = false
        actionStack.axis = .horizontal
        actionStack.spacing = 6
        actionStack.translatesAutoresizingMaskIntoConstraints = false
        actions.addSubview(actionStack)
        for (i, a) in AIClient.Action.allCases.enumerated() {
            let b = pill(a.title, theme: theme, size: 13)
            b.tag = i
            b.addTarget(self, action: #selector(runAction(_:)), for: .touchUpInside)
            actionStack.addArrangedSubview(b)
        }
        result.backgroundColor = theme.key.withAlphaComponent(0.6)
        result.textColor = theme.keyText
        result.font = .systemFont(ofSize: 15)
        result.isEditable = false
        result.layer.cornerRadius = 10
        result.textContainerInset = UIEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)
        replyStack.axis = .vertical
        replyStack.spacing = 4
        replyStack.isHidden = true
        buttons.axis = .horizontal
        buttons.spacing = 8
        buttons.distribution = .fillEqually
        for (t, sel) in [("Replace", #selector(doReplace)), ("Insert", #selector(doInsert)), ("Copy", #selector(doCopy)), ("↻ ආයේ", #selector(doRetry))] {
            let b = pill(t, theme: theme, filled: t == "Replace", size: 14)
            b.addTarget(self, action: sel, for: .touchUpInside)
            buttons.addArrangedSubview(b)
        }
        buttons.isHidden = true
        spinner.color = theme.accent
        spinner.hidesWhenStopped = true
        cancelBtn.setTitle("✕ Cancel", for: .normal)
        cancelBtn.setTitleColor(theme.hint, for: .normal)
        cancelBtn.titleLabel?.font = .systemFont(ofSize: 13, weight: .semibold)
        cancelBtn.isHidden = true
        cancelBtn.addTarget(self, action: #selector(doCancel), for: .touchUpInside)

        for v in [sourceSeg, actions, result, replyStack, buttons, spinner, cancelBtn] as [UIView] { v.translatesAutoresizingMaskIntoConstraints = false; addSubview(v) }
        NSLayoutConstraint.activate([
            sourceSeg.topAnchor.constraint(equalTo: topAnchor, constant: 2), sourceSeg.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8), sourceSeg.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8), sourceSeg.heightAnchor.constraint(equalToConstant: 28),
            actions.topAnchor.constraint(equalTo: sourceSeg.bottomAnchor, constant: 6), actions.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8), actions.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8), actions.heightAnchor.constraint(equalToConstant: 34),
            actionStack.leadingAnchor.constraint(equalTo: actions.contentLayoutGuide.leadingAnchor), actionStack.trailingAnchor.constraint(equalTo: actions.contentLayoutGuide.trailingAnchor),
            actionStack.topAnchor.constraint(equalTo: actions.contentLayoutGuide.topAnchor), actionStack.bottomAnchor.constraint(equalTo: actions.contentLayoutGuide.bottomAnchor), actionStack.heightAnchor.constraint(equalTo: actions.frameLayoutGuide.heightAnchor),
            result.topAnchor.constraint(equalTo: actions.bottomAnchor, constant: 6), result.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8), result.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            result.bottomAnchor.constraint(equalTo: buttons.topAnchor, constant: -6),
            replyStack.topAnchor.constraint(equalTo: result.topAnchor), replyStack.leadingAnchor.constraint(equalTo: result.leadingAnchor), replyStack.trailingAnchor.constraint(equalTo: result.trailingAnchor),
            buttons.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8), buttons.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8), buttons.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4), buttons.heightAnchor.constraint(equalToConstant: 34),
            spinner.centerXAnchor.constraint(equalTo: result.centerXAnchor), spinner.centerYAnchor.constraint(equalTo: result.centerYAnchor),
            cancelBtn.centerXAnchor.constraint(equalTo: result.centerXAnchor), cancelBtn.topAnchor.constraint(equalTo: spinner.bottomAnchor, constant: 8),
        ])
        sourceChanged()
    }

    @objc private func sourceChanged() {
        guard let proxy = kb?.textDocumentProxy else { return }
        switch sourceSeg.selectedSegmentIndex {
        case 1: sourceText = proxy.selectedText ?? ""
        case 2: sourceText = UIPasteboard.general.string ?? ""
        default: sourceText = proxy.documentContextBeforeInput ?? ""
        }
        sourceText = sourceText.trimmingCharacters(in: .whitespacesAndNewlines)
        #if SHOTS
        sourceText = shotClean(sourceText)
        #endif
        output = ""
        buttons.isHidden = true
        replyStack.isHidden = true
        result.isHidden = false
        result.text = sourceText.isEmpty ? "මුලින්ම message එක type කරන්න (හෝ select / copy කරන්න), ඊට පස්සේ උඩ තියෙන action එකක් ඔබන්න." : "“\(sourceText.prefix(400))”"
        result.textColor = theme.hint
    }

    private let cancelBtn = UIButton(type: .system)

    @objc private func runAction(_ b: UIButton) { start(AIClient.Action.allCases[b.tag]) }
    #if SHOTS
    func shotRun(_ a: AIClient.Action) { start(a) }
    #endif
    @objc private func doRetry() { if let a = lastAction { start(a) } }
    @objc private func doCancel() {
        task?.cancel(); task = nil
        spinner.stopAnimating(); cancelBtn.isHidden = true
        result.textColor = theme.hint
        result.text = "Cancel කළා. ආයේ action එකක් ඔබන්න."
        kb?.feedbackTick()
    }

    private func start(_ action: AIClient.Action) {
        guard !sourceText.isEmpty else { result.text = "Text එකක් නැහැ — මුලින්ම type කරන්න."; return }
        kb?.feedbackTick()
        lastAction = action
        task?.cancel()
        result.text = ""
        replyStack.isHidden = true
        result.isHidden = false
        buttons.isHidden = true
        spinner.startAnimating()
        cancelBtn.isHidden = false
        let text = sourceText
        task = Task { [weak self] in
            do {
                let out = try await AIClient.run(action, text: text)
                if Task.isCancelled { return }
                await MainActor.run { self?.cancelBtn.isHidden = true; self?.show(out, action: action) }
            } catch {
                if Task.isCancelled { return }
                await MainActor.run {
                    self?.cancelBtn.isHidden = true
                    self?.spinner.stopAnimating()
                    self?.result.textColor = .systemRed
                    self?.result.text = error.localizedDescription
                }
            }
        }
    }

    private func show(_ out: String, action: AIClient.Action) {
        spinner.stopAnimating()
        output = out
        if action == .reply {
            result.isHidden = true
            replyStack.isHidden = false
            replyStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
            for line in out.split(separator: "\n").map({ String($0).trimmingCharacters(in: .whitespaces) }).filter({ !$0.isEmpty }).prefix(3) {
                let b = pill(line, theme: theme, size: 14)
                b.titleLabel?.numberOfLines = 2
                b.contentHorizontalAlignment = .left
                b.addTarget(self, action: #selector(insertReply(_:)), for: .touchUpInside)
                replyStack.addArrangedSubview(b)
            }
            return
        }
        result.textColor = theme.keyText
        result.text = out
        buttons.isHidden = false
    }

    @objc private func insertReply(_ b: UIButton) {
        if let t = b.title(for: .normal) { kb?.insertFromPanel(t); kb?.closePanel() }
    }

    @objc private func doReplace() {
        guard let kb = kb, !output.isEmpty else { return }
        let proxy = kb.textDocumentProxy
        switch sourceSeg.selectedSegmentIndex {
        case 0:
            // delete what we read before the cursor, then insert the result
            let before = (proxy.documentContextBeforeInput ?? "")
            let trailingSpaces = before.count - before.trimmingCharacters(in: .whitespacesAndNewlines).count
            let n = sourceText.count + max(0, trailingSpaces)
            for _ in 0..<n { proxy.deleteBackward() }
            proxy.insertText(output)
        case 1:
            proxy.insertText(output) // replaces the selection
        default:
            proxy.insertText(output)
        }
        kb.closePanel()
    }
    @objc private func doInsert() { guard !output.isEmpty else { return }; kb?.insertFromPanel(" " + output); kb?.closePanel() }
    @objc private func doCopy() { guard !output.isEmpty else { return }; UIPasteboard.general.string = output; kb?.flash("✓ Copied") }
}

// MARK: - Settings (inside the keyboard, so it works even without the app)
final class SettingsPanel: UIView, ThemedPanel {
    weak var kb: KeyboardViewController?
    private var theme: KBTheme
    private let scroll = UIScrollView()
    private let stack = UIStackView()
    private let store = SharedStore.shared

    init(kb: KeyboardViewController) {
        self.kb = kb
        theme = kb.theme
        super.init(frame: .zero)
        scroll.translatesAutoresizingMaskIntoConstraints = false
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.spacing = 2
        addSubview(scroll); scroll.addSubview(stack)
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: topAnchor), scroll.bottomAnchor.constraint(equalTo: bottomAnchor), scroll.leadingAnchor.constraint(equalTo: leadingAnchor), scroll.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 4), stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -8),
            stack.leadingAnchor.constraint(equalTo: scroll.frameLayoutGuide.leadingAnchor, constant: 12), stack.trailingAnchor.constraint(equalTo: scroll.frameLayoutGuide.trailingAnchor, constant: -12),
        ])
        build()
    }
    required init?(coder: NSCoder) { fatalError() }
    func applyTheme(_ t: KBTheme) { theme = t; stack.arrangedSubviews.forEach { $0.removeFromSuperview() }; build() }

    @objc private func copyHealth() {
        UIPasteboard.general.string = KBDiag.fullReport
        kb?.flash("✓ Copy කළා — Claude ට paste කරන්න")
    }

    private func header(_ t: String) {
        let l = UILabel(); l.text = t; l.font = .systemFont(ofSize: 12, weight: .bold); l.textColor = theme.hint
        l.heightAnchor.constraint(equalToConstant: 26).isActive = true
        stack.addArrangedSubview(l)
    }

    private func toggle(_ title: String, _ key: String, rebuild: Bool = false) {
        let row = UIStackView(); row.axis = .horizontal; row.alignment = .center
        let l = UILabel(); l.text = title; l.textColor = theme.keyText; l.font = .systemFont(ofSize: 15); l.numberOfLines = 2
        let sw = UISwitch(); sw.isOn = store[bool: key]; sw.onTintColor = theme.accent
        sw.accessibilityIdentifier = key
        sw.tag = rebuild ? 1 : 0
        sw.addTarget(self, action: #selector(switched(_:)), for: .valueChanged)
        row.addArrangedSubview(l); row.addArrangedSubview(sw)
        row.heightAnchor.constraint(equalToConstant: 40).isActive = true
        stack.addArrangedSubview(row)
    }
    @objc private func switched(_ sw: UISwitch) {
        guard let k = sw.accessibilityIdentifier else { return }
        store[bool: k] = sw.isOn
        if sw.tag == 1 { kb?.applySettings() }
    }

    private func build() {
        if let u = kb?.pendingUpdate {
            let l = UILabel()
            l.numberOfLines = 0
            l.font = .systemFont(ofSize: 14, weight: .semibold)
            l.textColor = .systemOrange
            l.text = "⬇️ Swift Akuru v\(u.version) ready! Swift Akuru app එක open කරලා ‘Update’ ඔබන්න."
            stack.addArrangedSubview(l)
            for n in (u.notes ?? []).prefix(4) {
                let x = UILabel(); x.numberOfLines = 0; x.font = .systemFont(ofSize: 12); x.textColor = theme.specialText; x.text = "• " + n
                stack.addArrangedSubview(x)
            }
        }
        header("THEME")
        let ts = UIScrollView(); ts.showsHorizontalScrollIndicator = false
        let tstack = UIStackView(); tstack.axis = .horizontal; tstack.spacing = 8; tstack.translatesAutoresizingMaskIntoConstraints = false
        ts.addSubview(tstack)
        for (i, t) in KBTheme.all.enumerated() {
            if t.id == "photo", !FileManager.default.fileExists(atPath: store.customBackgroundURL.path) { continue }
            let b = UIButton(type: .system)
            b.setTitle(t.name, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 12, weight: .semibold)
            b.setTitleColor(t.keyText, for: .normal)
            b.backgroundColor = t.background
            b.layer.cornerRadius = 10
            b.layer.borderWidth = t.id == store.themeId ? 3 : 1
            b.layer.borderColor = (t.id == store.themeId ? theme.accent : UIColor.gray).cgColor
            b.tag = i
            b.widthAnchor.constraint(equalToConstant: 92).isActive = true
            b.addTarget(self, action: #selector(pickTheme(_:)), for: .touchUpInside)
            tstack.addArrangedSubview(b)
        }
        NSLayoutConstraint.activate([
            tstack.leadingAnchor.constraint(equalTo: ts.contentLayoutGuide.leadingAnchor), tstack.trailingAnchor.constraint(equalTo: ts.contentLayoutGuide.trailingAnchor),
            tstack.topAnchor.constraint(equalTo: ts.contentLayoutGuide.topAnchor), tstack.bottomAnchor.constraint(equalTo: ts.contentLayoutGuide.bottomAnchor),
            tstack.heightAnchor.constraint(equalTo: ts.frameLayoutGuide.heightAnchor),
        ])
        ts.heightAnchor.constraint(equalToConstant: 44).isActive = true
        stack.addArrangedSubview(ts)

        header("KEY SIZE")
        let seg = UISegmentedControl(items: ["Small", "Medium", "Large"])
        let h = store.keyHeight
        seg.selectedSegmentIndex = h < 48 ? 0 : (h > 53 ? 2 : 1)
        seg.selectedSegmentTintColor = theme.accent
        seg.setTitleTextAttributes([.foregroundColor: theme.keyText], for: .normal)
        seg.addTarget(self, action: #selector(sizeChanged(_:)), for: .valueChanged)
        stack.addArrangedSubview(seg)

        header("KEY STYLE")
        levelSeg(["Gap: අඩු", "Normal", "වැඩි"], SharedStore.K.keyGap)
        levelSeg(["අකුරු: කුඩා", "Normal", "ලොකු"], SharedStore.K.fontScale)
        levelSeg(["▢ Square", "Round", "◯ Pill"], SharedStore.K.keyShape)
        toggle("Key borders", SharedStore.K.keyBorders, rebuild: true)

        header("සිංහල LAYOUT")
        let lay = UISegmentedControl(items: ["Singlish (amma → අම්මා)", "Wijesekara"])
        lay.selectedSegmentIndex = store[bool: SharedStore.K.wijesekara] ? 1 : 0
        lay.selectedSegmentTintColor = theme.accent
        lay.setTitleTextAttributes([.foregroundColor: theme.keyText, .font: UIFont.systemFont(ofSize: 13)], for: .normal)
        lay.addTarget(self, action: #selector(layoutChanged(_:)), for: .valueChanged)
        stack.addArrangedSubview(lay)

        header("TYPING")
        toggle("English auto-correct", SharedStore.K.autocorrect)
        toggle("Auto capital letters", SharedStore.K.autoCap)
        toggle("Space දෙපාරක් = full stop", SharedStore.K.doubleSpace)
        toggle("Number row", SharedStore.K.numberRow, rebuild: true)
        toggle("ඊළඟ වචනය යෝජනා කරන්න (next word)", SharedStore.K.nextWord)
        toggle("Smart backspace (space එකට පස්සේ වචනය ආයේ edit කරන්න)", SharedStore.K.smartBackspace)
        toggle("Emoji suggestions", SharedStore.K.emojiSuggest)
        toggle("මම type කරන වචන ඉගෙනගන්න", SharedStore.K.learnWords)

        header("PRIVACY")
        toggle("🕶️ Private mode (ඉගෙනගන්නේ නැහැ, clipboard save නැහැ, AI/GIF off)", SharedStore.K.privateMode, rebuild: true)

        header("CLIPBOARD")
        let cd = UISegmentedControl(items: ["දවස 1", "දවස 3", "දවස 7", "මකන්න එපා"])
        cd.selectedSegmentIndex = [1: 0, 3: 1, 7: 2, 0: 3][store.clipDays] ?? 1
        cd.selectedSegmentTintColor = theme.accent
        cd.setTitleTextAttributes([.foregroundColor: theme.keyText, .font: UIFont.systemFont(ofSize: 12)], for: .normal)
        cd.addTarget(self, action: #selector(clipDaysChanged(_:)), for: .valueChanged)
        stack.addArrangedSubview(cd)

        header("SOUND & VIBRATION")
        toggle("Key sound", SharedStore.K.sound)
        toggle("Vibration", SharedStore.K.haptics)

        let more = pill("⚙️ තවත් settings — Swift Akuru app", theme: theme)
        more.heightAnchor.constraint(equalToConstant: 38).isActive = true
        more.addTarget(self, action: #selector(openApp), for: .touchUpInside)
        stack.addArrangedSubview(more)

        header("DATA")
        let words = pill("ඉගෙනගත් වචන මකන්න (\(WordStore.shared.data.words.count))", theme: theme)
        words.addTarget(self, action: #selector(clearWords), for: .touchUpInside)
        stack.addArrangedSubview(words)
        let clip = pill("Clipboard history මකන්න", theme: theme)
        clip.addTarget(self, action: #selector(clearClip), for: .touchUpInside)
        stack.addArrangedSubview(clip)
        let about = UILabel()
        about.text = "Swift Akuru \(UpdateChecker.currentVersion) (\(UpdateChecker.currentBuild)) · Swift Labs · swiftlabslk.com"
        about.font = .systemFont(ofSize: 11)
        about.textColor = theme.hint
        about.textAlignment = .center
        about.heightAnchor.constraint(equalToConstant: 30).isActive = true
        stack.addArrangedSubview(about)
    }

    private func levelSeg(_ items: [String], _ key: String) {
        let seg = UISegmentedControl(items: items)
        seg.selectedSegmentIndex = store.level(key)
        seg.accessibilityIdentifier = key
        seg.selectedSegmentTintColor = theme.accent
        seg.setTitleTextAttributes([.foregroundColor: theme.keyText, .font: UIFont.systemFont(ofSize: 12)], for: .normal)
        seg.addTarget(self, action: #selector(levelChanged(_:)), for: .valueChanged)
        seg.heightAnchor.constraint(equalToConstant: 32).isActive = true
        stack.addArrangedSubview(seg)
        let gap = UIView(); gap.heightAnchor.constraint(equalToConstant: 6).isActive = true
        stack.addArrangedSubview(gap)
    }
    @objc private func levelChanged(_ s: UISegmentedControl) {
        guard let k = s.accessibilityIdentifier else { return }
        store.setLevel(k, s.selectedSegmentIndex)
        kb?.applySettings()
    }
    @objc private func clipDaysChanged(_ s: UISegmentedControl) { store.clipDays = [1, 3, 7, 0][s.selectedSegmentIndex] }

    @objc private func layoutChanged(_ s: UISegmentedControl) {
        store[bool: SharedStore.K.wijesekara] = s.selectedSegmentIndex == 1
        kb?.applySettings()
    }
    @objc private func openApp() { kb?.openContainingApp() }

    @objc private func pickTheme(_ b: UIButton) {
        store.themeId = KBTheme.all[b.tag].id
        kb?.applySettings()
        applyTheme(KBTheme.named(store.themeId))
    }
    @objc private func sizeChanged(_ s: UISegmentedControl) {
        store.keyHeight = [45.0, 50.0, 56.0][s.selectedSegmentIndex]
        kb?.applySettings()
    }
    @objc private func aiChanged(_ s: UISegmentedControl) {
        store[string: SharedStore.K.aiProvider] = s.selectedSegmentIndex == 1 ? "openai" : "gemini"
        applyTheme(theme)
    }
    @objc private func pasteKey() {
        guard kb?.hasFullAccess == true, let k = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines), k.count > 20, !k.contains(" ") else { return }
        let openai = k.hasPrefix("sk-")
        store[string: SharedStore.K.aiProvider] = openai ? "openai" : "gemini"
        store[string: openai ? SharedStore.K.aiKeyOpenAI : SharedStore.K.aiKeyGemini] = k
        applyTheme(theme)
    }
    @objc private func clearWords() { WordStore.shared.forgetAll(); applyTheme(theme) }
    @objc private func clearClip() { ClipboardStore.shared.clearUnpinned(); applyTheme(theme) }
}
