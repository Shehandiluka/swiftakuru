#if SHOTS
import UIKit

/// App Store screenshot builds only: plays the demo the app asked for (see App/ShotSetup.swift).
/// The command is the number of invisible U+2063 marks at the end of the text before the cursor.
extension KeyboardViewController {
    static let shotMark: Character = "\u{2063}"

    func runShotScript() {
        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        let n = before.reversed().prefix { $0 == Self.shotMark }.count
        let commands = ["singlish", "wije", "ai", "translate", "clipboard"]
        guard n > 0, n <= commands.count else { return }
        let cmd = commands[n - 1]
        store[bool: SharedStore.K.seasonFx] = false
        store[bool: SharedStore.K.wijesekara] = cmd == "wije"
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
            default: break
            }
        }
    }
}

/// the demo marks are not part of the message
func shotClean(_ s: String) -> String { s.replacingOccurrences(of: "\u{2063}", with: "").trimmingCharacters(in: .whitespacesAndNewlines) }
#endif
