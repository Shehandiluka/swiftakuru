import UIKit
import ImageIO
import UniformTypeIdentifiers

/// GIFs (Tenor, safe search, through our server) and Sinhala text stickers drawn right on the phone.
/// iPhone keyboards can't drop a picture into the chat themselves, so a tap copies it — then paste (as Gboard does).
final class GifPanel: UIView, ThemedPanel, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    enum Mode: Int { case gif = 0, stickers = 1, recent = 2 }
    weak var kb: KeyboardViewController?
    private var theme: KBTheme
    private var mode: Mode
    private let seg = UISegmentedControl(items: ["GIF", "Stickers", "★ Recent"])
    private let searchBar = UIButton(type: .custom)
    private let layout = UICollectionViewFlowLayout()
    private var grid: UICollectionView!
    private let status = UILabel()
    private let spinner = UIActivityIndicatorView(style: .medium)
    private let mini = MiniSearchKeyboard()
    private var query = ""
    private var gifs: [GifItem] = []
    private var nextPos = ""
    private var loading = false
    private var stickers: [SinhalaSticker] = SinhalaSticker.all
    private var task: URLSessionDataTask?
    private var lastWidth: CGFloat = 0

    struct GifItem: Codable, Equatable { let id: String; let preview: URL; let gif: URL; let w: CGFloat; let h: CGFloat }

    // MARK: recent & favourite GIFs (kept on the phone; long-press a GIF to ★ it)
    static func loadList(_ key: String) -> [GifItem] {
        guard let d = SharedStore.shared.defaults.data(forKey: key), let v = try? JSONDecoder().decode([GifItem].self, from: d) else { return [] }
        return v
    }
    static func saveList(_ key: String, _ v: [GifItem]) {
        if let d = try? JSONEncoder().encode(v) { SharedStore.shared.defaults.set(d, forKey: key) }
    }
    static func addRecent(_ g: GifItem) {
        var r = loadList(SharedStore.K.gifRecent).filter { $0.id != g.id }
        r.insert(g, at: 0)
        saveList(SharedStore.K.gifRecent, Array(r.prefix(30)))
    }
    static func toggleFavorite(_ g: GifItem) -> Bool {
        var f = loadList(SharedStore.K.gifFavorites)
        if f.contains(where: { $0.id == g.id }) { f.removeAll { $0.id == g.id }; saveList(SharedStore.K.gifFavorites, f); return false }
        f.insert(g, at: 0); saveList(SharedStore.K.gifFavorites, Array(f.prefix(60))); return true
    }

    init(kb: KeyboardViewController, mode: Mode = .gif) {
        self.kb = kb
        self.mode = mode
        theme = kb.theme
        super.init(frame: .zero)

        seg.selectedSegmentIndex = mode.rawValue
        seg.addTarget(self, action: #selector(modeChanged), for: .valueChanged)
        seg.translatesAutoresizingMaskIntoConstraints = false
        addSubview(seg)

        searchBar.translatesAutoresizingMaskIntoConstraints = false
        searchBar.layer.cornerRadius = 10
        searchBar.contentHorizontalAlignment = .left
        searchBar.titleLabel?.font = .systemFont(ofSize: 15)
        searchBar.setImage(UIImage(systemName: "magnifyingglass", withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .medium)), for: .normal)
        searchBar.contentEdgeInsets = UIEdgeInsets(top: 0, left: 10, bottom: 0, right: 10)
        searchBar.addTarget(self, action: #selector(openSearch), for: .touchUpInside)
        addSubview(searchBar)

        layout.minimumInteritemSpacing = 4
        layout.minimumLineSpacing = 4
        layout.sectionInset = UIEdgeInsets(top: 4, left: 6, bottom: 6, right: 6)
        grid = UICollectionView(frame: .zero, collectionViewLayout: layout)
        grid.backgroundColor = .clear
        grid.register(GifCell.self, forCellWithReuseIdentifier: "g")
        grid.dataSource = self
        grid.delegate = self
        grid.translatesAutoresizingMaskIntoConstraints = false
        addSubview(grid)

        status.font = .systemFont(ofSize: 14)
        status.numberOfLines = 0
        status.textAlignment = .center
        status.translatesAutoresizingMaskIntoConstraints = false
        addSubview(status)
        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.hidesWhenStopped = true
        addSubview(spinner)

        mini.translatesAutoresizingMaskIntoConstraints = false
        mini.isHidden = true
        mini.onChange = { [weak self] q in self?.queryChanged(q) }
        mini.onClose = { [weak self] in self?.closeSearch() }
        mini.onTick = { [weak self] in self?.kb?.feedbackTick() }
        addSubview(mini)

        NSLayoutConstraint.activate([
            seg.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            seg.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            seg.widthAnchor.constraint(equalToConstant: 220),
            seg.heightAnchor.constraint(equalToConstant: 32),
            searchBar.centerYAnchor.constraint(equalTo: seg.centerYAnchor),
            searchBar.leadingAnchor.constraint(equalTo: seg.trailingAnchor, constant: 8),
            searchBar.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            searchBar.heightAnchor.constraint(equalToConstant: 32),
            grid.topAnchor.constraint(equalTo: seg.bottomAnchor, constant: 4),
            grid.leadingAnchor.constraint(equalTo: leadingAnchor), grid.trailingAnchor.constraint(equalTo: trailingAnchor),
            grid.bottomAnchor.constraint(equalTo: bottomAnchor),
            status.centerXAnchor.constraint(equalTo: grid.centerXAnchor), status.centerYAnchor.constraint(equalTo: grid.centerYAnchor),
            status.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 16), status.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -16),
            spinner.centerXAnchor.constraint(equalTo: grid.centerXAnchor), spinner.centerYAnchor.constraint(equalTo: grid.centerYAnchor),
            mini.topAnchor.constraint(equalTo: seg.bottomAnchor, constant: 70),   // results stay visible above
            mini.leadingAnchor.constraint(equalTo: leadingAnchor), mini.trailingAnchor.constraint(equalTo: trailingAnchor),
            mini.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
        let lp = UILongPressGestureRecognizer(target: self, action: #selector(longPress(_:)))
        lp.minimumPressDuration = 0.45
        grid.addGestureRecognizer(lp)
        applyColors()
        reload()
    }
    required init?(coder: NSCoder) { fatalError() }

    @objc private func longPress(_ g: UILongPressGestureRecognizer) {
        guard g.state == .began, mode != .stickers, let ip = grid.indexPathForItem(at: g.location(in: grid)), ip.item < gifs.count else { return }
        kb?.feedbackTick()
        let on = GifPanel.toggleFavorite(gifs[ip.item])
        kb?.flash(on ? "★ Favorite එකට දැම්මා" : "Favorite එකෙන් අයින් කළා")
        if mode == .recent { reload() }
    }

    func applyTheme(_ t: KBTheme) { theme = t; applyColors(); grid.reloadData() }

    private func applyColors() {
        let fieldBg = theme.dark ? UIColor.white.withAlphaComponent(0.1) : UIColor.black.withAlphaComponent(0.07)
        searchBar.backgroundColor = fieldBg
        searchBar.tintColor = theme.hint
        searchBar.setTitleColor(query.isEmpty ? theme.hint : theme.keyText, for: .normal)
        searchBar.setTitle("  " + (query.isEmpty ? (mode == .stickers ? "Search stickers" : "Search GIFs") : query), for: .normal)
        seg.selectedSegmentTintColor = theme.accent
        seg.setTitleTextAttributes([.foregroundColor: theme.specialText, .font: UIFont.systemFont(ofSize: 13, weight: .medium)], for: .normal)
        seg.setTitleTextAttributes([.foregroundColor: UIColor.white, .font: UIFont.systemFont(ofSize: 13, weight: .semibold)], for: .selected)
        status.textColor = theme.hint
        spinner.color = theme.specialText
        mini.theme = theme
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let w = grid.bounds.width
        guard w > 0, abs(w - lastWidth) > 0.5 else { return }
        lastWidth = w
        layout.invalidateLayout()
    }

    @objc private func modeChanged() {
        mode = Mode(rawValue: seg.selectedSegmentIndex) ?? .gif
        kb?.feedbackTick()
        query = ""
        mini.reset()
        applyColors()
        reload()
    }

    @objc private func openSearch() {
        kb?.feedbackTick()
        mini.isHidden = false
        mini.reset(query)
    }
    private func closeSearch() { mini.isHidden = true }

    private var debounce: Timer?
    private func queryChanged(_ q: String) {
        query = q
        applyColors()
        debounce?.invalidate()
        if mode == .stickers { reload(); return }
        debounce = Timer.scheduledTimer(withTimeInterval: 0.45, repeats: false) { [weak self] _ in self?.reload() }
    }

    private func reload() {
        status.text = nil
        if mode == .stickers {
            stickers = SinhalaSticker.search(query)
            status.text = stickers.isEmpty ? "Sticker එකක් හම්බුනේ නැහැ" : nil
            grid.reloadData()
            grid.setContentOffset(.zero, animated: false)
            return
        }
        guard kb?.hasFullAccess == true else { gifs = []; grid.reloadData(); status.text = "GIF වලට \"Allow Full Access\" ON කරන්න ඕන."; return }
        if mode == .recent {
            let fav = GifPanel.loadList(SharedStore.K.gifFavorites)
            let rec = GifPanel.loadList(SharedStore.K.gifRecent).filter { r in !fav.contains { $0.id == r.id } }
            let q = query.trimmingCharacters(in: .whitespaces).lowercased()
            gifs = fav + rec
            nextPos = ""
            if !q.isEmpty { mode = .gif; seg.selectedSegmentIndex = 0; applyColors(); reload(); return }
            status.text = gifs.isEmpty ? "තවම GIF එකක් පාවිච්චි කරලා නැහැ.\nGIF එකක් ඔබාගෙන ඉඳලා ★ කරන්නත් පුළුවන්." : nil
            grid.reloadData()
            grid.setContentOffset(.zero, animated: false)
            return
        }
        gifs = []; nextPos = ""
        grid.reloadData()
        load(more: false)
    }

    private func load(more: Bool) {
        guard !loading else { return }
        loading = true
        if !more { spinner.startAnimating() }
        var c = URLComponents(url: Translator.server.appendingPathComponent("v1/app/gifs"), resolvingAgainstBaseURL: false)!
        var q = [URLQueryItem(name: "install", value: Translator.installId), URLQueryItem(name: "q", value: query.trimmingCharacters(in: .whitespaces))]
        if more, !nextPos.isEmpty { q.append(URLQueryItem(name: "pos", value: nextPos)) }
        c.queryItems = q
        let asked = query
        task?.cancel()
        task = URLSession.shared.dataTask(with: c.url!) { [weak self] data, resp, err in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.loading = false
                self.spinner.stopAnimating()
                guard asked == self.query else { return }
                let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
                guard err == nil, let data = data, let j = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                    if (err as NSError?)?.code != NSURLErrorCancelled { self.status.text = "Internet එක check කරලා ආයේ try කරන්න." }
                    return
                }
                if code != 200 {
                    let e = j["error"] as? String ?? ""
                    self.status.text = e == "daily_limit" ? "අද GIF සීමාව ඉවරයි. හෙට ආයේ try කරන්න." : "GIF දැන් ගන්න බැහැ (\(e.isEmpty ? String(code) : e))."
                    return
                }
                let items = (j["items"] as? [[String: Any]] ?? []).compactMap { x -> GifItem? in
                    guard let id = x["id"] as? String, let p = (x["preview"] as? String).flatMap(URL.init(string:)), let g = (x["gif"] as? String).flatMap(URL.init(string:)) else { return nil }
                    return GifItem(id: id, preview: p, gif: g, w: CGFloat(x["w"] as? Double ?? 1), h: CGFloat(x["h"] as? Double ?? 1))
                }
                self.nextPos = j["next"] as? String ?? ""
                self.gifs += items
                if self.gifs.isEmpty { self.status.text = "GIF එකක් හම්බුනේ නැහැ" }
                self.grid.reloadData()
            }
        }
        task?.resume()
    }

    // MARK: grid
    func collectionView(_ cv: UICollectionView, numberOfItemsInSection section: Int) -> Int { mode == .stickers ? stickers.count : gifs.count }
    func collectionView(_ cv: UICollectionView, layout l: UICollectionViewLayout, sizeForItemAt ip: IndexPath) -> CGSize {
        let w = cv.bounds.width - 12
        if mode == .stickers { let s = floor((w - 8) / 3); return CGSize(width: s, height: s) }
        let s = floor((w - 8) / 3)
        return CGSize(width: s, height: floor(s * 0.75))
    }
    func collectionView(_ cv: UICollectionView, cellForItemAt ip: IndexPath) -> UICollectionViewCell {
        let c = cv.dequeueReusableCell(withReuseIdentifier: "g", for: ip) as! GifCell
        c.backgroundColor = theme.dark ? UIColor.white.withAlphaComponent(0.06) : UIColor.black.withAlphaComponent(0.05)
        if mode == .stickers {
            c.image.contentMode = .scaleAspectFit
            c.show(stickers[ip.item].image(size: 180))
        } else {
            c.image.contentMode = .scaleAspectFill
            c.load(gifs[ip.item].preview)
        }
        return c
    }
    func collectionView(_ cv: UICollectionView, willDisplay cell: UICollectionViewCell, forItemAt ip: IndexPath) {
        if mode == .gif, ip.item >= gifs.count - 6, !nextPos.isEmpty { load(more: true) }
    }
    func collectionView(_ cv: UICollectionView, didSelectItemAt ip: IndexPath) {
        kb?.feedbackTick()
        guard kb?.hasFullAccess == true else { kb?.flash("Copy කරන්න \"Allow Full Access\" ඕන"); return }
        if mode == .stickers {
            guard let png = stickers[ip.item].image(size: 512).pngData() else { return }
            UIPasteboard.general.setData(png, forPasteboardType: UTType.png.identifier)
            kb?.flash("✓ Sticker copy වුණා — chat එකේ Paste කරන්න")
            return
        }
        let item = gifs[ip.item]
        GifPanel.addRecent(item)
        kb?.flash("GIF එක ගන්නවා…")
        URLSession.shared.dataTask(with: item.gif) { [weak self] data, _, _ in
            DispatchQueue.main.async {
                guard let data = data, !data.isEmpty else { self?.kb?.flash("GIF එක ගන්න බැරි වුණා"); return }
                UIPasteboard.general.setData(data, forPasteboardType: UTType.gif.identifier)
                self?.kb?.flash("✓ GIF copy වුණා — chat එකේ Paste කරන්න")
            }
        }.resume()
    }
}

