import SwiftUI

// Swift Akuru 2.x app layout (same as Android): Home · Studio · Smart · Privacy · Account

private var sd: UserDefaults { SharedStore.shared.defaults }

// MARK: - Studio: look & feel of the keyboard
struct StudioTab: View {
    @AppStorage(SharedStore.K.theme, store: sd) var themeId = "swift"
    @AppStorage(SharedStore.K.keyGap, store: sd) var gap = 1
    @AppStorage(SharedStore.K.fontScale, store: sd) var font = 1
    @AppStorage(SharedStore.K.keyShape, store: sd) var shape = 1
    @AppStorage(SharedStore.K.keyBorders, store: sd) var borders = false
    @AppStorage(SharedStore.K.keyHeight, store: sd) var keyHeight = 50.0
    @AppStorage(SharedStore.K.numberRow, store: sd) var numberRow = false
    @AppStorage(SharedStore.K.keyHints, store: sd) var keyHints = true
    @AppStorage(SharedStore.K.wijesekara, store: sd) var wijesekara = false
    @AppStorage(SharedStore.K.sound, store: sd) var sound = true
    @AppStorage(SharedStore.K.haptics, store: sd) var haptics = true
    @AppStorage(SharedStore.K.smartBackspace, store: sd) var smartBack = false
    /// `-shotScreen themes` launch argument (App Store screenshots) opens Themes
    @State private var shotThemes = UserDefaults.standard.string(forKey: "shotScreen") == "themes"

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink { ThemesView() } label: {
                        HStack(spacing: 12) {
                            ThemeSwatch(t: KBTheme.named(themeId), selected: false).frame(width: 96).scaleEffect(0.8)
                            VStack(alignment: .leading) {
                                Text("Themes").font(.headline)
                                Text(KBTheme.named(themeId).name).font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                Section {
                    Picker("Key size", selection: $keyHeight) { Text("Small").tag(45.0); Text("Medium").tag(50.0); Text("Large").tag(56.0) }
                    Picker("Key gap", selection: $gap) { Text("අඩු").tag(0); Text("Normal").tag(1); Text("වැඩි").tag(2) }
                    Picker("අකුරු size", selection: $font) { Text("කුඩා").tag(0); Text("Normal").tag(1); Text("ලොකු").tag(2) }
                    Picker("Key shape", selection: $shape) { Text("Square").tag(0); Text("Round").tag(1); Text("Pill").tag(2) }
                    Toggle("Key borders", isOn: $borders)
                    Toggle("Number row", isOn: $numberRow)
                    Toggle("Key එක උඩ සිංහල අකුර (hint)", isOn: $keyHints)
                    Toggle("Smart backspace (space එකට පස්සේ වචනය ආයේ edit කරන්න)", isOn: $smartBack)
                } header: { Text("Key style") } footer: { Text("Keyboard එක ආයේ open කළාම අලුත් පෙනුම එනවා.") }
                Section("සිංහල layout") {
                    Picker("Layout", selection: $wijesekara) { Text("Singlish (amma → අම්මා)").tag(false); Text("Wijesekara").tag(true) }.pickerStyle(.segmented)
                    NavigationLink { GuideView() } label: { Label("Singlish guide", systemImage: "character.book.closed") }
                }
                Section("Sound & vibration") {
                    Toggle("Key sound", isOn: $sound)
                    Toggle("Vibration", isOn: $haptics)
                }
                Section {
                    NavigationLink { MoreView() } label: { Label("Text shortcuts · ඉගෙනගත් වචන", systemImage: "text.badge.plus") }
                }
            }
            .navigationTitle("Studio")
            .navigationDestination(isPresented: $shotThemes) { ThemesView() }
            .onDisappear { SharedStore.shared.backupSettings() }
        }
    }
}

