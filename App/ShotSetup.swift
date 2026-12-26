import Foundation

/// App Store screenshot builds only (`SHOTS` compile flag): the `-shotKB` launch argument tells the keyboard
/// which demo to show (singlish · wije · ai · translate · clipboard). Normal builds do nothing here.
enum ShotSetup {
    static func run() {
        #if SHOTS
        let std = UserDefaults.standard, d = SharedStore.shared.defaults
        let kb = std.string(forKey: "shotKB") ?? ""
        d.set(kb, forKey: "shot.kb")
        d.set(UUID().uuidString, forKey: "shot.kb.id")
        SharedStore.shared.layout = "singlish"
        d.set(false, forKey: SharedStore.K.seasonFx)   // no Christmas snow in store screenshots
        d.set(kb == "wije", forKey: SharedStore.K.wijesekara)
        if kb == "clipboard" {
            // general demo items only (nothing personal)
            let now = Date().timeIntervalSinceReferenceDate
            let items: [(String, Bool)] = [
                ("ස්තූතියි! හෙට හමුවෙමු 🙏", true),
                ("Meeting moved to 3.30 PM 📅", true),
                ("සුභ උපන්දිනයක් වේවා! 🎂", false),
                ("Shopping list: bread, milk, eggs", false),
                ("https://akuru.swiftlabslk.com", false),
            ]
            let json = items.enumerated().map { ["text": $1.0, "pinned": $1.1, "date": now - Double($0) * 600] as [String: Any] }
            if let data = try? JSONSerialization.data(withJSONObject: json) { try? data.write(to: SharedStore.shared.fileURL("clipboard.json")) }
        }
        #endif
    }
}
