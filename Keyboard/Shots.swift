#if SHOTS
import UIKit

/// App Store screenshot builds only: plays the demo the app asked for (see App/ShotSetup.swift).
/// The command is the number of invisible U+2063 marks at the end of the text before the cursor.
extension KeyboardViewController {
    static let shotMark: Character = "\u{2063}"

    func runShotScript() {
        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        let n = before.reversed().prefix { $0 == Self.shotMark }.count
        let commands = shotCommands
        guard n > 0, n <= commands.count else { return }
        let cmd = commands[n - 1]
        store[bool: SharedStore.K.seasonFx] = false
        store[bool: SharedStore.K.wijesekara] = cmd == "wije"
        page = .letters; shift = 0
        store.layout = "singlish"
        applySettings(); rebuildKeys(); updateSeason(); refreshBar()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            guard let self = self else { return }
            switch cmd {
            case "singlish":
                for (i, c) in "kohomadha".enumerated() {
                    DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.3) { self.typeChar(String(c)) }
                }
            case "ai":
                let p = AIPanel(kb: self)
                self.showPanel(p)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { p.shotRun(.fix) }
            case "translate":
                let p = TranslatePanel(kb: self)
                self.showPanel(p)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { p.shotTyped() }
            case "clipboard":
                // general demo items only (nothing personal)
                let cs = ClipboardStore.shared
                for (t, pin) in [("https://akuru.swiftlabslk.com", false), ("Shopping list: bread, milk, eggs", false), ("සුභ උපන්දිනයක් වේවා! 🎂", false),
                                 ("Meeting moved to 3.30 PM 📅", true), ("ස්තූතියි! හෙට හමුවෙමු 🙏", true)] {
                    cs.add(t)
                    if pin, cs.items.first(where: { $0.text == t })?.pinned == false { cs.togglePin(t) }
                }
                self.showPanel(ClipboardPanel(kb: self))
            // every keyboard page / panel as it opens (nothing is changed)
            case "kb-letters": break
            case "kb-shift": self.shift = 1; self.rebuildKeys()
            case "kb-numbers": self.page = .numbers; self.rebuildKeys()
            case "kb-symbols": self.page = .symbols; self.rebuildKeys()
            case "kb-sinhala1": self.page = .sinhala1; self.rebuildKeys()
            case "kb-sinhala2": self.page = .sinhala2; self.rebuildKeys()
            case "kb-sinhala3": self.page = .sinhala3; self.rebuildKeys()
            case "p-more": self.showPanel(MorePanel(kb: self))
            case "p-emoji": self.showPanel(EmojiPanel(kb: self))
            case "p-gif": self.showPanel(GifPanel(kb: self, mode: .gif))
            case "p-stickers": self.showPanel(GifPanel(kb: self, mode: .stickers))
            case "p-recent": self.showPanel(GifPanel(kb: self, mode: .recent))
            case "p-clipboard": self.showPanel(ClipboardPanel(kb: self))
            case "p-ai": self.showPanel(AIPanel(kb: self))
            case "p-translate": self.showPanel(TranslatePanel(kb: self))
            case "p-settings", "p-settings-mid", "p-settings-end":
                let p = SettingsPanel(kb: self)
                self.showPanel(p)
                if cmd != "p-settings" {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                        guard let sv = p.subviews.compactMap({ $0 as? UIScrollView }).first else { return }
                        let maxY = max(0, sv.contentSize.height - sv.bounds.height)
                        sv.setContentOffset(CGPoint(x: 0, y: cmd == "p-settings-end" ? maxY : maxY / 2), animated: false)
                    }
                }
            case "p-secret": self.tool("secret")
            case "kb-voice": self.refreshBar()
            default: break
            }
        }
    }
}

/// keyboard demos, in marker order (must match App/ShotSetup.swift)
let shotCommands = ["singlish", "wije", "ai", "translate", "clipboard",
                    "kb-letters", "kb-shift", "kb-numbers", "kb-symbols", "kb-sinhala1", "kb-sinhala2", "kb-sinhala3",
                    "p-more", "p-emoji", "p-gif", "p-stickers", "p-recent", "p-clipboard", "p-ai", "p-translate",
                    "p-settings", "p-settings-mid", "p-settings-end", "p-secret", "kb-voice"]

/// the demo marks are not part of the message
func shotClean(_ s: String) -> String { s.replacingOccurrences(of: "\u{2063}", with: "").trimmingCharacters(in: .whitespacesAndNewlines) }
#endif