// MARK: - Smart: AI, translate, chat
struct SmartTab: View {
    @StateObject private var chat = ChatService.shared
    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink { TranslateView(input: .none).navigationTitle("🌐 Translate & Reply") } label: {
                        row("character.bubble.fill", "Translate & Reply", "ඕනම භාෂාවක් · voice message", [.purple, .blue])
                    }
                    NavigationLink { AISettingsView() } label: {
                        row("sparkles", "Swift AI", "Fix · Improve · Summary · Email · Replies · Ask AI", [.pink, .purple])
                    }
                    NavigationLink { VoiceTypingView() } label: {
                        row("mic.fill", "Voice typing", "කතා කරලා ලියන්න · සිංහල · English", [.red, .orange])
                    }
                    NavigationLink { NewsView() } label: {
                        row("newspaper.fill", "Swift News", "ලංකාවේ අලුත්ම ප්‍රවෘත්ති", [.orange, .red])
                    }
                } footer: { Text("Swift AI දැන් free — API key එකක් ඕන නැහැ. Keyboard එකේ ✨ ඔබන්න.") }
                Section("Swift Chat") {
                    NavigationLink { ChatGate { ChatListView() }.navigationTitle("Chats") } label: { Label("Chats", systemImage: "bubble.left.and.bubble.right") }
                    NavigationLink { ChatGate { SecretGateView() }.navigationTitle("Secret Chat") } label: { Label("Secret Chat", systemImage: "lock") }
                    NavigationLink { ChatGate { SearchView() }.navigationTitle("Search") } label: { Label("Phone number එකෙන් හොයන්න", systemImage: "magnifyingglass") }
                }
            }
            .navigationTitle("Smart")
        }
        .environmentObject(chat)
    }

    private func row(_ icon: String, _ title: String, _ sub: String, _ colors: [Color]) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).font(.system(size: 17, weight: .semibold)).foregroundStyle(.white)
                .frame(width: 38, height: 38)
                .background(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(sub).font(.caption).foregroundStyle(.secondary)
            }
        }.padding(.vertical, 2)
    }
}

