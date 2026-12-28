import SwiftUI

/// First run: what Swift Akuru is, how to add the keyboard, what "Allow Full Access" really does, privacy.
/// Shown once to new users (keyboard not added yet); also opened from Account → Setup guide.
struct OnboardingView: View {
    var onDone: () -> Void
    @State private var page = 0
    @State private var kbOn = AppAccount.keyboardEnabled
    @Environment(\.scenePhase) private var phase

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $page) {
                welcome.tag(0)
                addKeyboard.tag(1)
                fullAccess.tag(2)
                privacy.tag(3)
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))
            HStack {
                Button("පස්සේ") { onDone() }.foregroundStyle(.secondary)
                Spacer()
                Button(page < 3 ? "ඊළඟ" : "පටන් ගමු") { if page < 3 { withAnimation { page += 1 } } else { onDone() } }
                    .buttonStyle(.borderedProminent)
            }
            .padding(.horizontal, 24).padding(.vertical, 16)
        }
        .onChange(of: phase) { p in if p == .active { kbOn = AppAccount.keyboardEnabled } }
    }

    private func pageView<C: View>(_ icon: String, _ title: String, @ViewBuilder _ content: () -> C) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Image(systemName: icon).font(.system(size: 44, weight: .semibold)).foregroundStyle(.tint).padding(.top, 36)
                Text(title).font(.largeTitle.bold())
                content()
            }
            .padding(.horizontal, 24).padding(.bottom, 60)
            .frame(maxWidth: 560, alignment: .leading)
        }
    }

    private var welcome: some View {
        pageView("keyboard.fill", "Swift Akuru") {
            Text("Singlish වලින් type කරන්න — සිංහලෙන් ලියවෙනවා.").font(.title3)
            bullet("character", "amma → අම්ම · kohomadha → කොහොමද · Wijesekara layout එකත් තියෙනවා")
            bullet("sparkles", "Swift AI: grammar fix, improve, summary, email, replies — keyboard එක ඇතුළෙම")
            bullet("character.bubble", "භාෂා 32ක translate & reply")
            bullet("mic", "Voice typing (app එකේ) · GIF · stickers · clipboard · themes 17ක්")
        }
    }

    private var addKeyboard: some View {
        pageView("plus.rectangle.on.rectangle", "Keyboard එක දාන්න") {
            step(1, "පහළ button එක ඔබන්න (iPhone Settings → Swift Akuru open වෙනවා).")
            step(2, "Keyboards → Swift Akuru on කරන්න.")
            step(3, "ඕනම app එකක type කරද්දී 🌐 globe key එක ඔබලා Swift Akuru තෝරන්න.")
            Button { if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) } } label: {
                Label("Settings open කරන්න", systemImage: "gear").frame(maxWidth: .infinity)
            }.buttonStyle(.borderedProminent).padding(.top, 6)
            Label(kbOn ? "Keyboard එක on ✓" : "තවම on කරලා නැහැ", systemImage: kbOn ? "checkmark.circle.fill" : "circle.dashed")
                .foregroundStyle(kbOn ? Color.green : Color.secondary)
        }
    }

    private var fullAccess: some View {
        pageView("lock.open", "\"Allow Full Access\" මොකටද?") {
            Text("iOS කියන්නේ internet, clipboard හෝ app එක්ක data share කරන keyboard එකකට \"Full Access\" ඕන කියලා. ඒක on කරන්නම ඕන නැහැ.")
            Text("Full Access නැතුවත් වැඩ").font(.headline).padding(.top, 4)
            bullet("checkmark", "Singlish / Wijesekara typing, suggestions, ඉගෙනගැනීම, emoji, themes")
            Text("Full Access ඕන").font(.headline).padding(.top, 4)
            bullet("network", "Swift AI, translate, GIF / stickers — ඔබන වෙලාවට ඒ text එක විතරක් අපේ server එකට යනවා")
            bullet("doc.on.clipboard", "Clipboard history, sounds, app settings keyboard එකට ගන්න එක")
            Text("ඔයා type කරන හැම අකුරක්ම (keystrokes) කවදාවත් server එකකට යවන්නේ නැහැ. Password fields වල iOS අපේ keyboard එක පෙන්නන්නෙත් නැහැ.")
                .font(.footnote).foregroundStyle(.secondary)
        }
    }

    private var privacy: some View {
        pageView("hand.raised", "Privacy") {
            bullet("iphone", "ඉගෙනගත් වචන, clipboard, translation history — මේ phone එකේ විතරයි")
            bullet("eye.slash", "Private mode: ඉගෙනගැනීම, clipboard save, AI / translate / GIF ඔක්කොම off")
            bullet("trash", "Privacy tab එකෙන් ඕනම වෙලාවක ඔක්කොම මකන්න පුළුවන්")
            bullet("person.crop.circle", "Sign in කරන්නේ backup එකට විතරයි — ඕන නැත්නම් sign in නොකර පාවිච්චි කරන්න")
            Link("Privacy policy", destination: URL(string: "https://akuru.swiftlabslk.com/privacy")!).padding(.top, 6)
        }
    }

    private func bullet(_ icon: String, _ text: String) -> some View {
        Label { Text(text) } icon: { Image(systemName: icon).foregroundStyle(.tint) }
    }
    private func step(_ n: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(n)").font(.headline).foregroundStyle(.white).frame(width: 28, height: 28).background(Circle().fill(Color.accentColor))
            Text(text)
        }
    }
}
