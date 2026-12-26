#if SHOTS
import UIKit

/// App Store screenshot builds only: plays the demo the app asked for (see App/ShotSetup.swift).
extension KeyboardViewController {
    private static var lastShotId = ""

    func runShotScript() {
        let d = SharedStore.shared.defaults
        guard let cmd = d.string(forKey: "shot.kb"), !cmd.isEmpty, let id = d.string(forKey: "shot.kb.id"), id != Self.lastShotId else { return }
        Self.lastShotId = id
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
            guard let self = self else { return }
            switch cmd {
            case "singlish":
                for (i, c) in "kohomada".enumerated() {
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
                ClipboardStore.shared.shotReload()
                self.showPanel(ClipboardPanel(kb: self))
            default: break
            }
        }
    }
}
#endif
