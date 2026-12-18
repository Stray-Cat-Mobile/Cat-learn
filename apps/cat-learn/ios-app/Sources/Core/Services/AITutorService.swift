// Port of server.ts and src/views/AiTutorView.tsx
// Evidence: apps/Cat-learn/server.ts, apps/Cat-learn/src/views/AiTutorView.tsx

import Foundation

public enum AIGenType: String, CaseIterable, Identifiable, Sendable {
    case flashcards
    case quiz
    case news

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .flashcards: return "Flashcards"
        case .quiz: return "Mini Test"
        case .news: return "Daily News"
        }
    }
}

public struct AIConfig: Equatable, Sendable {
    public var geminiAPIKey: String
    public var geminiModel: String
    public var customServerURL: String
    public var profileId: String?
    public var apiAuthToken: String = ""

    public init(
        geminiAPIKey: String = "",
        geminiModel: String = "gemini-2.5-flash",
        customServerURL: String = "",
        profileId: String? = nil,
        apiAuthToken: String = ""
    ) {
        self.geminiAPIKey = geminiAPIKey
        self.geminiModel = geminiModel
        self.customServerURL = customServerURL
        self.profileId = profileId
        self.apiAuthToken = apiAuthToken
    }
}

public struct GeneratedCardPayload: Codable, Equatable, Sendable {
    public let pattern: String
    public let pos: String
    public let meaning: String
    public let nuance: String
    public let example: String
    public let exampleTranslation: String
}

public struct GeneratedFlashcardsEnvelope: Codable, Equatable, Sendable {
    public let cards: [GeneratedCardPayload]
}

public struct GeneratedQuizEnvelope: Codable, Equatable, Sendable {
    public let questions: [QuizQuestion]
}

public struct GeneratedNewsHighlight: Codable, Equatable, Sendable {
    public let word: String
    public let reading: String
    public let meaning: String
}

public struct GeneratedNewsPayload: Codable, Equatable, Sendable {
    public let title: String
    public let paragraphs: [String]
    public let translation: String
    public let highlights: [GeneratedNewsHighlight]
}

public enum AIGeneratedPayload: Equatable, Sendable {
    case flashcards([GeneratedCardPayload])
    case quiz([QuizQuestion])
    case news(GeneratedNewsPayload)
}

public struct AITutorChatResult: Equatable, Sendable {
    public let reply: String
    public let usedOfflineFallback: Bool
    public let errorMessage: String?

    public init(reply: String, usedOfflineFallback: Bool, errorMessage: String? = nil) {
        self.reply = reply
        self.usedOfflineFallback = usedOfflineFallback
        self.errorMessage = errorMessage
    }
}

public struct AIGeneratedLessonResult: Equatable, Sendable {
    public let payload: AIGeneratedPayload
    public let usedOfflineFallback: Bool
    public let errorMessage: String?

    public init(payload: AIGeneratedPayload, usedOfflineFallback: Bool, errorMessage: String? = nil) {
        self.payload = payload
        self.usedOfflineFallback = usedOfflineFallback
        self.errorMessage = errorMessage
    }
}

public enum AITutorService {
    // Port of buildSegmentsWithHighlights (src/views/AiTutorView.tsx L27-60)
    public static func buildSegmentsWithHighlights(
        text: String,
        highlights: [GeneratedNewsHighlight]
    ) -> [NewsSegment] {
        let valid = highlights.filter { !$0.word.isEmpty && text.contains($0.word) }
        guard !valid.isEmpty else {
            return [NewsSegment(text: text)]
        }

        var segments: [NewsSegment] = [NewsSegment(text: text)]
        for h in valid {
            var nextSegments: [NewsSegment] = []
            for seg in segments {
                if seg.dictWord != nil || !seg.text.contains(h.word) {
                    nextSegments.append(seg)
                    continue
                }
                let pieces = splitKeepingEmpties(seg.text, separator: h.word)
                for (idx, part) in pieces.enumerated() {
                    if !part.isEmpty {
                        nextSegments.append(NewsSegment(text: part))
                    }
                    if idx < pieces.count - 1 {
                        nextSegments.append(
                            NewsSegment(
                                text: h.word,
                                dictWord: NewsDictWord(
                                    word: h.word,
                                    reading: h.reading,
                                    meaning: h.meaning
                                )
                            )
                        )
                    }
                }
            }
            segments = nextSegments
        }
        return segments
    }