// MARK: - Privacy
struct PrivacyTab: View {
    @AppStorage(SharedStore.K.privateMode, store: sd) var privateMode = false
    @AppStorage(SharedStore.K.learnWords, store: sd) var learn = true
    @AppStorage(SharedStore.K.clipAuto, store: sd) var clipAuto = false
    @AppStorage(SharedStore.K.clipDays, store: sd) var clipDays = 3
    @AppStorage(SharedStore.K.nextWord, store: sd) var nextWord = true
    @AppStorage(SharedStore.K.translateHistory, store: sd) var trHistory = true
    @StateObject private var chat = ChatService.shared
    @State private var confirmWords = false
    @State private var msg = ""

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Toggle(isOn: $privateMode) {
                        Label { VStack(alignment: .leading) { Text("Private mode").font(.headline); Text("වචන ඉගෙනගන්නේ නැහැ · clipboard save නැහැ · AI, translate, GIF off").font(.caption).foregroundStyle(.secondary) } }
                            icon: { Image(systemName: privateMode ? "eye.slash.fill" : "eye.slash").foregroundStyle(.orange) }
                    }.tint(.orange)
                } footer: { Text("Keyboard එකේ ⋯ → Private mode වලිනුත් on/off කරන්න පුළුවන්.") }
                Section("ඉගෙනගැනීම") {
                    Toggle("මම type කරන වචන ඉගෙනගන්න", isOn: $learn)
                    Toggle("ඊළඟ වචනය යෝජනා කරන්න", isOn: $nextWord)
                    Button("ඉගෙනගත් වචන ඔක්කොම මකන්න", role: .destructive) { confirmWords = true }
                }
                Section {
                    NavigationLink { ClipboardManagerView() } label: { Label("Clipboard manager (හොයන්න · pin · මකන්න)", systemImage: "doc.on.clipboard") }
                    Toggle("Copy කරන දේ auto save කරන්න", isOn: $clipAuto)
                    Picker("Auto-delete", selection: $clipDays) { Text("දවස 1").tag(1); Text("දවස 3").tag(3); Text("දවස 7").tag(7); Text("මකන්න එපා").tag(0) }
                    Button("Clipboard history මකන්න", role: .destructive) {
                        try? FileManager.default.removeItem(at: SharedStore.shared.fileURL("clipboard.json"))
                        msg = "✓ Clipboard history මැකුවා"
                    }
                } header: { Text("Clipboard") } footer: { Text("Password, OTP code, card numbers කවදාවත් save වෙන්නේ නැහැ. Pin කරපු ඒවා auto-delete වෙන්නේ නැහැ.") }
                Section {
                    Toggle("Translate කරන ඒවා history එකේ තියාගන්න", isOn: $trHistory)
                    Button("Translation history මකන්න (★ ඒවා ඇතුළුව)", role: .destructive) {
                        TranslationHistory.shared.clear(includingFavorites: true)
                        msg = "✓ Translation history මැකුවා"
                    }
                } header: { Text("Translate") } footer: { Text("History තියෙන්නේ මේ phone එකේ විතරයි, upload වෙන්නේ නැහැ. Private mode එකේදී save වෙන්නේ නැහැ.") }
                if chat.isSignedIn {
                    Section("Swift Chat") {
                        NavigationLink { PrivacyView() } label: { Label("Chat privacy · blocked", systemImage: "hand.raised") }
                        NavigationLink { SecretSettingsView() } label: { Label("Secret Chat PIN / Face ID", systemImage: "lock") }
                        NavigationLink { SecurityView() } label: { Label("Security & account", systemImage: "checkmark.shield") }
                    }
                }
                Section {
                    Text("ඔයා type කරන දේ phone එකේම තියෙනවා. Internet එකට යන්නේ ඔයා ✨ AI / 🌐 Translate / GIF ඔබපු වෙලාවට ඒ text එක විතරයි. Password fields වල iOS අපේ keyboard එක පෙන්නන්නේවත් නැහැ.")
                        .font(.footnote).foregroundStyle(.secondary)
                    if !msg.isEmpty { Text(msg).font(.footnote).foregroundStyle(.green) }
                }
            }
            .navigationTitle("Privacy")
            .confirmationDialog("ඉගෙනගත් වචන ඔක්කොම මකන්නද?", isPresented: $confirmWords, titleVisibility: .visible) {
                Button("මකන්න", role: .destructive) { WordStore.shared.forgetAll(); msg = "✓ වචන මැකුවා" }
            }
            .onDisappear { SharedStore.shared.backupSettings() }
        }
        .environmentObject(chat)
    }
}

// MARK: - Account
struct AccountTab: View {
    @AppStorage("appearance", store: sd) var appearance = 0
    @StateObject private var chat = ChatService.shared
    var body: some View {
        NavigationStack {
            List {
                Section("Swift Akuru account") {
                    NavigationLink { AccountView() } label: { Label(AppAccount.shared.signedIn ? (AppAccount.shared.profile?.email ?? "Account") : "Google එකෙන් Sign in", systemImage: "person.crop.circle") }
                }
                Section("Swift Chat account") {
                    if chat.isSignedIn {
                        NavigationLink { ProfileView() } label: {
                            HStack(spacing: 12) {
                                Avatar(name: chat.account?.displayName ?? "?", base64: chat.me?.avatar, size: 44)
                                VStack(alignment: .leading) {
                                    Text(chat.account?.displayName ?? "").font(.headline)
                                    Text(PhoneNumber.display(chat.account?.phone ?? "")).font(.subheadline).foregroundStyle(.secondary)
                                }
                            }
                        }
                    } else {
                        NavigationLink { ChatGate { EmptyView() } } label: { Label("Chat account එකක් හදන්න", systemImage: "person.badge.plus") }
                    }
                }
                Section("App පෙනුම") {
                    Picker("Appearance", selection: $appearance) { Text("System").tag(0); Text("Dark").tag(1); Text("Light").tag(2) }.pickerStyle(.segmented)
                }
                Section {
                    NavigationLink { SetupGuideScreen() } label: { Label("Setup guide · Full Access ගැන", systemImage: "questionmark.circle") }
                    NavigationLink { MoreView() } label: { Label("Updates · keyboard health · about", systemImage: "info.circle") }
                    Link(destination: URL(string: "https://swiftlabslk.com")!) { Label("swiftlabslk.com", systemImage: "safari") }
                } footer: { Text("Swift Akuru v\(UpdateChecker.currentVersion) (build \(UpdateChecker.currentBuild)) · Swift Labs") }
            }
            .navigationTitle("Account")
            .task { await chat.loadProfile() }
        }
        .environmentObject(chat)
    }
}

