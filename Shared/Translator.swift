import Foundation
import UIKit

/// Translate any message (text or voice) into your language, then translate your reply back into theirs.
enum Translator {
    struct Language: Hashable, Codable {
        let code: String      // ISO 639-1 (BCP-47 for a few)
        let name: String      // English name, used in prompts
        let native: String    // shown on buttons
        var country: String = ""   // where it is spoken (English), shown under the name
        var label: String { (native == name ? name : "\(native) · \(name)") + (country.isEmpty ? "" : " — \(country)") }
    }

    static let all: [Language] = [
        .init(code: "si", name: "Sinhala", native: "සිංහල", country: "Sri Lanka"),
        .init(code: "en", name: "English", native: "English", country: "UK / USA"),
        .init(code: "ta", name: "Tamil", native: "தமிழ்", country: "Sri Lanka / India"),
        .init(code: "he", name: "Hebrew", native: "עברית", country: "Israel"),
        .init(code: "ar", name: "Arabic", native: "العربية", country: "Saudi Arabia / UAE"),
        .init(code: "hi", name: "Hindi", native: "हिन्दी", country: "India"),
        .init(code: "ko", name: "Korean", native: "한국어", country: "South Korea"),
        .init(code: "ja", name: "Japanese", native: "日本語", country: "Japan"),
        .init(code: "zh", name: "Chinese (Simplified)", native: "中文", country: "China"),
        .init(code: "ru", name: "Russian", native: "Русский", country: "Russia"),
        .init(code: "uk", name: "Ukrainian", native: "Українська", country: "Ukraine"),
        .init(code: "fr", name: "French", native: "Français", country: "France"),
        .init(code: "de", name: "German", native: "Deutsch", country: "Germany"),
        .init(code: "it", name: "Italian", native: "Italiano", country: "Italy"),
        .init(code: "es", name: "Spanish", native: "Español", country: "Spain"),
        .init(code: "pt", name: "Portuguese", native: "Português", country: "Portugal / Brazil"),
        .init(code: "nl", name: "Dutch", native: "Nederlands", country: "Netherlands"),
        .init(code: "pl", name: "Polish", native: "Polski", country: "Poland"),
        .init(code: "ro", name: "Romanian", native: "Română", country: "Romania"),
        .init(code: "tr", name: "Turkish", native: "Türkçe", country: "Turkey"),
        .init(code: "fa", name: "Persian", native: "فارسی", country: "Iran"),
        .init(code: "ur", name: "Urdu", native: "اردو", country: "Pakistan"),
        .init(code: "bn", name: "Bengali", native: "বাংলা", country: "Bangladesh"),
        .init(code: "ne", name: "Nepali", native: "नेपाली", country: "Nepal"),
        .init(code: "dv", name: "Dhivehi", native: "ދިވެހި", country: "Maldives"),
        .init(code: "ml", name: "Malayalam", native: "മലയാളം", country: "India (Kerala)"),
        .init(code: "th", name: "Thai", native: "ไทย", country: "Thailand"),
        .init(code: "vi", name: "Vietnamese", native: "Tiếng Việt", country: "Vietnam"),
        .init(code: "ms", name: "Malay", native: "Bahasa Melayu", country: "Malaysia"),
        .init(code: "id", name: "Indonesian", native: "Bahasa Indonesia", country: "Indonesia"),
        .init(code: "fil", name: "Filipino", native: "Filipino", country: "Philippines"),
        .init(code: "el", name: "Greek", native: "Ελληνικά", country: "Greece"),
    ]

    static func language(_ code: String?) -> Language? {
        guard let c = code?.lowercased(), !c.isEmpty else { return nil }
        return all.first { $0.code == c } ?? all.first { c.hasPrefix($0.code + "-") } ?? (c == "iw" ? language("he") : nil)
    }
    static func language(named n: String) -> Language? {
        let l = n.lowercased()
        return all.first { $0.name.lowercased() == l || $0.native.lowercased() == l }
    }

    // MARK: remembered choices
    private static let myKey = "translateMyLang", recentKey = "translateRecent"
    /// The language messages are translated into (default Sinhala).
    static var myLanguage: Language {
        get { language(SharedStore.shared.defaults.string(forKey: myKey)) ?? all[0] }
        set { SharedStore.shared.defaults.set(newValue.code, forKey: myKey); touch(newValue) }
    }
    /// Most recently used languages first (shown at the top of every language list).
    static var recent: [Language] {
        (SharedStore.shared.defaults.stringArray(forKey: recentKey) ?? []).compactMap { language($0) }
    }
    static func touch(_ l: Language) {
        var codes = SharedStore.shared.defaults.stringArray(forKey: recentKey) ?? []
        codes.removeAll { $0 == l.code }
        codes.insert(l.code, at: 0)
        SharedStore.shared.defaults.set(Array(codes.prefix(8)), forKey: recentKey)
    }
    /// Every language, the last used ones on top.
    static var ordered: [Language] {
        let r = recent
        return r + all.filter { !r.contains($0) }
    }

