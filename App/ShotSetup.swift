import Foundation

/// App Store screenshot builds only (`SHOTS` compile flag). The `-shotKB` launch argument picks the keyboard demo;
/// it reaches the keyboard as invisible U+2063 marks at the end of the demo text (an App Group may not be shared
/// in the simulator). Normal builds: `active` is false and `marker` is empty.
enum ShotSetup {
    static let commands = ["singlish", "wije", "ai", "translate", "clipboard",
                           "kb-letters", "kb-shift", "kb-numbers", "kb-symbols", "kb-sinhala1", "kb-sinhala2", "kb-sinhala3",
                           "p-more", "p-emoji", "p-gif", "p-stickers", "p-recent", "p-clipboard", "p-ai", "p-translate",
                           "p-settings", "p-settings-mid", "p-settings-end", "p-secret", "kb-voice", "demo-translate", "demo-ai", "demo-type"]
    #if SHOTS
    static var active: Bool { UserDefaults.standard.string(forKey: "shotTab") != nil }
    static var marker: String {
        guard let kb = UserDefaults.standard.string(forKey: "shotKB"), let i = commands.firstIndex(of: kb) else { return "" }
        return String(repeating: "\u{2063}", count: i + 1)
    }
    #else
    static let active = false
    static let marker = ""
    #endif

    static func run() {
        #if SHOTS
        let d = SharedStore.shared.defaults
        d.set(true, forKey: "kb.fullAccess")   // shot builds draw the keyboard as with Full Access ON
        d.set(false, forKey: SharedStore.K.seasonFx)
        if UserDefaults.standard.string(forKey: "shotKB") == "kb-voice" { VoiceInbox.put("මම හෙට උදේ එනවා") } else { VoiceInbox.clear() }
        #endif
    }
}