    private static func splitKeepingEmpties(_ source: String, separator: String) -> [String] {
        guard !separator.isEmpty else { return [source] }
        var result: [String] = []
        var searchStart = source.startIndex
        while let range = source.range(of: separator, range: searchStart..<source.endIndex) {
            result.append(String(source[searchStart..<range.lowerBound]))
            searchStart = range.upperBound
        }
        result.append(String(source[searchStart..<source.endIndex]))
        return result
    }

    // Port of POST /api/ai/chat (server.ts L441-491) with Gemini REST + Offline Fallback
    public static func sendChat(
        track: TrackKey,
        message: String,
        history: [ChatMessage],
        translationLang: TranslationLang,
        config: AIConfig,
        profileId: String? = nil
    ) async -> AITutorChatResult {
        let headers = customServerHeaders(config: config, profileId: profileId)
        let apiKey = config.geminiAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let model = config.geminiModel.trimmingCharacters(in: .whitespacesAndNewlines)
        var lastError: Error?

        let trimmedServer = config.customServerURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedServer.isEmpty, let url = makeEndpointURL(base: trimmedServer, path: "/api/ai/chat") {
            do {
                var body: [String: Any] = [
                    "track": track.rawValue,
                    "message": message,
                    "translationLang": translationLang.rawValue,
                    "history": history.suffix(6).map { m in
                        ["sender": m.isUser ? "user" : "ai", "text": m.text]
                    },
                ]
                if !apiKey.isEmpty {
                    body["apiKey"] = apiKey
                }
                if !model.isEmpty {
                    body["model"] = model
                }
                let data = try await postJSON(url: url, body: body, headers: headers)
                if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] {
                    if let errMsg = json["error"] as? String, !errMsg.isEmpty {
                        throw NSError(domain: "AITutorService", code: -1, userInfo: [
                            NSLocalizedDescriptionKey: errMsg
                        ])
                    }
                    if let reply = json["reply"] as? String,
                       !reply.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        return AITutorChatResult(reply: reply, usedOfflineFallback: false, errorMessage: nil)
                    }
                }
                throw NSError(domain: "AITutorService", code: -1, userInfo: [
                    NSLocalizedDescriptionKey: "Invalid or empty chat response from server."
                ])
            } catch {
                lastError = error
                // Fall back cleanly below if local server is offline or returns an error
            }
        }

        if !apiKey.isEmpty {
            do {
                let reply = try await callGeminiChat(
                    track: track,
                    message: message,
                    history: history,
                    translationLang: translationLang,
                    apiKey: apiKey,
                    model: model
                )
                return AITutorChatResult(reply: reply, usedOfflineFallback: false, errorMessage: nil)
            } catch {
                lastError = error
            }
        }

        let offline = OfflineAITutorEngine.reply(
            track: track,
            question: message,
            translationLang: translationLang
        )
        if let err = lastError {
            return AITutorChatResult(
                reply: "\(offline)\n\n(Offline study guide used — \(err.localizedDescription))",
                usedOfflineFallback: true,
                errorMessage: err.localizedDescription
            )
        }
        return AITutorChatResult(reply: offline, usedOfflineFallback: true, errorMessage: nil)
    }

    // Port of POST /api/ai/generate (server.ts L504-639) with Gemini REST + Offline Fallback
    public static func generateLesson(
        track: TrackKey,
        type: AIGenType,
        level: String,
        topic: String,
        translationLang: TranslationLang,
        config: AIConfig,
        profileId: String? = nil
    ) async -> AIGeneratedLessonResult {
        let cleanTopic = topic.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Daily Life & Work" : topic.trimmingCharacters(in: .whitespacesAndNewlines)
        let headers = customServerHeaders(config: config, profileId: profileId)
        let apiKey = config.geminiAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let model = config.geminiModel.trimmingCharacters(in: .whitespacesAndNewlines)
        var lastError: Error?

        let trimmedServer = config.customServerURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedServer.isEmpty, let url = makeEndpointURL(base: trimmedServer, path: "/api/ai/generate") {
            do {
                var body: [String: Any] = [
                    "track": track.rawValue,
                    "type": type.rawValue,
                    "level": level,
                    "topic": cleanTopic,
                    "translationLang": translationLang.rawValue,
                ]
                if !apiKey.isEmpty {
                    body["apiKey"] = apiKey
                }
                if !model.isEmpty {
                    body["model"] = model
                }
                let data = try await postJSON(url: url, body: body, headers: headers)
                if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] {
                    if let errMsg = json["error"] as? String, !errMsg.isEmpty {
                        throw NSError(domain: "AITutorService", code: -1, userInfo: [
                            NSLocalizedDescriptionKey: errMsg
                        ])
                    }
                    if let inner = json["data"], JSONSerialization.isValidJSONObject(inner) {
                        let innerData = try JSONSerialization.data(withJSONObject: inner)
                        if let decoded = decodePayload(type: type, data: innerData) {
                            return AIGeneratedLessonResult(payload: decoded, usedOfflineFallback: false, errorMessage: nil)
                        }
                    }
                }
                throw NSError(domain: "AITutorService", code: -1, userInfo: [
                    NSLocalizedDescriptionKey: "Invalid or empty lesson payload from server."
                ])
            } catch {
                lastError = error
                // Fall back cleanly below
            }
        }

        if !apiKey.isEmpty {
            do {
                let payload = try await callGeminiGenerate(
                    track: track,
                    type: type,
                    level: level,
                    topic: cleanTopic,
                    translationLang: translationLang,
                    apiKey: apiKey,
                    model: model
                )
                return AIGeneratedLessonResult(payload: payload, usedOfflineFallback: false, errorMessage: nil)
            } catch {
                lastError = error
                // Fall back to offline generator
            }
        }

        let fallback = OfflineAITutorEngine.generateLesson(
            track: track,
            type: type,
            level: level,
            topic: cleanTopic,
            translationLang: translationLang
        )
        return AIGeneratedLessonResult(
            payload: fallback,
            usedOfflineFallback: true,
            errorMessage: lastError?.localizedDescription
        )
    }

    // MARK: - Private Networking

    private static let trackLabels: [TrackKey: String] = [
        .jlpt: "Japanese (JLPT)",
        .toeic: "English (TOEIC Business)",
        .hsk: "Mandarin Chinese (HSK)",
        .topik: "Korean (TOPIK)",
    ]

    private static func customServerHeaders(config: AIConfig, profileId: String?) -> [String: String] {
        var headers: [String: String] = [:]
        let effectiveProfileId = (profileId ?? config.profileId ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !effectiveProfileId.isEmpty {
            headers["X-Profile-Id"] = effectiveProfileId
        }
        let trimmedToken = config.apiAuthToken.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedToken.isEmpty {
            headers["Authorization"] = "Bearer \(trimmedToken)"
        }
        return headers
    }

    private static func makeEndpointURL(base: String, path: String) -> URL? {
        let trimmed = base.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let withScheme = trimmed.contains("://") ? trimmed : "http://\(trimmed)"
        let normalized = withScheme.hasSuffix("/") ? String(withScheme.dropLast()) : withScheme
        return URL(string: normalized + path)
    }

    private static func postJSON(
        url: URL,
        body: [String: Any],
        headers: [String: String] = [:]
    ) async throws -> Data {
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        for (key, value) in headers where !value.isEmpty {
            req.setValue(value, forHTTPHeaderField: key)
        }
        req.timeoutInterval = 20
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await URLSession.shared.data(for: req)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            let errMsg = extractServerErrorMessage(from: data) ?? "HTTP \(http.statusCode)"
            throw NSError(domain: "AITutorService", code: http.statusCode, userInfo: [
                NSLocalizedDescriptionKey: errMsg
            ])
        }
        return data
    }

    private static func extractServerErrorMessage(from data: Data) -> String? {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            let text = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
            return (text?.isEmpty == false) ? text : nil
        }
        if let errStr = obj["error"] as? String, !errStr.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return errStr
        }
        if let errDict = obj["error"] as? [String: Any],
           let msg = errDict["message"] as? String,
           !msg.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return msg
        }
        if let msg = obj["message"] as? String, !msg.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return msg
        }
        return nil
    }

    private static func makeGeminiURL(model: String) throws -> URL {
        let trimmed = model.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanModel = trimmed.isEmpty ? "gemini-2.5-flash" : trimmed
        guard !cleanModel.contains("/"),
              !cleanModel.contains("?"),
              !cleanModel.contains("#"),
              !cleanModel.contains("..") else {
            throw URLError(.badURL)
        }
        guard let encodedModel = cleanModel.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(encodedModel):generateContent") else {
            throw URLError(.badURL)
        }
        return url
    }

    private static func callGeminiChat(
        track: TrackKey,
        message: String,
        history: [ChatMessage],
        translationLang: TranslationLang,
        apiKey: String,
        model: String
    ) async throws -> String {
        let trackName = trackLabels[track] ?? "Japanese (JLPT)"
        let recentHistory = history.suffix(6).map { m in
            "\(m.isUser ? "Learner" : "Tutor"): \(m.text)"
        }.joined(separator: "\n")

        let prompt = recentHistory.isEmpty
            ? message
            : "Recent conversation:\n\(recentHistory)\n\nLearner's new question: \(message)"

        let url = try makeGeminiURL(model: model)

        let systemText = "You are Bunpro AI, a warm, concise, expert \(trackName) grammar and vocabulary tutor. Explain nuances clearly, provide 2-3 natural example sentences with \(translationLang.rawValue) translations and readings where helpful, and keep formatting clean and easy to scan on mobile and desktop."

        let payload: [String: Any] = [
            "systemInstruction": ["parts": [["text": systemText]]],
            "contents": [["role": "user", "parts": [["text": prompt]]]],
        ]
        let cleanKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let data = try await postJSON(url: url, body: payload, headers: ["x-goog-api-key": cleanKey])
        guard let text = extractGeminiText(from: data), !text.isEmpty else {
            return "I could not generate an explanation. Please try rephrasing your question."
        }
        return text
    }

    private static func callGeminiGenerate(
        track: TrackKey,
        type: AIGenType,
        level: String,
        topic: String,
        translationLang: TranslationLang,
        apiKey: String,
        model: String
    ) async throws -> AIGeneratedPayload {
        let trackName = trackLabels[track] ?? "Japanese (JLPT)"
        let url = try makeGeminiURL(model: model)

        let prompt: String
        let systemText: String
        let schema: [String: Any]

        switch type {
        case .flashcards:
            prompt = "Generate 3 high-yield \(trackName) study flashcards at level \"\(level)\" about topic \"\(topic)\". Provide meanings and translations in \(translationLang.rawValue)."
            systemText = "You create concise, accurate \(trackName) grammar/vocabulary flashcards. Return valid JSON matching the schema."
            schema = [
                "type": "OBJECT",
                "properties": [
                    "cards": [
                        "type": "ARRAY",
                        "items": [
                            "type": "OBJECT",
                            "properties": [
                                "pattern": ["type": "STRING"],
                                "pos": ["type": "STRING"],
                                "meaning": ["type": "STRING"],
                                "nuance": ["type": "STRING"],
                                "example": ["type": "STRING"],
                                "exampleTranslation": ["type": "STRING"],
                            ],
                            "required": ["pattern", "pos", "meaning", "nuance", "example", "exampleTranslation"],
                        ],
                    ],
                ],
                "required": ["cards"],
            ]
        case .quiz:
            prompt = "Generate 3 multiple-choice \(trackName) mini-test questions at level \"\(level)\" on topic \"\(topic)\". Include a fill-in-the-blank prompt, \(translationLang.rawValue) hint, and 4 options with 1 correct answer index (0-3)."
            systemText = "You create accurate \(trackName) exam-style multiple choice questions. Return valid JSON matching the schema."
            schema = [
                "type": "OBJECT",
                "properties": [
                    "questions": [
                        "type": "ARRAY",
                        "items": [
                            "type": "OBJECT",
                            "properties": [
                                "cat": ["type": "STRING"],
                                "prompt": ["type": "STRING"],
                                "en": ["type": "STRING"],
                                "options": ["type": "ARRAY", "items": ["type": "STRING"]],
                                "answer": ["type": "INTEGER"],
                            ],
                            "required": ["cat", "prompt", "en", "options", "answer"],
                        ],
                    ],
                ],
                "required": ["questions"],
            ]
        case .news:
            prompt = "Write a short graded news article in \(trackName) at level \"\(level)\" about \"\(topic)\". Include 2 short paragraphs, a \(translationLang.rawValue) translation, and 2 key highlighted words/grammar points with readings and meanings."
            systemText = "You are a graded news editor for \(trackName) learners. Return valid JSON matching the schema."
            schema = [
                "type": "OBJECT",
                "properties": [
                    "title": ["type": "STRING"],
                    "paragraphs": ["type": "ARRAY", "items": ["type": "STRING"]],
                    "translation": ["type": "STRING"],
                    "highlights": [
                        "type": "ARRAY",
                        "items": [
                            "type": "OBJECT",
                            "properties": [
                                "word": ["type": "STRING"],
                                "reading": ["type": "STRING"],
                                "meaning": ["type": "STRING"],
                            ],
                            "required": ["word", "reading", "meaning"],
                        ],
                    ],
                ],
                "required": ["title", "paragraphs", "translation", "highlights"],
            ]
        }

        let payload: [String: Any] = [
            "systemInstruction": ["parts": [["text": systemText]]],
            "contents": [["role": "user", "parts": [["text": prompt]]]],
            "generationConfig": [
                "responseMimeType": "application/json",
                "responseSchema": schema,
            ],
        ]

        let cleanKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let data = try await postJSON(url: url, body: payload, headers: ["x-goog-api-key": cleanKey])
        guard let text = extractGeminiText(from: data),
              let jsonData = text.data(using: .utf8),
              let decoded = decodePayload(type: type, data: jsonData) else {
            throw NSError(domain: "AITutorService", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid JSON response"])
        }
        return decoded
    }

    private static func extractGeminiText(from data: Data) -> String? {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let candidates = obj["candidates"] as? [[String: Any]],
              let first = candidates.first,
              let content = first["content"] as? [String: Any],
              let parts = content["parts"] as? [[String: Any]] else {
            return nil
        }
        let primary = parts.compactMap { part -> String? in
            if (part["thought"] as? Bool) == true { return nil }
            guard let t = part["text"] as? String else { return nil }
            let trimmed = t.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }.joined(separator: "\n")
        if !primary.isEmpty {
            return primary
        }
        let fallback = parts.compactMap { part -> String? in
            guard let t = part["text"] as? String else { return nil }
            let trimmed = t.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }.joined(separator: "\n")
        return fallback.isEmpty ? nil : fallback
    }

    private static func decodePayload(type: AIGenType, data: Data) -> AIGeneratedPayload? {
        let decoder = JSONDecoder()
        switch type {
        case .flashcards:
            if let env = try? decoder.decode(GeneratedFlashcardsEnvelope.self, from: data),
               !env.cards.isEmpty {
                return .flashcards(env.cards)
            }
        case .quiz:
            if let env = try? decoder.decode(GeneratedQuizEnvelope.self, from: data),
               !env.questions.isEmpty {
                return .quiz(env.questions)
            }
        case .news:
            if let news = try? decoder.decode(GeneratedNewsPayload.self, from: data),
               !news.title.isEmpty || !news.paragraphs.isEmpty {
                return .news(news)
            }
        }
        return nil
    }
}

