import Foundation

/// Tiny client for Google Gemini (free API key from aistudio.google.com) or OpenAI.
enum AIClient {
    enum AIError: LocalizedError {
        case noKey, http(Int, String), empty
        var errorDescription: String? {
            switch self {
            case .noKey: return "AI key එකක් නැහැ. Settings → AI වල Gemini key එක දාන්න."
            case .http(let c, let m): return c == 0 || c == 429 ? m : "AI error \(c): \(m)"
            case .empty: return "AI එකෙන් උත්තරයක් ආවේ නැහැ."
            }
        }
    }

    enum Action: String, CaseIterable {
        // order = order of the buttons in the keyboard's Swift AI panel
        case toEnglish, toSinhala, toTamil
        case fix, improve, rewrite, shorter, expand, summarize
        case formal, professional, friendly, casual, emoji
        case reply, replyFriendly, replyProfessional, replyShort, replyDetailed, replyFormal
        case caption, email, message, ask

        /// actions every server version knows (newer ones fall back to `ask` on an older server)
        static let v1: Set<Action> = [.toEnglish, .toSinhala, .toTamil, .fix, .rewrite, .formal, .friendly, .shorter, .reply, .ask, .emoji]
        /// the answer is a list of alternative replies / captions, one per line
        var isList: Bool { [.reply, .replyFriendly, .replyProfessional, .replyShort, .replyDetailed, .replyFormal, .caption].contains(self) }

        var title: String {
            switch self {
            case .toEnglish: return "🇬🇧 English"
            case .toSinhala: return "🇱🇰 සිංහල"
            case .toTamil: return "தமிழ்"
            case .fix: return "✓ Grammar fix"
            case .improve: return "✨ Improve"
            case .rewrite: return "🔄 Rewrite"
            case .shorter: return "✂️ Shorter"
            case .expand: return "➕ Expand"
            case .summarize: return "📝 Summary"
            case .formal: return "👔 Formal"
            case .professional: return "💼 Professional"
            case .friendly: return "😊 Friendly"
            case .casual: return "😎 Casual"
            case .emoji: return "🎉 + Emoji"
            case .reply: return "💬 Reply ideas"
            case .replyFriendly: return "💬 Friendly replies"
            case .replyProfessional: return "💬 Professional replies"
            case .replyShort: return "💬 Short replies"
            case .replyDetailed: return "💬 Detailed replies"
            case .replyFormal: return "💬 Formal replies"
            case .caption: return "📸 Caption"
            case .email: return "✉️ Email"
            case .message: return "📨 Message"
            case .ask: return "❓ Ask AI"
            }
        }