// MARK: - News
struct NewsItem: Codable, Identifiable, Equatable {
    let id: String
    let title: String
    let summary: String?
    let link: String?
    let source: String?
    let n: Int?
    let tier: String?
    let created: Double?
    // Swift News (server 2026-12-31+): our short rewrite, the outlets it came from, and an AI picture
    var points: [String]? = nil
    var sources: [String]? = nil
    var image: String? = nil
    var imageAI: Bool? = nil
    var rewritten: Bool? = nil

    var imageURL: URL? {
        guard let i = image, !i.isEmpty else { return nil }
        return i.hasPrefix("http") ? URL(string: i) : URL(string: i, relativeTo: Translator.server)?.absoluteURL
    }
}

/// Saved news (on this phone only).
enum NewsBookmarks {
    static var url: URL { SharedStore.shared.fileURL("news_bookmarks.json") }
    static func load() -> [NewsItem] { (try? JSONDecoder().decode([NewsItem].self, from: Data(contentsOf: url))) ?? [] }
    static func toggle(_ it: NewsItem) -> [NewsItem] {
        var all = load()
        if let i = all.firstIndex(where: { $0.id == it.id }) { all.remove(at: i) } else { all.insert(it, at: 0) }
        if let d = try? JSONEncoder().encode(Array(all.prefix(300))) { try? d.write(to: url, options: .atomic) }
        return all
    }
}

struct NewsView: View {
    @AppStorage("newsLang", store: sd) var lang = "si"
    @State private var items: [NewsItem] = []
    @State private var saved: [NewsItem] = NewsBookmarks.load()
    @State private var showSaved = false
    @State private var query = ""
    @State private var loading = false
    @State private var error: String?
    @Environment(\.openURL) private var openURL