// MARK: - Built-In Offline Study Guide & Lesson Generator (works completely offline on iOS 16.1.1)

public enum OfflineAITutorEngine {
    public static func reply(
        track: TrackKey,
        question: String,
        translationLang: TranslationLang
    ) -> String {
        let q = question.lowercased()
        let trackPoints = TracksData.grammarPoints.filter { $0.track == track }

        if q.contains("せいで") || (q.contains("おかげで") && (q.contains("vs") || q.contains("compare"))) {
            return """
            **おかげで vs せいで** (\(translationLang.rawValue) Study Note)

            • **～おかげで**: Attributes a **positive / grateful** result.
              Example: 先生のおかげで、JLPT N3に合格できました。
              (Thanks to my teacher, I passed JLPT N3.)

            • **～せいで**: Attributes a **negative / undesirable** result or blame.
              Example: 雨のせいで、試合が中止になった。
              (Because of the rain, the match was canceled.)
            """
        }

        if q.contains("although") || (q.contains("in spite of") && (q.contains("vs") || q.contains("compare"))) {
            return """
            **In spite of vs Although** (TOEIC Part 5/6)

            • **In spite of + Noun / V-ing** (Preposition):
              "In spite of the heavy rain, the outdoor event started on time."

            • **Although + Subject + Verb** (Conjunction):
              "Although it rained heavily, the outdoor event started on time."
            """
        }

        if q.contains("把") {
            return """
            **把 + Object + Verb + Complement** (HSK 4 Disposal Structure)

            Use **把** when an action moves, alters, or completes handling a specific object:
            • 请把门关上，外面风很大。(Please close the door; it is windy outside.)
            • 我把作业做完了。(I finished my homework.)
            """
        }

        if q.contains("때문에") || (q.contains("바람에") && (q.contains("vs") || q.contains("compare"))) {
            return """
            **-는 바람에 vs -기 때문에** (TOPIK II Cause Connectors)

            • **Verb + -는 바람에**: Sudden or unintended cause leading to a negative outcome.
              비가 오는 바람에 소풍을 못 갔어요. (Because it rained unexpectedly, we missed the picnic.)

            • **-기 때문에**: Neutral, general reason in spoken or written Korean.
            """
        }

        if let matched = trackPoints.first(where: { gp in
            let cleanTitle = gp.title.replacingOccurrences(of: "～", with: "").lowercased()
            return q.contains(cleanTitle) || q.contains(gp.nuance.lowercased())
        }) {
            return formatGrammarExplanation(matched, translationLang: translationLang)
        }

        let examples = trackPoints.prefix(3).map { gp in
            "• **\(gp.title)** — \(gp.nuance)\n  \(gp.examples.first ?? "")"
        }.joined(separator: "\n")

        let meta = TracksData.trackMeta[track]!
        return """
        Here is a quick **\(meta.aiTrackName)** study breakdown (\(translationLang.rawValue)):

        \(examples)

        Tip: Add a Gemini API key in AI Settings (gear icon) whenever you want live custom answers, or tap **Generate Lesson** to create offline study decks right away.
        """
    }

