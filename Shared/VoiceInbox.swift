import Foundation

/// Text dictated in the app's Voice Typing screen, waiting for the keyboard (iOS doesn't let a keyboard use the
/// microphone). The keyboard shows a 🎤 button for it for 15 minutes; tapping inserts it once.
enum VoiceInbox {
    static let ttl: TimeInterval = 15 * 60
    private static let kText = "voiceInbox.text", kTime = "voiceInbox.time", kId = "voiceInbox.id"
    /// the keyboard remembers what it already inserted in its own defaults (writing the App Group needs Full Access)
    private static let kUsed = "voiceInbox.used"

    static func put(_ text: String, defaults d: UserDefaults = SharedStore.shared.defaults, now: Date = Date()) {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        d.set(String(t.prefix(5000)), forKey: kText)
        d.set(now.timeIntervalSince1970, forKey: kTime)
        d.set(UUID().uuidString, forKey: kId)
    }

    /// (id, text) when something fresh is waiting that this keyboard has not inserted yet
    static func pending(defaults d: UserDefaults = SharedStore.shared.defaults, used: UserDefaults = .standard, now: Date = Date()) -> (id: String, text: String)? {
        guard let t = d.string(forKey: kText), !t.isEmpty, let id = d.string(forKey: kId) else { return nil }
        guard now.timeIntervalSince1970 - d.double(forKey: kTime) < ttl else { return nil }
        guard used.string(forKey: kUsed) != id else { return nil }
        return (id, t)
    }

    static func markUsed(_ id: String, used: UserDefaults = .standard) { used.set(id, forKey: kUsed) }

    static func clear(defaults d: UserDefaults = SharedStore.shared.defaults) {
        for k in [kText, kTime, kId] { d.removeObject(forKey: k) }
    }
}