    // MARK: results
    struct Result: Equatable {
        var transcript: String?       // voice messages: what was said
        var source: Language?         // detected language of the message
        var sourceName: String        // detected language name as the model said it
        var translation: String
    }

    // MARK: Swift Akuru server (Google Translate + cheapest AI, the keys stay on the server — free for users)
    static let server = URL(string: "https://swiftakuru-chat.shehandsandeep.workers.dev")!

    struct ServerError: LocalizedError {
        let code: String
        var errorDescription: String? {
            switch code {
            case "daily_limit": return "අද දවසේ translate සීමාව ඉවරයි. හෙට ආයේ පුළුවන්."
            case "busy": return "Translate සේවාව දැන් කාර්යබහුලයි. ටිකකින් ආයේ උත්සාහ කරන්න."
            case "offline": return "Internet නැහැ. Connection එක බලලා ආයේ උත්සාහ කරන්න."
            default: return "Translate කරන්න බැරි වුණා (\(code)). ආයේ උත්සාහ කරන්න."
            }
        }
    }

    /// Anonymous id for daily limits (same id the app uses for install stats).
    static var installId: String {
        let d = SharedStore.shared.defaults
        if let v = d.string(forKey: "installId"), v.count == 36 { return v }
        let v = UUID().uuidString
        d.set(v, forKey: "installId")
        return v
    }