    private static func formatGrammarExplanation(
        _ gp: GrammarPointItem,
        translationLang: TranslationLang
    ) -> String {
        let exLines = gp.examples.enumerated().map { idx, ex in
            "\(idx + 1). \(ex)"
        }.joined(separator: "\n")
        return """
        **\(gp.title)** · \(gp.level) (\(translationLang.rawValue) Notes)

        **Meaning**: \(gp.nuance)
        **Structure**: \(gp.pos)
        **Usage**: \(gp.usage)
        **Construction**: \(gp.construction)

        **Examples**:
        \(exLines)
        """
    }

    public static func generateLesson(
        track: TrackKey,
        type: AIGenType,
        level: String,
        topic: String,
        translationLang: TranslationLang
    ) -> AIGeneratedPayload {
        let points = TracksData.grammarPoints.filter { $0.track == track }
        let cards = TracksData.flashcardsByTrack[track] ?? []
        let quizzes = TracksData.quizzesByTrack[track]
        let news = TracksData.newsByTrack[track]?.first

        switch type {
        case .flashcards:
            let generated = cards.prefix(3).map { c in
                GeneratedCardPayload(
                    pattern: c.pattern,
                    pos: c.pos,
                    meaning: "\(c.meaning) (\(topic))",
                    nuance: "\(c.nuance) · \(level) [\(translationLang.rawValue)]",
                    example: c.jp,
                    exampleTranslation: c.en
                )
            }
            return .flashcards(generated)

        case .quiz:
            let pool = (quizzes?.daily ?? []) + (quizzes?.mini ?? [])
            let selected = Array(pool.prefix(3)).map { q in
                QuizQuestion(
                    cat: "\(level) · \(topic)",
                    prompt: q.prompt,
                    en: q.en,
                    options: q.options,
                    answer: q.answer
                )
            }
            return .quiz(selected)

        case .news:
            let first = points.first
            let second = points.dropFirst().first
            let titleText = news?.titleSegments.map(\.text).joined() ?? "\(level): \(topic)"
            let p1 = first?.examples.first ?? "Daily study builds steady retention across every grammar point."
            let p2 = second?.examples.first ?? "Consistent short reviews help turn passive recognition into active recall."
            let hl1 = GeneratedNewsHighlight(
                word: first?.title.replacingOccurrences(of: "～", with: "") ?? topic,
                reading: first?.pos ?? level,
                meaning: first?.nuance ?? topic
            )
            let hl2 = GeneratedNewsHighlight(
                word: second?.title.replacingOccurrences(of: "～", with: "") ?? level,
                reading: second?.pos ?? level,
                meaning: second?.nuance ?? "Key grammar pattern"
            )
            return .news(
                GeneratedNewsPayload(
                    title: "\(titleText) (\(topic))",
                    paragraphs: [p1, p2],
                    translation: news?.translation ?? "\(level) study summary on \(topic) (\(translationLang.rawValue)).",
                    highlights: [hl1, hl2]
                )
            )
        }
    }
}
