import Foundation

/// The clipboard history file shared by the keyboard (which records it) and the app (Clipboard manager).
/// Both sides reload it when the other one changed it, so a delete in the app is never undone by the keyboard.
enum ClipboardFile {
    struct Item: Codable, Equatable, Identifiable {
        var text: String
        var pinned: Bool
        var date: Date
        var id: String { text }
    }

    static var url: URL { SharedStore.shared.fileURL("clipboard.json") }

    static func load(_ url: URL = url) -> [Item] {
        guard let d = try? Data(contentsOf: url), let v = try? JSONDecoder().decode([Item].self, from: d) else { return [] }
        return v
    }

    static func save(_ items: [Item], _ url: URL = url) {
        if let d = try? JSONEncoder().encode(items) { try? d.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]) }
    }

    /// modification date of our own App Group file (File Timestamp reason C617.1); nil when there is no file
    static func modified(_ url: URL = url) -> Date? {
        (try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date
    }

    /// pinned first, then newest; optional text search
    static func sorted(_ items: [Item], matching q: String = "") -> [Item] {
        let q = q.trimmingCharacters(in: .whitespacesAndNewlines)
        let f = q.isEmpty ? items : items.filter { $0.text.localizedCaseInsensitiveContains(q) }
        return f.filter(\.pinned) + f.filter { !$0.pinned }.sorted { $0.date > $1.date }
    }
}