    private var shown: [NewsItem] {
        let base = showSaved ? saved : items
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return base }
        return base.filter { $0.title.localizedCaseInsensitiveContains(q) || ($0.summary ?? "").localizedCaseInsensitiveContains(q) || ($0.source ?? "").localizedCaseInsensitiveContains(q) }
    }

    var body: some View {
        List {
            Picker("Language", selection: $lang) { Text("සිංහල").tag("si"); Text("English").tag("en") }.pickerStyle(.segmented)
                .listRowBackground(Color.clear)
            Picker("", selection: $showSaved) { Text("අලුත්ම").tag(false); Text("★ Save කරපු (\(saved.count))").tag(true) }.pickerStyle(.segmented)
                .listRowBackground(Color.clear)
            if !showSaved, let e = error { Text(e).foregroundStyle(.secondary) }
            if showSaved && saved.isEmpty { Text("Save කරපු ප්‍රවෘත්ති නැහැ. ප්‍රවෘත්තියක ★ ඔබන්න.").foregroundStyle(.secondary) }
            if !showSaved && loading && items.isEmpty { HStack { Spacer(); ProgressView(); Spacer() } }
            if !query.isEmpty && shown.isEmpty { Text("\"\(query)\" හම්බුණේ නැහැ.").foregroundStyle(.secondary) }
            ForEach(shown) { it in
                VStack(alignment: .leading, spacing: 6) {
                    Button { if let l = it.link, let u = URL(string: l) { openURL(u) } } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 6) {
                                if it.tier == "breaking" { Text("BREAKING").font(.caption2.bold()).foregroundStyle(.white).padding(.horizontal, 6).padding(.vertical, 2).background(Color.red).clipShape(Capsule()) }
                                Text(it.source ?? "").font(.caption).foregroundStyle(.secondary)
                                if let n = it.n, n > 1 { Text("· sources \(n)").font(.caption).foregroundStyle(.secondary) }
                                Spacer()
                                if let c = it.created { Text(Self.ago(c)).font(.caption2).foregroundStyle(.secondary) }
                            }
                            if let u = it.imageURL {
                                AsyncImage(url: u) { phase in
                                    if let img = phase.image { img.resizable().aspectRatio(16 / 9, contentMode: .fill) }
                                    else { Rectangle().fill(Color.secondary.opacity(0.12)).aspectRatio(16 / 9, contentMode: .fit) }
                                }
                                .frame(maxWidth: .infinity)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                                .overlay(alignment: .bottomTrailing) {
                                    if it.imageAI == true {
                                        Text("AI රූපය").font(.caption2.bold()).foregroundStyle(.white)
                                            .padding(.horizontal, 6).padding(.vertical, 2).background(.black.opacity(0.55)).clipShape(Capsule()).padding(6)
                                    }
                                }
                                .accessibilityHidden(true)
                            }
                            Text(it.title).font(.headline).foregroundStyle(.primary)
                            if let s = it.summary, !s.isEmpty { Text(s).font(.subheadline).foregroundStyle(.secondary).lineLimit(it.rewritten == true ? 6 : 3) }
                            if let pts = it.points, !pts.isEmpty {
                                VStack(alignment: .leading, spacing: 3) {
                                    ForEach(pts, id: \.self) { p in
                                        HStack(alignment: .top, spacing: 6) { Text("•").foregroundStyle(.tint); Text(p).font(.subheadline) }
                                    }
                                }
                            }
                            if let src = it.sources, !src.isEmpty {
                                Text("මූලාශ්‍ර: " + src.joined(separator: ", ")).font(.caption2).foregroundStyle(.secondary)
                            }
                        }
                    }.buttonStyle(.plain)
                    HStack(spacing: 18) {
                        let isSaved = saved.contains { $0.id == it.id }
                        Button { saved = NewsBookmarks.toggle(it) } label: { Label(isSaved ? "Saved" : "Save", systemImage: isSaved ? "star.fill" : "star") }
                            .tint(isSaved ? Color.yellow : Color.secondary)
                        if let l = it.link, let u = URL(string: l) {
                            ShareLink(item: u, subject: Text(it.title), message: Text(it.title)) { Label("Share", systemImage: "square.and.arrow.up") }
                        }
                    }
                    .font(.caption).buttonStyle(.borderless).labelStyle(.titleAndIcon)
                }.padding(.vertical, 4)
            }
        }
        .searchable(text: $query, prompt: "ප්‍රවෘත්ති හොයන්න")
        .navigationTitle("Swift News")
        .task(id: lang) { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        loading = true; defer { loading = false }
        var c = URLComponents(url: Translator.server.appendingPathComponent("v1/app/news"), resolvingAgainstBaseURL: false)!
        c.queryItems = [URLQueryItem(name: "lang", value: lang)]
        do {
            let (data, _) = try await URLSession.shared.data(from: c.url!)
            struct R: Decodable { let items: [NewsItem] }
            let r = try JSONDecoder().decode(R.self, from: data)
            items = r.items
            error = items.isEmpty ? "තවම ප්‍රවෘත්ති නැහැ. ටිකකින් ආයේ බලන්න." : nil
        } catch {
            self.error = "ප්‍රවෘත්ති ගන්න බැරි වුණා. Internet එක බලලා පහළට ඇදලා refresh කරන්න."
        }
    }

    static func ago(_ t: Double) -> String {
        let s = Date().timeIntervalSince1970 - (t > 1e12 ? t / 1000 : t)
        if s < 3600 { return "මිනිත්තු \(max(1, Int(s / 60)))" }
        if s < 86400 { return "පැය \(Int(s / 3600))" }
        return "දින \(Int(s / 86400))"
    }
}

/// Account → Setup guide: the onboarding pages again.
struct SetupGuideScreen: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View { OnboardingView { dismiss() }.navigationBarTitleDisplayMode(.inline) }
}