        /// Same wording as the server's AI_ACTIONS (swift-websites chat.swiftlk.com/src/app.js). Used directly only
        /// with the user's own key, or through `ask` when an older server doesn't know the action yet.
        func prompt(_ text: String) -> String {
            let rule = "Return ONLY the final text, no quotes, no explanations."
            let same = "same language (Sinhala stays Sinhala, English stays English)"
            func replies(_ tone: String) -> String {
                "Write 3 \(tone) replies to this message, in the same language as the message, each reply on a single line, without numbering. \(rule)\n\nMessage:\n\(text)"
            }
            switch self {
            case .toEnglish: return "Translate this (it may be Sinhala, Singlish or mixed) into natural English. \(rule)\n\n\(text)"
            case .toSinhala: return "Translate this into natural, everyday Sinhala written in Sinhala Unicode script. \(rule)\n\n\(text)"
            case .toTamil: return "Translate this into natural Tamil in Tamil script. \(rule)\n\n\(text)"
            case .fix: return "Fix the spelling and grammar of this text, keep its language (Sinhala stays Sinhala, English stays English) and meaning. If it is Singlish (Sinhala in Latin letters), keep it Singlish. \(rule)\n\n\(text)"
            case .improve: return "Improve this text: correct mistakes, make the sentences flow and the structure clearer, keep the meaning, tone and \(same). \(rule)\n\n\(text)"
            case .rewrite: return "Rewrite this text so it reads better: clearer, more natural, same meaning, \(same). \(rule)\n\n\(text)"
            case .shorter: return "Make this text shorter and clearer, same language. \(rule)\n\n\(text)"
            case .expand: return "Expand this text to about twice its length with a little more detail and explanation, same meaning, tone and \(same). Do not invent facts, names, numbers or dates. \(rule)\n\n\(text)"
            case .summarize: return "Summarize this text in 1 to 3 short sentences, \(same). \(rule)\n\n\(text)"
            case .formal: return "Rewrite this text in a polite, professional tone, same language. \(rule)\n\n\(text)"
            case .professional: return "Rewrite this text in a confident, clear business tone suitable for work, \(same). \(rule)\n\n\(text)"
            case .friendly: return "Rewrite this text in a warm, friendly, casual tone, same language. \(rule)\n\n\(text)"
            case .casual: return "Rewrite this text in a relaxed, everyday conversational tone, like a message to a friend, \(same). \(rule)\n\n\(text)"
            case .emoji: return "Add a few fitting emojis to this text without changing the words. \(rule)\n\n\(text)"
            case .reply: return "Write 3 short alternative replies to this message, in the same language as the message, one per line, without numbering. \(rule)\n\nMessage:\n\(text)"
            case .replyFriendly: return replies("warm, friendly")
            case .replyProfessional: return replies("polite, professional")
            case .replyShort: return replies("very short (at most 8 words each)")
            case .replyDetailed: return replies("thoughtful, detailed (2 to 3 sentences each)")
            case .replyFormal: return replies("formal, respectful")
            case .caption: return "Write 3 short social media captions based on this, each with 1 or 2 fitting emojis and at most 2 hashtags, in the same language as the text, one caption per line, without numbering. \(rule)\n\n\(text)"
            case .email: return "Write a short, polite email based on these notes or this request. First line: 'Subject: ...', then a blank line, then the email body with a greeting and a sign-off. Use the same language as the notes. Do not invent facts, names, numbers or dates. \(rule)\n\n\(text)"
            case .message: return "Turn these notes into one clear, natural chat message, \(same). Do not invent facts. \(rule)\n\n\(text)"
            case .ask: return "Answer helpfully and concisely. If the question is in Sinhala or Singlish, answer in Sinhala script.\n\n\(text)"
            }
        }
    }

    /// The request the server gets: the action itself, or — when an older server answered `bad_request` for an
    /// action it doesn't know yet — the same instruction through the general `ask` action (still a real AI answer).
    static func serverBody(_ action: Action, text: String, compat: Bool) -> [String: String] {
        compat ? ["action": Action.ask.rawValue, "text": action.prompt(text)] : ["action": action.rawValue, "text": text]
    }