final class GifCell: UICollectionViewCell {
    let image = UIImageView()
    private var url: URL?
    private static let cache = NSCache<NSURL, UIImage>()
    override init(frame: CGRect) {
        super.init(frame: frame)
        layer.cornerRadius = 8
        clipsToBounds = true
        image.frame = contentView.bounds
        image.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        image.clipsToBounds = true
        contentView.addSubview(image)
    }
    required init?(coder: NSCoder) { fatalError() }
    override func prepareForReuse() { super.prepareForReuse(); image.image = nil; url = nil }
    func show(_ i: UIImage?) { url = nil; image.image = i }
    /// Only the first frame is decoded (small and light — keyboards have little memory).
    func load(_ u: URL) {
        url = u
        if let i = GifCell.cache.object(forKey: u as NSURL) { image.image = i; return }
        URLSession.shared.dataTask(with: u) { [weak self] data, _, _ in
            guard let data = data, let src = CGImageSourceCreateWithData(data as CFData, nil),
                  let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: 240] as CFDictionary) else { return }
            let img = UIImage(cgImage: cg)
            GifCell.cache.setObject(img, forKey: u as NSURL)
            DispatchQueue.main.async { if self?.url == u { self?.image.image = img } }
        }.resume()
    }
    override var isHighlighted: Bool { didSet { alpha = isHighlighted ? 0.6 : 1 } }
}

