import SwiftUI
import Speech
import AVFoundation

/// Voice typing. iOS does not allow a keyboard to use the microphone, so you speak here and send the text to the
/// keyboard (🎤 button in the keyboard's top bar) or copy it.
///
/// Two engines, both real:
///  • Apple Speech — live text while you speak; only the languages this iPhone reports
///    (`SFSpeechRecognizer.supportedLocales()`); on-device when the language supports it. Sinhala is not offered by Apple.
///  • Swift Akuru server — record, then the server's AI writes down what you said (works for Sinhala). Needs internet,
///    counts toward the daily voice limit.
struct VoiceTypingView: View {
    enum Engine: String, CaseIterable { case apple, server }

    @StateObject private var live = LiveDictation()
    @StateObject private var recorder = TranslateRecorder()
    @State private var engine: Engine = .server
    @State private var serverLang = Translator.language("si")!
    @AppStorage(SharedStore.K.voiceLocale, store: SharedStore.shared.defaults) private var appleLocale = ""
    @State private var text = ""
    @State private var working = false
    @State private var error: String?
    @State private var note: String?

    private static let serverLangs = ["si", "en", "ta", "he"].compactMap { Translator.language($0) }

    var body: some View {
        Form {
            Section {
                Picker("Engine", selection: $engine) {
                    Text("Swift Akuru (සිංහල)").tag(Engine.server)
                    Text("Apple (live)").tag(Engine.apple)
                }.pickerStyle(.segmented)
                if engine == .server {
                    Picker("කතා කරන භාෂාව", selection: $serverLang) {
                        ForEach(Self.serverLangs, id: \.self) { Text($0.label).tag($0) }
                    }
                } else if live.locales.isEmpty {
                    Text("මේ iPhone එකේ Apple speech recognition නැහැ.").foregroundStyle(.secondary)
                } else {
                    Picker("කතා කරන භාෂාව", selection: $appleLocale) {
                        ForEach(live.locales, id: \.identifier) { l in
                            Text(LiveDictation.name(l) + (LiveDictation.onDevice(l) ? " · offline" : "")).tag(l.identifier)
                        }
                    }
                    if !live.locales.contains(where: { $0.identifier.hasPrefix("si") }) {
                        Text("Apple එකේ සිංහල නැහැ — සිංහලට \"Swift Akuru\" engine එක පාවිච්චි කරන්න.").font(.caption).foregroundStyle(.secondary)
                    }
                }
            } footer: {
                Text(engine == .server
                     ? "Record කරලා නවත්තුවම voice එක Swift Akuru server එකට යවලා ලියනවා (internet ඕන, දවසකට සීමාවක් තියෙනවා). Voice එක save කරන්නේ නැහැ."
                     : "කතා කරද්දීම අකුරු එනවා. \"offline\" තියෙන භාෂා phone එකේදීම; අනිත් ඒවා Apple server එකට යනවා.")
            }

            Section {
                if engine == .server {
                    Button {
                        if recorder.isRecording { stopServer() } else { error = nil; recorder.start() }
                    } label: {
                        Label(recorder.isRecording ? "නවත්තන්න (ලියන්න)" : "කතා කරන්න", systemImage: recorder.isRecording ? "stop.circle.fill" : "mic.circle.fill")
                            .font(.title3.weight(.semibold))
                    }
                    .tint(recorder.isRecording ? .red : .accentColor)
                    .disabled(working)
                    if working { HStack { ProgressView(); Text("ලියනවා…").foregroundStyle(.secondary) } }
                } else {
                    Button {
                        if live.running { live.stop() } else { error = nil; live.start(locale: appleLocale, into: $text, onError: { error = $0 }) }
                    } label: {
                        Label(live.running ? "නවත්තන්න" : "කතා කරන්න", systemImage: live.running ? "stop.circle.fill" : "waveform.circle.fill")
                            .font(.title3.weight(.semibold))
                    }
                    .tint(live.running ? .red : .accentColor)
                    .disabled(live.locales.isEmpty)
                }
                if let e = error { Text(e).foregroundStyle(.red).font(.subheadline) }
            }

            Section {
                TextEditor(text: $text).frame(minHeight: 140)
                HStack {
                    Button { UIPasteboard.general.string = text; flash("✓ Copied") } label: { Label("Copy", systemImage: "doc.on.doc") }
                    Spacer()
                    Button { VoiceInbox.put(text); flash("✓ Keyboard එකට යැව්වා — keyboard එකේ 🎤 ඔබන්න") } label: { Label("Keyboard එකට", systemImage: "keyboard") }
                    Spacer()
                    Button(role: .destructive) { text = "" } label: { Label("මකන්න", systemImage: "xmark.circle") }
                }
                .buttonStyle(.borderless)
                .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                if let n = note { Text(n).foregroundStyle(.green).font(.subheadline) }
            } header: { Text("Text") } footer: {
                Text("Keyboard එකට යැව්වම විනාඩි 15ක් ඇතුළත ඕනම app එකක Swift Akuru keyboard එකේ උඩ 🎤 button එක එනවා. ඒක ඔබපුවම text එක එතනට වැටෙනවා. (Keyboard එකට app එකෙන් text ගන්න \"Allow Full Access\" ඕන; නැත්නම් Copy කරලා paste කරන්න.)")
            }
        }
        .navigationTitle("Voice typing")
        .onAppear {
            live.loadLocales()
            if appleLocale.isEmpty || !live.locales.contains(where: { $0.identifier == appleLocale }) {
                appleLocale = live.locales.first(where: { $0.identifier.hasPrefix("en") })?.identifier ?? live.locales.first?.identifier ?? ""
            }
        }
        .onDisappear { live.stop(); if recorder.isRecording { _ = recorder.stop() } }
    }