    private static func serverRun(_ action: Action, text: String) async throws -> String {
        func once(_ compat: Bool) async throws -> String {
            let j = try await Translator.call("v1/app/ai", serverBody(action, text: text, compat: compat), timeout: 40)
            let out = (j["text"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !out.isEmpty else { throw AIError.empty }
            return out
        }
        do { return try await once(false) } catch let e as Translator.ServerError where e.code == "bad_request" && !Action.v1.contains(action) {
            return try await once(true)
        }
    }

    /// Swift AI runs on our server (no key needed). Your own key is used only if the server can't help.
    static func run(_ action: Action, text: String) async throws -> String {
        do {
            return try await serverRun(action, text: text)
        } catch {
            if error is CancellationError { throw error }
            let own = !SharedStore.shared.aiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            if own, (error as? Translator.ServerError)?.code != "daily_limit" { return try await complete(action.prompt(text)) }
            if let e = error as? Translator.ServerError {
                switch e.code {
                case "daily_limit": throw AIError.http(429, "අද දවසේ AI සීමාව ඉවරයි. හෙට ආයේ පුළුවන්.")
                case "offline": throw AIError.http(0, "Internet නැහැ. Connection එක බලලා ආයේ try කරන්න.")
                default: throw AIError.http(0, "AI දැන් වැඩ කරන්නේ නැහැ (\(e.code)). ටිකකින් ආයේ try කරන්න.")
                }
            }
            throw error
        }
    }

    static func complete(_ prompt: String) async throws -> String {
        try await complete(prompt, json: false, audio: nil)
    }

    /// - json: ask the model for a JSON object only
    /// - audio: a voice message (Gemini reads it directly; OpenAI transcribes it first)
    static func complete(_ prompt: String, json wantJSON: Bool, audio: (data: Data, mime: String)?, cheap: Bool = false) async throws -> String {
        let st = SharedStore.shared
        var prompt = prompt
        if let a = audio, st[string: SharedStore.K.aiProvider] == "openai" {
            let heard = try await transcribeOpenAI(a.data, mime: a.mime)
            prompt += "\n\nVOICE MESSAGE TRANSCRIPT (from speech recognition):\n" + heard
        }
        let key = st.aiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { throw AIError.noKey }
        var req: URLRequest
        let openai = st[string: SharedStore.K.aiProvider] == "openai"
        if openai {
            req = URLRequest(url: URL(string: "https://api.openai.com/v1/chat/completions")!)
            req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
            var body: [String: Any] = ["model": cheap ? "gpt-4o-mini" : st[string: SharedStore.K.aiModelOpenAI], "messages": [["role": "user", "content": prompt]], "temperature": 0.3]
            if wantJSON { body["response_format"] = ["type": "json_object"] }
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
        } else {
            // translating: the cheapest model, no "thinking" (thinking tokens are billed as output)
            let model = cheap ? "gemini-flash-lite-latest" : (st[string: SharedStore.K.aiModelGemini].isEmpty ? "gemini-2.5-flash" : st[string: SharedStore.K.aiModelGemini])
            req = URLRequest(url: URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(model):generateContent")!)
            req.setValue(key, forHTTPHeaderField: "x-goog-api-key")
            var parts: [[String: Any]] = []
            if let a = audio { parts.append(["inline_data": ["mime_type": a.mime, "data": a.data.base64EncodedString()]]) }
            parts.append(["text": prompt])
            var gen: [String: Any] = ["temperature": 0.3]
            if wantJSON { gen["responseMimeType"] = "application/json" }
            if model.contains("2.5-flash") && (cheap || model.contains("lite")) { gen["thinkingConfig"] = ["thinkingBudget": 0] }
            let body: [String: Any] = ["contents": [["role": "user", "parts": parts]], "generationConfig": gen]
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.timeoutInterval = audio == nil ? 30 : 90
        let (data, resp) = try await URLSession.shared.data(for: req)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        guard code == 200 else {
            let msg = ((json["error"] as? [String: Any])?["message"] as? String) ?? String(data: data, encoding: .utf8) ?? ""
            throw AIError.http(code, String(msg.prefix(160)))
        }
        var text: String?
        if openai {
            text = (((json["choices"] as? [[String: Any]])?.first?["message"] as? [String: Any])?["content"] as? String)
        } else {
            let parts = (((json["candidates"] as? [[String: Any]])?.first?["content"] as? [String: Any])?["parts"] as? [[String: Any]]) ?? []
            text = parts.compactMap { $0["text"] as? String }.joined()
        }
        guard let t = text?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty else { throw AIError.empty }
        return t
    }

    /// OpenAI speech-to-text for voice messages.
    static func transcribeOpenAI(_ data: Data, mime: String) async throws -> String {
        let key = SharedStore.shared.aiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { throw AIError.noKey }
        let ext = Translator.fileExtension(forMime: mime)
        let boundary = "SA-\(UUID().uuidString)"
        var body = Data()
        func field(_ name: String, _ value: String) {
            body.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"\(name)\"\r\n\r\n\(value)\r\n".utf8))
        }
        field("model", "gpt-4o-mini-transcribe")
        body.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"file\"; filename=\"voice.\(ext)\"\r\nContent-Type: \(mime)\r\n\r\n".utf8))
        body.append(data)
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))
        var req = URLRequest(url: URL(string: "https://api.openai.com/v1/audio/transcriptions")!)
        req.httpMethod = "POST"
        req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        req.timeoutInterval = 90
        let (out, resp) = try await URLSession.shared.upload(for: req, from: body)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        let json = (try? JSONSerialization.jsonObject(with: out)) as? [String: Any] ?? [:]
        guard code == 200 else {
            let msg = ((json["error"] as? [String: Any])?["message"] as? String) ?? ""
            throw AIError.http(code, String(msg.prefix(160)))
        }
        guard let t = (json["text"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty else { throw AIError.empty }
        return t
    }
}