/// A small QWERTY shown inside a panel to type a search (a keyboard can't type into its own fields).
final class MiniSearchKeyboard: UIView {
    var onChange: ((String) -> Void)?
    var onClose: (() -> Void)?
    var onTick: (() -> Void)?
    var theme = KBTheme.named("swift") { didSet { style() } }
    private(set) var text = ""
    private var keys: [UIButton] = []

    override init(frame: CGRect) {
        super.init(frame: frame)
        let rows = UIStackView()
        rows.axis = .vertical
        rows.distribution = .fillEqually
        rows.spacing = 6
        rows.translatesAutoresizingMaskIntoConstraints = false
        addSubview(rows)
        NSLayoutConstraint.activate([
            rows.topAnchor.constraint(equalTo: topAnchor, constant: 4), rows.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4),
            rows.leadingAnchor.constraint(equalTo: leadingAnchor), rows.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])
        for (ri, line) in ["qwertyuiop", "asdfghjkl", "zxcvbnm"].enumerated() {
            let row = UIStackView()
            row.axis = .horizontal
            row.distribution = .fillEqually
            row.spacing = 5
            row.isLayoutMarginsRelativeArrangement = true
            let inset: CGFloat = ri == 0 ? 3 : (ri == 1 ? 20 : 38)
            row.layoutMargins = UIEdgeInsets(top: 0, left: inset, bottom: 0, right: inset)
            for ch in line {
                let b = key(String(ch)); b.addTarget(self, action: #selector(type(_:)), for: .touchUpInside)
                row.addArrangedSubview(b)
            }
            rows.addArrangedSubview(row)
        }
        let last = UIStackView()
        last.axis = .horizontal
        last.spacing = 6
        last.isLayoutMarginsRelativeArrangement = true
        last.layoutMargins = UIEdgeInsets(top: 0, left: 3, bottom: 0, right: 3)
        let done = key("Done", special: true); done.addTarget(self, action: #selector(close), for: .touchUpInside)
        let space = key("space", special: false); space.addTarget(self, action: #selector(spaceKey), for: .touchUpInside)
        let back = key(nil, special: true); back.setImage(UIImage(systemName: "delete.left", withConfiguration: UIImage.SymbolConfiguration(pointSize: 16)), for: .normal)
        back.addTarget(self, action: #selector(backKey), for: .touchUpInside)
        done.widthAnchor.constraint(equalToConstant: 70).isActive = true
        back.widthAnchor.constraint(equalToConstant: 56).isActive = true
        [done, space, back].forEach { last.addArrangedSubview($0) }
        rows.addArrangedSubview(last)
        style()
    }
    required init?(coder: NSCoder) { fatalError() }

    private func key(_ t: String?, special: Bool = false) -> UIButton {
        let b = UIButton(type: .custom)
        if let t = t { b.setTitle(t, for: .normal) }
        b.titleLabel?.font = t?.count == 1 ? .systemFont(ofSize: 19) : .systemFont(ofSize: 15, weight: .medium)
        b.layer.cornerRadius = 6
        b.tag = special ? 1 : 0
        keys.append(b)
        return b
    }
    private func style() {
        backgroundColor = theme.background
        for b in keys {
            b.backgroundColor = b.tag == 1 ? theme.special : theme.key
            b.setTitleColor(b.tag == 1 ? theme.specialText : theme.keyText, for: .normal)
            b.tintColor = theme.specialText
        }
    }
    func reset(_ t: String = "") { text = t }
    @objc private func type(_ b: UIButton) { guard let t = b.currentTitle else { return }; onTick?(); text += t; onChange?(text) }
    @objc private func spaceKey() { onTick?(); if !text.isEmpty, !text.hasSuffix(" ") { text += " "; onChange?(text) } }
    @objc private func backKey() { onTick?(); if !text.isEmpty { text.removeLast(); onChange?(text) } }
    @objc private func close() { onTick?(); onClose?() }
}

/// Sinhala greeting / chat stickers, drawn on the phone (no download, works offline).
struct SinhalaSticker {
    let text: String
    let emoji: String
    let keys: String          // Singlish + English words to search with
    let colors: (UInt32, UInt32)

    static let all: [SinhalaSticker] = [
        .init(text: "ආයුබෝවන්", emoji: "🙏", keys: "ayubowan hello welcome", colors: (0x3B82FF, 0x8B5CF6)),
        .init(text: "සුබ උදෑසනක්", emoji: "☀️", keys: "suba udaesanak good morning udasanak", colors: (0xF59E0B, 0xEF4444)),
        .init(text: "සුබ රාත්‍රියක්", emoji: "🌙", keys: "suba rathriyak good night", colors: (0x1E3A8A, 0x7C3AED)),
        .init(text: "ස්තුතියි", emoji: "🙏", keys: "sthuthi isthuthi thanks thank you", colors: (0x10B981, 0x0EA5E9)),
        .init(text: "ආදරෙයි", emoji: "❤️", keys: "adarei adare love", colors: (0xEC4899, 0xEF4444)),
        .init(text: "සුබ උපන්දිනයක්", emoji: "🎂", keys: "suba upandinayak upandina birthday", colors: (0x8B5CF6, 0xEC4899)),
        .init(text: "සුබ අලුත් අවුරුද්දක්", emoji: "🌸", keys: "suba aluth avurudhdhak avurudu new year", colors: (0xF97316, 0xDB2777)),
        .init(text: "සුබ වෙසක් මංගල්‍යයක්", emoji: "🏮", keys: "suba wesak vesak", colors: (0xF59E0B, 0x7C3AED)),
        .init(text: "සුබ නත්තලක්", emoji: "🎄", keys: "suba naththalak christmas", colors: (0x16A34A, 0xDC2626)),
        .init(text: "සුබ පැතුම්", emoji: "🎉", keys: "suba pathum wishes congrats congratulations", colors: (0x0EA5E9, 0x8B5CF6)),
        .init(text: "ජය වේවා", emoji: "💪", keys: "jaya wewa jayawewa good luck", colors: (0x2563EB, 0x16A34A)),
        .init(text: "හරි", emoji: "👍", keys: "hari ok okay yes", colors: (0x22C55E, 0x0EA5E9)),
        .init(text: "නෑ", emoji: "🙅", keys: "na naa no", colors: (0xEF4444, 0xF97316)),
        .init(text: "මරු", emoji: "😎", keys: "maru cool super", colors: (0x111827, 0x3B82FF)),
        .init(text: "එළ කිරි", emoji: "🔥", keys: "ela kiri elakiri super awesome", colors: (0xF97316, 0xFACC15)),
        .init(text: "නියමයි", emoji: "👌", keys: "niyamai niyamayi nice great", colors: (0x0EA5E9, 0x22C55E)),
        .init(text: "අනේ", emoji: "🥺", keys: "ane please", colors: (0xA855F7, 0xEC4899)),
        .init(text: "හිනා යනවා", emoji: "😂", keys: "hina yanawa haha lol funny", colors: (0xFACC15, 0xF97316)),
        .init(text: "කෑවද?", emoji: "🍛", keys: "kaewada kawada eat food", colors: (0xF59E0B, 0x16A34A)),
        .init(text: "එනවා", emoji: "🏃", keys: "enawa coming", colors: (0x3B82FF, 0x06B6D4)),
        .init(text: "පොඩ්ඩක් ඉන්න", emoji: "✋", keys: "poddak inna wait", colors: (0x64748B, 0x3B82FF)),
        .init(text: "සමාවෙන්න", emoji: "🙏", keys: "samawenna sorry", colors: (0x6366F1, 0x0EA5E9)),
        .init(text: "මිස් යූ", emoji: "💭", keys: "miss you", colors: (0x8B5CF6, 0x3B82FF)),
        .init(text: "ගෙදර ආවා", emoji: "🏠", keys: "gedhara awa gedara home reached", colors: (0x16A34A, 0x0EA5E9)),
        .init(text: "සනීප වෙන්න", emoji: "🤒", keys: "saneepa wenna get well", colors: (0x06B6D4, 0x22C55E)),
        .init(text: "සුබ ගමන්", emoji: "✈️", keys: "suba gaman safe journey travel", colors: (0x0EA5E9, 0x6366F1)),
        .init(text: "ආඩම්බරයි", emoji: "🏆", keys: "adambarai proud", colors: (0xF59E0B, 0xB45309)),
        .init(text: "බුදු සරණයි", emoji: "☸️", keys: "budu saranai budu saranai bless", colors: (0xF59E0B, 0xFB923C)),
    ]

    static func search(_ q: String) -> [SinhalaSticker] {
        let terms = q.lowercased().split(separator: " ").map(String.init)
        guard !terms.isEmpty else { return all }
        return all.filter { s in
            let words = s.keys.split(separator: " ").map(String.init)
            return terms.allSatisfy { t in words.contains { $0.hasPrefix(t) } || s.text.contains(t) }
        }
    }

    private static var cache: [String: UIImage] = [:]
    func image(size: CGFloat) -> UIImage {
        let key = "\(text)|\(Int(size))"
        if let i = SinhalaSticker.cache[key] { return i }
        let fmt = UIGraphicsImageRendererFormat(); fmt.opaque = false; fmt.scale = 1
        let img = UIGraphicsImageRenderer(size: CGSize(width: size, height: size), format: fmt).image { ctx in
            let k = size / 512
            let card = CGRect(x: 26 * k, y: 120 * k, width: 460 * k, height: 300 * k)
            let path = UIBezierPath(roundedRect: card, cornerRadius: 70 * k)
            let cg = ctx.cgContext
            cg.saveGState()
            cg.setShadow(offset: CGSize(width: 0, height: 10 * k), blur: 22 * k, color: UIColor.black.withAlphaComponent(0.3).cgColor)
            UIColor.white.setFill(); path.fill()
            cg.restoreGState()
            cg.saveGState()
            path.addClip()
            let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [KBTheme.hex(colors.0).cgColor, KBTheme.hex(colors.1).cgColor] as CFArray, locations: [0, 1])!
            cg.drawLinearGradient(g, start: card.origin, end: CGPoint(x: card.maxX, y: card.maxY), options: [])
            cg.restoreGState()
            // white border
            UIColor.white.setStroke(); path.lineWidth = 12 * k; path.stroke()
            // emoji badge on top
            let e = NSAttributedString(string: emoji, attributes: [.font: UIFont.systemFont(ofSize: 150 * k)])
            let es = e.size()
            e.draw(at: CGPoint(x: (size - es.width) / 2, y: 6 * k))
            // the Sinhala words, as big as fit
            let para = NSMutableParagraphStyle(); para.alignment = .center; para.lineBreakMode = .byWordWrapping
            var fs: CGFloat = 92 * k
            let box = card.insetBy(dx: 30 * k, dy: 70 * k).offsetBy(dx: 0, dy: 34 * k)
            var attr: NSAttributedString
            repeat {
                attr = NSAttributedString(string: text, attributes: [
                    .font: UIFont.systemFont(ofSize: fs, weight: .heavy), .foregroundColor: UIColor.white, .paragraphStyle: para,
                    .strokeColor: UIColor.black.withAlphaComponent(0.25), .strokeWidth: -3,
                ])
                let h = attr.boundingRect(with: CGSize(width: box.width, height: .greatestFiniteMagnitude), options: [.usesLineFragmentOrigin], context: nil).height
                if h <= box.height + 40 * k { break }
                fs -= 6 * k
            } while fs > 30 * k
            let h = attr.boundingRect(with: CGSize(width: box.width, height: .greatestFiniteMagnitude), options: [.usesLineFragmentOrigin], context: nil).height
            attr.draw(with: CGRect(x: box.minX, y: box.midY - h / 2, width: box.width, height: h), options: [.usesLineFragmentOrigin], context: nil)
        }
        if size <= 200 { SinhalaSticker.cache[key] = img }
        return img
    }
}