    private func flash(_ s: String) { note = s; DispatchQueue.main.asyncAfter(deadline: .now() + 3) { if note == s { note = nil } } }

    private func stopServer() {
        guard let url = recorder.stop() else { return }
        working = true
        Task {
            defer { working = false }
            do {
                let data = try Data(contentsOf: url)
                try? FileManager.default.removeItem(at: url)
                guard data.count > 2000 else { error = "කිසිම දෙයක් ඇහුණේ නැහැ. ආයේ කතා කරන්න."; return }
                let r = try await Translator.translateVoice(data, mime: Translator.mime(forExtension: url.pathExtension), to: serverLang)
                let heard = (r.transcript ?? r.translation).trimmingCharacters(in: .whitespacesAndNewlines)
                guard !heard.isEmpty else { error = "කිසිම දෙයක් ඇහුණේ නැහැ."; return }
                text = text.isEmpty ? heard : text + " " + heard
            } catch { self.error = error.localizedDescription }
        }
    }
}

/// Apple Speech live dictation (SFSpeechRecognizer + AVAudioEngine).
final class LiveDictation: ObservableObject {
    @Published var running = false
    @Published private(set) var locales: [Locale] = []
    private let engine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    /// languages Swift Akuru users ask for; only those this device actually supports are listed
    static let wanted = ["si", "en", "ta", "he"]

    func loadLocales() {
        let all = SFSpeechRecognizer.supportedLocales()
        locales = all.filter { l in Self.wanted.contains { l.identifier.hasPrefix($0 + "-") || l.identifier.hasPrefix($0 + "_") || l.identifier == $0 } }
            .sorted { $0.identifier < $1.identifier }
    }
    static func name(_ l: Locale) -> String { Locale.current.localizedString(forIdentifier: l.identifier) ?? l.identifier }
    static func onDevice(_ l: Locale) -> Bool { SFSpeechRecognizer(locale: l)?.supportsOnDeviceRecognition ?? false }

    func start(locale id: String, into text: Binding<String>, onError: @escaping (String) -> Void) {
        SFSpeechRecognizer.requestAuthorization { status in
            DispatchQueue.main.async {
                guard status == .authorized else { onError("Speech recognition අවසරය නැහැ. Settings → Swift Akuru → Speech Recognition on කරන්න."); return }
                AVAudioSession.sharedInstance().requestRecordPermission { ok in
                    DispatchQueue.main.async {
                        guard ok else { onError("Microphone අවසරය නැහැ. Settings → Swift Akuru → Microphone on කරන්න."); return }
                        self.begin(locale: id, into: text, onError: onError)
                    }
                }
            }
        }
    }

    private func begin(locale id: String, into text: Binding<String>, onError: @escaping (String) -> Void) {
        guard let rec = SFSpeechRecognizer(locale: Locale(identifier: id)), rec.isAvailable else { onError("මේ භාෂාව දැන් ලබාගන්න බැහැ (internet / Apple)."); return }
        stop()
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true, options: .notifyOthersOnDeactivation)
        } catch { onError("Microphone එක open කරන්න බැරි වුණා."); return }
        let req = SFSpeechAudioBufferRecognitionRequest()
        req.shouldReportPartialResults = true
        if #available(iOS 16, *) { req.addsPunctuation = true }
        if rec.supportsOnDeviceRecognition { req.requiresOnDeviceRecognition = true }   // stays on the phone when possible
        request = req
        let start = text.wrappedValue.isEmpty ? "" : text.wrappedValue + " "
        task = rec.recognitionTask(with: req) { [weak self] result, err in
            DispatchQueue.main.async {
                if let r = result { text.wrappedValue = start + r.bestTranscription.formattedString }
                if err != nil || (result?.isFinal ?? false) {
                    if let e = err as NSError?, e.code != 216, e.code != 1110, self?.running == true { onError("Speech: \(e.localizedDescription)") }
                    self?.stop()
                }
            }
        }
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak req] buf, _ in req?.append(buf) }
        engine.prepare()
        do { try engine.start(); running = true } catch { onError("Microphone එක start කරන්න බැරි වුණා."); stop() }
    }

    func stop() {
        if engine.isRunning { engine.stop(); engine.inputNode.removeTap(onBus: 0) }
        request?.endAudio(); request = nil
        task?.finish(); task = nil
        if running { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }
        running = false
    }
}