    static func call(_ path: String, _ body: [String: Any], timeout: TimeInterval = 25) async throws -> [String: Any] {
        var req = URLRequest(url: server.appendingPathComponent(path))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.timeoutInterval = timeout
        var b = body; b["installId"] = installId
        req.httpBody = try JSONSerialization.data(withJSONObject: b)
        let data: Data, resp: URLResponse
        do { (data, resp) = try await URLSession.shared.data(for: req) } catch { throw ServerError(code: "offline") }
        let j = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        guard (resp as? HTTPURLResponse)?.statusCode == 200 else { throw ServerError(code: (j["error"] as? String) ?? "http") }
        return j
    }
    /// Use your own AI key instead (only if the server can't help and you set one in Settings → AI).
    private static var hasOwnKey: Bool { !SharedStore.shared.aiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    private static func ownKeyFallback(_ e: Error) -> Bool {
        guard hasOwnKey, let s = e as? ServerError else { return false }
        return !["daily_limit"].contains(s.code)
    }

    /// Sinhala written in English letters? (most words aren't English words)
    static func looksSinglish(_ text: String) -> Bool {
        guard text.unicodeScalars.allSatisfy({ $0.isASCII }) else { return false }
        let words = text.lowercased().split { !$0.isLetter }.map(String.init).filter { $0.count >= 2 }
        guard !words.isEmpty else { return false }
        let checker = UITextChecker()
        let known = words.filter { w in checker.rangeOfMisspelledWord(in: w, range: NSRange(location: 0, length: (w as NSString).length), startingAt: 0, wrap: false, language: "en_US").location == NSNotFound }
        return Double(known.count) / Double(words.count) < 0.6
    }

    /// Speed: the same text to the same language again is answered at once (this app / keyboard session only).
    private static var memo: [String: Result] = [:]
    private static var memoOrder: [String] = []
    private static let memoLock = NSLock()
    static func cached(_ text: String, _ target: Language) -> Result? {
        memoLock.lock(); defer { memoLock.unlock() }
        return memo[target.code + "|" + text]
    }
    private static func remember(_ text: String, _ target: Language, _ r: Result) {
        memoLock.lock(); defer { memoLock.unlock() }
        let k = target.code + "|" + text
        if memo[k] == nil { memoOrder.append(k) }
        memo[k] = r
        while memoOrder.count > 60 { memo.removeValue(forKey: memoOrder.removeFirst()) }
    }

    static func translate(_ text: String, to target: Language) async throws -> Result {
        if let r = cached(text, target) { return r }
        let r = try await translateUncached(text, to: target)
        remember(text, target, r)
        return r
    }

    private static func translateUncached(_ text: String, to target: Language) async throws -> Result {
        do {
            let j = try await call("v1/app/translate", ["text": String(text.prefix(4000)), "target": target.code, "targetName": target.name, "maybeSinglish": looksSinglish(text)])
            let tr = (j["translation"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !tr.isEmpty else { throw ServerError(code: "empty") }
            let lang = language(j["source"] as? String)
            return Result(transcript: nil, source: lang, sourceName: lang?.name ?? ((j["source"] as? String) ?? ""), translation: tr)
        } catch where ownKeyFallback(error) {
            return try await translateOwnKey(text, to: target)
        }
    }

    static func translateVoice(_ audio: Data, mime: String, to target: Language) async throws -> Result {
        do {
            guard audio.count <= 2_200_000 else { throw ServerError(code: "too_long") }
            let j = try await call("v1/app/voice", ["audio": audio.base64EncodedString(), "mime": mime, "target": target.code, "targetName": target.name], timeout: 90)
            let tr = (j["translation"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !tr.isEmpty else { throw ServerError(code: "empty") }
            let lang = language(j["source"] as? String)
            let tx = (j["transcript"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            return Result(transcript: (tx?.isEmpty ?? true) ? nil : tx, source: lang, sourceName: lang?.name ?? "", translation: tr)
        } catch where ownKeyFallback(error) {
            return try await translateVoiceOwnKey(audio, mime: mime, to: target)
        }
    }

    /// Your reply (Sinhala, Singlish or English) → their language, ready to send.
    static func reply(_ text: String, to target: Language, context: String? = nil) async throws -> String {
        touch(target)
        do {
            var b: [String: Any] = ["text": String(text.prefix(2000)), "target": target.code, "targetName": target.name, "maybeSinglish": looksSinglish(text)]
            if let c = context, !c.isEmpty { b["context"] = String(c.prefix(1500)) }
            let j = try await call("v1/app/reply", b)
            let r = (j["reply"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !r.isEmpty else { throw ServerError(code: "empty") }
            return r
        } catch where ownKeyFallback(error) {
            return try await replyOwnKey(text, to: target, context: context)
        }
    }

    // MARK: own AI key (old way, only as a fallback)
    private static func translateOwnKey(_ text: String, to target: Language) async throws -> Result {
        let prompt = """
        You are a translator for chat messages. Detect the language of MESSAGE and translate it into \(target.name) \
        (write \(target.name) in its own script; Sinhala must be in Sinhala Unicode script, natural everyday Sinhala). \
        If MESSAGE is Singlish (Sinhala written in Latin letters) treat it as Sinhala. Keep emojis, names and numbers. \
        Respond with JSON only: {"language": "<English name of the detected language>", "code": "<ISO 639-1 code>", "translation": "<the translation>"}

        MESSAGE:
        \(text)
        """
        let out = try await AIClient.complete(prompt, json: true, audio: nil, cheap: true)
        return parse(out, fallbackTranslation: out)
    }

    private static func translateVoiceOwnKey(_ audio: Data, mime: String, to target: Language) async throws -> Result {
        let prompt = """
        This is a voice message from a chat. 1) Transcribe exactly what is said, in the original language and script. \
        2) Detect the language. 3) Translate it into \(target.name) (in its own script; Sinhala in Sinhala Unicode, natural everyday Sinhala). \
        Respond with JSON only: {"transcript": "<what was said>", "language": "<English name of the detected language>", "code": "<ISO 639-1 code>", "translation": "<the translation>"}
        """
        let out = try await AIClient.complete(prompt, json: true, audio: (audio, mime), cheap: true)
        return parse(out, fallbackTranslation: out)
    }

    private static func replyOwnKey(_ text: String, to target: Language, context: String?) async throws -> String {
        var prompt = """
        Translate MY REPLY into \(target.name), written in \(target.name)'s own script, as a natural, friendly chat message \
        (the way a native speaker would text it). MY REPLY may be Sinhala, Singlish (Sinhala in Latin letters) or English. \
        Keep emojis, names and numbers. Return ONLY the translated message, no quotes, no explanations.
        """
        if let c = context, !c.isEmpty { prompt += "\n\nThe message I am replying to (for context only, do not translate it):\n\(c.prefix(1500))" }
        prompt += "\n\nMY REPLY:\n\(text)"
        return try await AIClient.complete(prompt, json: false, audio: nil, cheap: true)
    }

    static func parse(_ raw: String, fallbackTranslation: String) -> Result {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("```") {
            s = s.components(separatedBy: "\n").dropFirst().joined(separator: "\n")
            if let r = s.range(of: "```", options: .backwards) { s = String(s[..<r.lowerBound]) }
        }
        if let a = s.firstIndex(of: "{"), let b = s.lastIndex(of: "}"), a < b { s = String(s[a...b]) }
        guard let d = s.data(using: .utf8), let j = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any],
              let tr = (j["translation"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !tr.isEmpty else {
            return Result(transcript: nil, source: nil, sourceName: "", translation: fallbackTranslation)
        }
        let name = (j["language"] as? String) ?? ""
        let lang = language(j["code"] as? String) ?? language(named: name)
        let tx = (j["transcript"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        return Result(transcript: (tx?.isEmpty ?? true) ? nil : tx, source: lang, sourceName: lang?.name ?? name, translation: tr)
    }

    static func mime(forExtension ext: String) -> String {
        switch ext.lowercased() {
        case "opus", "ogg", "oga": return "audio/ogg"
        case "m4a", "mp4", "aac": return "audio/mp4"
        case "mp3", "mpeg": return "audio/mp3"
        case "wav": return "audio/wav"
        case "flac": return "audio/flac"
        case "aiff", "aif": return "audio/aiff"
        case "caf": return "audio/x-caf"
        case "amr": return "audio/amr"
        case "webm": return "audio/webm"
        default: return "audio/mp4"
        }
    }
    static func fileExtension(forMime m: String) -> String {
        switch m {
        case "audio/ogg": return "ogg"
        case "audio/mp3": return "mp3"
        case "audio/wav": return "wav"
        case "audio/flac": return "flac"
        case "audio/webm": return "webm"
        default: return "m4a"
        }
    }
}
