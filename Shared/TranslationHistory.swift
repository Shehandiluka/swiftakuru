import Foundation

/// Translations you made in the app / share sheet, kept only on this phone (App Group file), never uploaded.
/// Nothing is saved in Private mode or when "Translation history" is off (Privacy tab).
final class TranslationHistory {
    struct Entry: Codable, Equatable, Identifiable {
        var id = UUID()
        var date = Date()
        var source: String          // the message (or "🎤 transcript" of a voice note)
        var sourceLang: String      // language name as detected
        var target: String          // language code it was translated into
        var translation: String
        var favorite = false
    }

    static let shared = TranslationHistory()
    static let maxKept = 100        // favourites are kept on top of this

    private let url: URL
    private(set) var entries: [Entry] = []

    init(url: URL = SharedStore.shared.fileURL("translate_history.json")) {
        self.url = url
        load()
    }

    var enabled: Bool {
        let d = SharedStore.shared.defaults
        return (d.object(forKey: SharedStore.K.translateHistory) as? Bool ?? true) && !d.bool(forKey: SharedStore.K.privateMode)
    }

    func load() {
        guard let d = try? Data(contentsOf: url), let v = try? JSONDecoder().decode([Entry].self, from: d) else { entries = []; return }
        entries = v
    }

    /// Newest first. The same source → target again replaces the old entry (keeps its star).
    @discardableResult
    func add(source: String, sourceLang: String, target: String, translation: String, force: Bool = false) -> Entry? {
        guard force || enabled else { return nil }
        let src = String(source.trimmingCharacters(in: .whitespacesAndNewlines).prefix(2000))
        let out = String(translation.trimmingCharacters(in: .whitespacesAndNewlines).prefix(4000))
        guard !src.isEmpty, !out.isEmpty else { return nil }
        var e = Entry(source: src, sourceLang: sourceLang, target: target, translation: out)
        if let i = entries.firstIndex(where: { $0.source == src && $0.target == target }) {
            e.favorite = entries[i].favorite
            entries.remove(at: i)
        }
        entries.insert(e, at: 0)
        trim()
        save()
        return e
    }

    func toggleFavorite(_ id: UUID) {
        guard let i = entries.firstIndex(where: { $0.id == id }) else { return }
        entries[i].favorite.toggle()
        save()
    }

    func remove(_ id: UUID) { entries.removeAll { $0.id == id }; save() }

    /// Clears the history; favourites stay unless `includingFavorites`.
    func clear(includingFavorites: Bool = false) {
        entries = includingFavorites ? [] : entries.filter(\.favorite)
        save()
    }

    var favorites: [Entry] { entries.filter(\.favorite) }

    func search(_ q: String) -> [Entry] {
        let q = q.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return entries }
        return entries.filter { $0.source.localizedCaseInsensitiveContains(q) || $0.translation.localizedCaseInsensitiveContains(q) }
    }

    private func trim() {
        var kept = 0
        entries = entries.filter { e in
            if e.favorite { return true }
            kept += 1
            return kept <= Self.maxKept
        }
    }

    private func save() {
        guard let d = try? JSONEncoder().encode(entries) else { return }
        try? d.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}
