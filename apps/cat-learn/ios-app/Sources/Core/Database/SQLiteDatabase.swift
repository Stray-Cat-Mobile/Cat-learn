// Port of src/db/database.ts
// Evidence: apps/Cat-learn/src/db/database.ts, apps/Cat-learn/src/db/types.ts

import Foundation
import SQLite3

private let sqliteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

public enum SQLiteDatabaseError: Error, LocalizedError {
    case openFailed(String)
    case prepareFailed(String)
    case stepFailed(String)
    case notFound(String)
    case validation(String)
    case conflict(String)

    public var errorDescription: String? {
        switch self {
        case .openFailed(let m): return "SQLite open failed: \(m)"
        case .prepareFailed(let m): return "SQLite prepare failed: \(m)"
        case .stepFailed(let m): return "SQLite step failed: \(m)"
        case .notFound(let m): return m
        case .validation(let m): return m
        case .conflict(let m): return m
        }
    }
}

public struct DatabaseSnapshot: Equatable, Sendable {
    public let profile: ProfileRecord
    public let profiles: [ProfileSummary]
    public let grammarProgress: [String: GrammarProgressEntry]
    public let dueGrammarIds: [String]
    public let savedGrammarIds: [String]
    public let customFlashcards: [FlashcardItem]
    public let customNews: [NewsArticle]
    public let readNewsIds: [String]
    public let customQuizzes: [TrackKey: [QuizQuestion]]
    public let customQuizSets: [CustomQuizSet]
    public let quizAttempts: [QuizAttempt]
    public let quizBestScores: [String: QuizBestScore]
    public let practicedChars: [String]
    public let practicedCharDetails: [PracticedCharEntry]
    public let listeningProgress: [ListeningProgress]
    public let studyHistory: [StudyHistoryEntry]
    public let dailyCheckins: [DailyCheckin]
    public let weeklyCheckins: [Bool]
    public let todayIndex: Int
    public let notifications: [NotificationItem]
    public let chatMessages: [ChatMessage]
}

public final class SQLiteDatabase {
    public let dbPath: String
    private var db: OpaquePointer?
    private let lock = NSRecursiveLock()

    public static func defaultDatabaseURL() -> URL {
        let fm = FileManager.default
        let appSupport = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fm.temporaryDirectory
        if !fm.fileExists(atPath: appSupport.path) {
            try? fm.createDirectory(at: appSupport, withIntermediateDirectories: true)
        }
        return appSupport.appendingPathComponent("catlearn.db")
    }

    public convenience init(url: URL, migrationDefaults: UserDefaults? = nil) throws {
        try self.init(path: url.path, migrationDefaults: migrationDefaults)
    }

    public init(path: String? = nil, migrationDefaults: UserDefaults? = nil) throws {
        let resolvedPath = (path?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 }
            ?? Self.defaultDatabaseURL().path
        self.dbPath = resolvedPath

        if resolvedPath != ":memory:" {
            let parent = URL(fileURLWithPath: resolvedPath).deletingLastPathComponent()
            try? FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
        }

        var handle: OpaquePointer?
        let flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX
        let rc = sqlite3_open_v2(resolvedPath, &handle, flags, nil)
        guard rc == SQLITE_OK, let opened = handle else {
            let msg = handle.flatMap { String(cString: sqlite3_errmsg($0)) } ?? "code \(rc)"
            if let h = handle { sqlite3_close(h) }
            throw SQLiteDatabaseError.openFailed(msg)
        }
        self.db = opened

        if resolvedPath != ":memory:" {
            try execute("PRAGMA journal_mode = WAL;")
        }
        try execute("PRAGMA foreign_keys = ON;")
        try execute("PRAGMA busy_timeout = 5000;")

        try initSchema()
        try migrateOrSeedDefaultProfile(from: migrationDefaults)
    }

    deinit {
        lock.lock()
        if let db = db {
            sqlite3_close(db)
            self.db = nil
        }
        lock.unlock()
    }

    // MARK: - Low-level SQLite Helpers

    private func withLock<T>(_ work: () throws -> T) rethrows -> T {
        lock.lock()
        defer { lock.unlock() }
        return try work()
    }

    private func inTransaction<T>(_ work: () throws -> T) throws -> T {
        try withLock {
            try execute("BEGIN IMMEDIATE;")
            do {
                let result = try work()
                try execute("COMMIT;")
                return result
            } catch {
                try? execute("ROLLBACK;")
                throw error
            }
        }
    }

    private func lastErrorMessage() -> String {
        guard let db = db else { return "Database closed" }
        return String(cString: sqlite3_errmsg(db))
    }

    private func execute(_ sql: String) throws {
        try withLock {
            guard let db = db else { throw SQLiteDatabaseError.openFailed("Database closed") }
            var errMsg: UnsafeMutablePointer<CChar>?
            let rc = sqlite3_exec(db, sql, nil, nil, &errMsg)
            if rc != SQLITE_OK {
                let message = errMsg.map { String(cString: $0) } ?? lastErrorMessage()
                if let errMsg = errMsg { sqlite3_free(errMsg) }
                throw SQLiteDatabaseError.stepFailed(message)
            }
        }
    }

    private enum SQLParam {
        case text(String)
        case int(Int)
        case null

        static func optionalText(_ value: String?) -> SQLParam {
            if let value = value { return .text(value) }
            return .null
        }

        static func optionalInt(_ value: Int?) -> SQLParam {
            if let value = value { return .int(value) }
            return .null
        }

        static func bool(_ value: Bool) -> SQLParam {
            .int(value ? 1 : 0)
        }
    }

    private func prepare(_ sql: String, params: [SQLParam]) throws -> OpaquePointer {
        guard let db = db else { throw SQLiteDatabaseError.openFailed("Database closed") }
        var stmt: OpaquePointer?
        let rc = sqlite3_prepare_v2(db, sql, -1, &stmt, nil)
        guard rc == SQLITE_OK, let statement = stmt else {
            throw SQLiteDatabaseError.prepareFailed(lastErrorMessage())
        }
        for (idx, param) in params.enumerated() {
            let bindIdx = Int32(idx + 1)
            switch param {
            case .text(let s):
                sqlite3_bind_text(statement, bindIdx, s, -1, sqliteTransient)
            case .int(let i):
                sqlite3_bind_int64(statement, bindIdx, sqlite3_int64(i))
            case .null:
                sqlite3_bind_null(statement, bindIdx)
            }
        }
        return statement
    }

    @discardableResult
    private func runUpdate(_ sql: String, params: [SQLParam] = []) throws -> Int {
        try withLock {
            let stmt = try prepare(sql, params: params)
            defer { sqlite3_finalize(stmt) }
            let rc = sqlite3_step(stmt)
            if rc != SQLITE_DONE && rc != SQLITE_ROW {
                throw SQLiteDatabaseError.stepFailed(lastErrorMessage())
            }
            guard let db = db else { return 0 }
            return Int(sqlite3_changes(db))
        }
    }

    private struct SQLRow {
        let values: [String: Any]
        func string(_ key: String, fallback: String = "") -> String {
            if let s = values[key] as? String { return s }
            if let i = values[key] as? Int { return String(i) }
            return fallback
        }
        func optionalString(_ key: String) -> String? {
            values[key] as? String
        }
        func int(_ key: String, fallback: Int = 0) -> Int {
            if let i = values[key] as? Int { return i }
            if let s = values[key] as? String, let parsed = Int(s) { return parsed }
            return fallback
        }
        func optionalInt(_ key: String) -> Int? {
            if let i = values[key] as? Int { return i }
            return nil
        }
        func bool(_ key: String, fallback: Bool = false) -> Bool {
            if let i = values[key] as? Int { return i != 0 }
            return fallback
        }
    }

    private func queryRows(_ sql: String, params: [SQLParam] = []) throws -> [SQLRow] {
        try withLock {
            let stmt = try prepare(sql, params: params)
            defer { sqlite3_finalize(stmt) }

            var rows: [SQLRow] = []
            let colCount = sqlite3_column_count(stmt)
            while true {
                let rc = sqlite3_step(stmt)
                if rc == SQLITE_ROW {
                    var dict: [String: Any] = [:]
                    for i in 0..<colCount {
                        let name = String(cString: sqlite3_column_name(stmt, i))
                        let colType = sqlite3_column_type(stmt, i)
                        switch colType {
                        case SQLITE_INTEGER:
                            dict[name] = Int(sqlite3_column_int64(stmt, i))
                        case SQLITE_FLOAT:
                            dict[name] = sqlite3_column_double(stmt, i)
                        case SQLITE_TEXT:
                            if let cStr = sqlite3_column_text(stmt, i) {
                                dict[name] = String(cString: cStr)
                            }
                        default:
                            break
                        }
                    }
                    rows.append(SQLRow(values: dict))
                } else if rc == SQLITE_DONE {
                    break
                } else {
                    throw SQLiteDatabaseError.stepFailed(lastErrorMessage())
                }
            }
            return rows
        }
    }

    private func queryOne(_ sql: String, params: [SQLParam] = []) throws -> SQLRow? {
        try queryRows(sql, params: params).first
    }

    // MARK: - Date & JSON Helpers

    public static func todayDateISO(now: Date = Date()) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        let comps = cal.dateComponents([.year, .month, .day], from: now)
        return String(format: "%04d-%02d-%02d", comps.year ?? 2026, comps.month ?? 1, comps.day ?? 1)
    }

    public static func yesterdayDateISO(from todayIso: String) -> String {
        guard let date = parseDateOnly(todayIso) else { return todayIso }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        let prev = cal.date(byAdding: .day, value: -1, to: date) ?? date
        return todayDateISO(now: prev)
    }

    public static func currentWeekDates(now: Date = Date()) -> (dates: [String], todayIndex: Int) {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        let weekday = cal.component(.weekday, from: now) // 1=Sun, 2=Mon .. 7=Sat
        let todayIndex = (weekday + 5) % 7 // 0=Mon .. 6=Sun
        let startOfToday = cal.startOfDay(for: now)
        let monday = cal.date(byAdding: .day, value: -todayIndex, to: startOfToday) ?? startOfToday
        var dates: [String] = []
        for offset in 0..<7 {
            let d = cal.date(byAdding: .day, value: offset, to: monday) ?? monday
            dates.append(todayDateISO(now: d))
        }
        return (dates, todayIndex)
    }

    private static func parseDateOnly(_ iso: String) -> Date? {
        let parts = iso.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        return cal.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    private static func formatDateLabel(isoTimestamp: String, todayIso: String) -> String {
        if isoTimestamp.prefix(10) == todayIso { return "Today" }
        if let d = SRSEngine.parseISO8601(isoTimestamp) {
            let df = DateFormatter()
            df.locale = Locale(identifier: "en_US_POSIX")
            df.dateFormat = "MMM d"
            return df.string(from: d)
        }
        return String(isoTimestamp.prefix(10))
    }

    private static func generateId(_ prefix: String) -> String {
        "\(prefix)-\(Int(Date().timeIntervalSince1970 * 1000))-\(UUID().uuidString.prefix(5).lowercased())"
    }

    private static func encodeJSON<T: Encodable>(_ value: T, fallback: String = "[]") -> String {
        guard let data = try? JSONEncoder().encode(value),
              let str = String(data: data, encoding: .utf8) else {
            return fallback
        }
        return str
    }

    private static func decodeJSON<T: Decodable>(_ raw: String, fallback: T) -> T {
        guard let data = raw.data(using: .utf8),
              let decoded = try? JSONDecoder().decode(T.self, from: data) else {
            return fallback
        }
        return decoded
    }

    private static func encodeLevelsJSON(_ map: [TrackKey: String]) -> String {
        let normalized = TrackRoadmap.normalizeLevelMap(map)
        let strDict = Dictionary(uniqueKeysWithValues: normalized.map { ($0.key.rawValue, $0.value) })
        return encodeJSON(strDict, fallback: "{}")
    }

    private static func decodeLevelsJSON(_ raw: String?) -> [TrackKey: String] {
        guard let raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            return TrackRoadmap.defaultLevelByTrack
        }
        let strDict: [String: String] = decodeJSON(raw, fallback: [:])
        return TrackRoadmap.normalizeLevelMap(fromStringDict: strDict)
    }

    private static func encodeCompletedStagesJSON(_ map: [String: StageCompletionRecord]) -> String {
        encodeJSON(map, fallback: "{}")
    }

    private static func decodeCompletedStagesJSON(_ raw: String?) -> [String: StageCompletionRecord] {
        guard let raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            return [:]
        }
        return decodeJSON(raw, fallback: [:])
    }

    // MARK: - Schema Initialization

    private func initSchema() throws {
        let schemaSQL = """
        CREATE TABLE IF NOT EXISTS profiles (
            id TEXT PRIMARY KEY,
            learner_name TEXT NOT NULL DEFAULT 'Kenji',
            active_track TEXT NOT NULL DEFAULT 'jlpt',
            current_levels_json TEXT,
            dark_mode INTEGER NOT NULL DEFAULT 0,
            voice_preset TEXT NOT NULL DEFAULT 'keiko',
            srs_multiplier TEXT NOT NULL DEFAULT '1.0x',
            vacation_mode INTEGER NOT NULL DEFAULT 0,
            haptics_enabled INTEGER NOT NULL DEFAULT 1,
            translation_lang TEXT NOT NULL DEFAULT 'English',
            furigana_on INTEGER NOT NULL DEFAULT 1,
            daily_goal_minutes INTEGER NOT NULL DEFAULT 20,
            xp_earned INTEGER NOT NULL DEFAULT 240,
            streak_days INTEGER NOT NULL DEFAULT 28,
            reviews_completed_today INTEGER NOT NULL DEFAULT 18,
            last_active_date TEXT NOT NULL,
            is_fresh_start INTEGER NOT NULL DEFAULT 0,
            completed_stages_json TEXT,
            xp_today INTEGER NOT NULL DEFAULT 0,
            daily_xp_goal INTEGER NOT NULL DEFAULT 50,
            last_streak_date TEXT,
            longest_streak INTEGER NOT NULL DEFAULT 0,
            streak_freezes INTEGER NOT NULL DEFAULT 2,
            created_at TEXT NOT NULL,
            updated_at TEXT NOT NULL
        );

        CREATE TABLE IF NOT EXISTS grammar_progress (
            profile_id TEXT NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
            grammar_id TEXT NOT NULL,
            srs_stage_num INTEGER NOT NULL,
            srs_stage TEXT NOT NULL,
            score INTEGER NOT NULL,
            status TEXT NOT NULL,
            reviews_count INTEGER NOT NULL DEFAULT 0,
            correct_count INTEGER NOT NULL DEFAULT 0,
            last_reviewed_at TEXT NOT NULL,
            due_at TEXT NOT NULL,
            next_due_label TEXT NOT NULL,
            PRIMARY KEY (profile_id, grammar_id)
        );

        CREATE TABLE IF NOT EXISTS saved_grammar (
            profile_id TEXT NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
            grammar_id TEXT NOT NULL,
            created_at TEXT NOT NULL,
            PRIMARY KEY (profile_id, grammar_id)
        );

        CREATE TABLE IF NOT EXISTS custom_flashcards (
            id TEXT NOT NULL,
            profile_id TEXT NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
            track TEXT NOT NULL,
            lang TEXT NOT NULL,
            level TEXT,
            stage TEXT NOT NULL,
            pattern TEXT NOT NULL,
            pos TEXT NOT NULL,
            meaning TEXT NOT NULL,
            nuance TEXT NOT NULL,
            jp TEXT NOT NULL,
            en TEXT NOT NULL,
            srs_stage_num INTEGER NOT NULL DEFAULT 1,
            reviews_count INTEGER NOT NULL DEFAULT 0,
            correct_count INTEGER NOT NULL DEFAULT 0,
            last_reviewed_at TEXT,
            due_at TEXT,
            created_at TEXT NOT NULL,
            PRIMARY KEY (profile_id, id)
        );

        CREATE TABLE IF NOT EXISTS custom_news (
            id TEXT NOT NULL,
            profile_id TEXT NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
            track TEXT NOT NULL,
            category TEXT NOT NULL DEFAULT 'AI Read',
            title TEXT NOT NULL,
            date_label TEXT NOT NULL,
            level TEXT NOT NULL,
            preview TEXT NOT NULL DEFAULT '',
            paragraphs_json TEXT NOT NULL,
            translation TEXT NOT NULL,
            highlights_json TEXT NOT NULL DEFAULT '[]',
            lang TEXT NOT NULL DEFAULT 'ja-JP',
            badge TEXT NOT NULL DEFAULT 'AI Read',
            read_time TEXT NOT NULL DEFAULT '2 min',
            title_segments_json TEXT NOT NULL DEFAULT '[]',
            speech TEXT NOT NULL DEFAULT '',
            grammar_ids_json TEXT NOT NULL DEFAULT '[]',
            created_at TEXT NOT NULL,
            PRIMARY KEY (profile_id, id)
        );

        CREATE TABLE IF NOT EXISTS news_reads (
            profile_id TEXT NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
            article_id TEXT NOT NULL,
            xp_awarded INTEGER NOT NULL DEFAULT 15,
            read_at TEXT NOT NULL,
            PRIMARY KEY (profile_id, article_id)
        );

        CREATE TABLE IF NOT EXISTS custom_quizzes (
            id TEXT NOT NULL,
            profile_id TEXT NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
            track TEXT NOT NULL,
            title TEXT NOT NULL,
            questions_json TEXT NOT NULL,
            created_at TEXT NOT NULL,
            PRIMARY KEY (profile_id, id)
        );

        CREATE TABLE IF NOT EXISTS quiz_attempts (
            id TEXT NOT NULL,
            profile_id TEXT NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
            track TEXT NOT NULL,
            quiz_key TEXT NOT NULL,
            title TEXT NOT NULL,
            score INTEGER NOT NULL,
            total INTEGER NOT NULL,
            duration_sec INTEGER NOT NULL DEFAULT 0,
            completed_at TEXT NOT NULL,
            PRIMARY KEY (profile_id, id)
        );

        CREATE TABLE IF NOT EXISTS practiced_chars (
            profile_id TEXT NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
            track TEXT NOT NULL,
            char_key TEXT NOT NULL,
            stroke_count INTEGER NOT NULL DEFAULT 1,
            practiced_at TEXT NOT NULL,
            PRIMARY KEY (profile_id, char_key)
        );

        CREATE TABLE IF NOT EXISTS listening_progress (
            profile_id TEXT NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
            track TEXT NOT NULL,
            episode_id TEXT NOT NULL,
            comprehension_passed INTEGER NOT NULL DEFAULT 0,
            selected_answer INTEGER,
            best_shadow_score INTEGER NOT NULL DEFAULT 0,
            attempts_count INTEGER NOT NULL DEFAULT 0,
            updated_at TEXT NOT NULL,
            PRIMARY KEY (profile_id, episode_id)
        );

        CREATE TABLE IF NOT EXISTS study_history (
            id TEXT NOT NULL,
            profile_id TEXT NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
            grammar_id TEXT,
            track TEXT NOT NULL,
            title TEXT NOT NULL DEFAULT '',
            subtitle TEXT NOT NULL DEFAULT '',
            date_label TEXT NOT NULL DEFAULT 'Today',
            kind TEXT NOT NULL DEFAULT 'srs',
            rating TEXT,
            correct INTEGER,
            xp_delta INTEGER NOT NULL DEFAULT 0,
            timestamp TEXT NOT NULL,
            PRIMARY KEY (profile_id, id)
        );

        CREATE TABLE IF NOT EXISTS daily_checkins (
            profile_id TEXT NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
            date_iso TEXT NOT NULL,
            completed_minutes INTEGER NOT NULL DEFAULT 0,
            reviews_count INTEGER NOT NULL DEFAULT 0,
            PRIMARY KEY (profile_id, date_iso)
        );

        CREATE TABLE IF NOT EXISTS notifications (
            id TEXT NOT NULL,
            profile_id TEXT NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
            section TEXT NOT NULL DEFAULT 'today',
            sf_symbol TEXT NOT NULL DEFAULT 'bell.fill',
            icon_style TEXT NOT NULL DEFAULT 'primarySoft',
            title TEXT NOT NULL,
            body TEXT NOT NULL,
            time_label TEXT NOT NULL,
            unread INTEGER NOT NULL DEFAULT 1,
            target_route TEXT NOT NULL DEFAULT 'review',
            target_grammar_id TEXT,
            created_at TEXT NOT NULL,
            PRIMARY KEY (profile_id, id)
        );

        CREATE TABLE IF NOT EXISTS chat_messages (
            id TEXT NOT NULL,
            profile_id TEXT NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
            track TEXT NOT NULL,
            sender TEXT NOT NULL,
            display_sender TEXT NOT NULL DEFAULT 'Bunpro AI',
            text TEXT NOT NULL,
            created_at TEXT NOT NULL,
            PRIMARY KEY (profile_id, id)
        );

        CREATE INDEX IF NOT EXISTS idx_study_history_profile_ts ON study_history(profile_id, timestamp DESC);
        CREATE INDEX IF NOT EXISTS idx_custom_flashcards_profile ON custom_flashcards(profile_id, created_at DESC);
        CREATE INDEX IF NOT EXISTS idx_custom_news_profile ON custom_news(profile_id, created_at DESC);
        CREATE INDEX IF NOT EXISTS idx_quiz_attempts_profile ON quiz_attempts(profile_id, completed_at DESC);
        CREATE INDEX IF NOT EXISTS idx_notifications_profile ON notifications(profile_id, created_at DESC);
        CREATE INDEX IF NOT EXISTS idx_chat_messages_profile ON chat_messages(profile_id, created_at ASC);
        """
        try execute(schemaSQL)

        // Ensure existing databases migrate seamlessly to include roadmap & gamification columns
        let cols = try queryRows("PRAGMA table_info(profiles);")
        let existingNames = Set(cols.map { $0.string("name") })
        let migrations: [(String, String)] = [
            ("current_levels_json", "ALTER TABLE profiles ADD COLUMN current_levels_json TEXT;"),
            ("completed_stages_json", "ALTER TABLE profiles ADD COLUMN completed_stages_json TEXT;"),
            ("xp_today", "ALTER TABLE profiles ADD COLUMN xp_today INTEGER NOT NULL DEFAULT 0;"),
            ("daily_xp_goal", "ALTER TABLE profiles ADD COLUMN daily_xp_goal INTEGER NOT NULL DEFAULT 50;"),
            ("last_streak_date", "ALTER TABLE profiles ADD COLUMN last_streak_date TEXT;"),
            ("longest_streak", "ALTER TABLE profiles ADD COLUMN longest_streak INTEGER NOT NULL DEFAULT 0;"),
            ("streak_freezes", "ALTER TABLE profiles ADD COLUMN streak_freezes INTEGER NOT NULL DEFAULT 2;"),
        ]
        for (colName, sql) in migrations where !existingNames.contains(colName) {
            try execute(sql)
        }

        let fcCols = try queryRows("PRAGMA table_info(custom_flashcards);")
        let fcNames = Set(fcCols.map { $0.string("name") })
        if !fcNames.contains("level") {
            try execute("ALTER TABLE custom_flashcards ADD COLUMN level TEXT;")
        }

        let legacyListening = try queryRows(
            "SELECT * FROM listening_progress WHERE episode_id LIKE '%-ep-%';"
        )
        for row in legacyListening {
            let pid = row.string("profile_id")
            let trackRaw = row.string("track")
            let oldId = row.string("episode_id")
            guard let track = TrackKey(rawValue: trackRaw) else { continue }
            let newId = Self.canonicalListeningEpisodeId(track: track, episodeId: oldId)
            guard newId != oldId else { continue }
            try upsertMergedListeningProgress(
                profileId: pid,
                trackRaw: trackRaw,
                episodeId: newId,
                comprehensionPassed: row.int("comprehension_passed") != 0,
                selectedAnswer: row.optionalInt("selected_answer"),
                bestShadowScore: row.int("best_shadow_score"),
                attemptsCount: row.int("attempts_count"),
                updatedAt: row.string("updated_at")
            )
            try runUpdate(
                "DELETE FROM listening_progress WHERE profile_id = ? AND episode_id = ?",
                params: [.text(pid), .text(oldId)]
            )
        }
    }

    private func upsertMergedListeningProgress(
        profileId: String,
        trackRaw: String,
        episodeId: String,
        comprehensionPassed: Bool,
        selectedAnswer: Int?,
        bestShadowScore: Int,
        attemptsCount: Int,
        updatedAt: String
    ) throws {
        try runUpdate(
            """
            INSERT INTO listening_progress (
                profile_id, track, episode_id, comprehension_passed, selected_answer,
                best_shadow_score, attempts_count, updated_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(profile_id, episode_id) DO UPDATE SET
                comprehension_passed = MAX(comprehension_passed, excluded.comprehension_passed),
                selected_answer = CASE
                    WHEN excluded.updated_at >= updated_at THEN COALESCE(excluded.selected_answer, selected_answer)
                    ELSE COALESCE(selected_answer, excluded.selected_answer)
                END,
                best_shadow_score = MAX(best_shadow_score, excluded.best_shadow_score),
                attempts_count = MAX(attempts_count, excluded.attempts_count),
                updated_at = CASE WHEN excluded.updated_at > updated_at THEN excluded.updated_at ELSE updated_at END
            """,
            params: [
                .text(profileId), .text(trackRaw), .text(episodeId),
                .bool(comprehensionPassed), .optionalInt(selectedAnswer),
                .int(bestShadowScore), .int(attemptsCount), .text(updatedAt)
            ]
        )
    }

    private static func resolvedGrammarDueAt(
        _ entry: GrammarProgressEntry,
        multiplier: SRSMultiplier
    ) -> String {
        let trimmed = entry.dueAt?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let trimmed = trimmed, !trimmed.isEmpty {
            return trimmed
        }
        return SRSEngine.estimateDueAtIso(
            lastReviewedAt: entry.lastReviewedAt,
            stageNum: entry.srsStageNum,
            multiplier: multiplier
        )
    }

    private static func canonicalListeningEpisodeId(track: TrackKey, episodeId: String) -> String {
        let prefix = "\(track.rawValue)-ep-"
        guard episodeId.hasPrefix(prefix),
              let idx = Int(episodeId.dropFirst(prefix.count)),
              let exercises = TracksData.listeningByTrack[track],
              idx >= 0 && idx < exercises.count else {
            return episodeId
        }
        return exercises[idx].id
    }

    // MARK: - Initial Seed & One-Time UserDefaults Migration

    private static let legacyKeysToProbe: [String] = [
        "bunpro_learner_name",
        "bunpro_active_track",
        "bunpro_dark_mode",
        "bunpro_grammar_progress_v1",
        "bunpro_saved_grammar_ids",
        "bunpro_custom_flashcards_v2",
        "bunpro_custom_news_v2",
        "bunpro_custom_quizzes_v2",
        "bunpro_practiced_chars_v1",
        "bunpro_study_history_v1",
        "bunpro_notifications_v2",
        "bunpro_xp_earned",
        "bunpro_reviews_today",
        "bunpro_streak_days",
        "bunpro_fresh_start_v1",
        "bunpro_weekly_checkins",
    ]

    private func migrateOrSeedDefaultProfile(from defaults: UserDefaults?) throws {
        let countRow = try queryOne("SELECT COUNT(*) AS cnt FROM profiles")
        if (countRow?.int("cnt") ?? 0) > 0 { return }

        if let defaults = defaults, Self.legacyKeysToProbe.contains(where: { defaults.object(forKey: $0) != nil }) {
            try migrateFromUserDefaults(defaults)
        } else {
            try seedCleanDefaultProfile()
        }
    }

    private func migrateFromUserDefaults(_ defaults: UserDefaults) throws {
        let now = Date()
        let nowIso = SRSEngine.formatISO8601(now)
        let todayIso = Self.todayDateISO(now: now)

        let rawTrack = defaults.string(forKey: "bunpro_active_track") ?? TrackKey.jlpt.rawValue
        let activeTrack = TrackKey(rawValue: rawTrack) ?? .jlpt
        let darkMode = defaults.object(forKey: "bunpro_dark_mode") != nil ? defaults.bool(forKey: "bunpro_dark_mode") : false
        let voicePreset = VoicePreset(rawValue: defaults.string(forKey: "bunpro_voice_preset") ?? "") ?? .keiko
        let srsMultiplier = SRSMultiplier(rawValue: defaults.string(forKey: "bunpro_srs_multiplier") ?? "") ?? .standard
        let vacationMode = defaults.object(forKey: "bunpro_vacation_mode") != nil ? defaults.bool(forKey: "bunpro_vacation_mode") : false
        let hapticsEnabled = defaults.object(forKey: "bunpro_haptics_enabled") != nil ? defaults.bool(forKey: "bunpro_haptics_enabled") : true
        let translationLang = TranslationLang(rawValue: defaults.string(forKey: "bunpro_translation_lang") ?? "") ?? .english
        let furiganaOn = defaults.object(forKey: "bunpro_furigana_on") != nil ? defaults.bool(forKey: "bunpro_furigana_on") : true
        let rawName = defaults.string(forKey: "bunpro_learner_name") ?? "Kenji"
        let learnerName = rawName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Kenji" : rawName
        let dailyGoal = max(5, defaults.object(forKey: "bunpro_daily_goal_mins") as? Int ?? 20)
        let isFreshStart = defaults.object(forKey: "bunpro_fresh_start_v1") != nil ? defaults.bool(forKey: "bunpro_fresh_start_v1") : false
        let xpEarned = defaults.object(forKey: "bunpro_xp_earned") as? Int ?? (isFreshStart ? 0 : 240)
        let reviewsToday = defaults.object(forKey: "bunpro_reviews_today") as? Int ?? (isFreshStart ? 0 : 18)
        let streakDays = defaults.object(forKey: "bunpro_streak_days") as? Int ?? (isFreshStart ? 0 : 28)

        let grammarProgress: [String: GrammarProgressEntry] = Self.readLegacyJSON(defaults, key: "bunpro_grammar_progress_v1", fallback: [:])
        let savedIds: [String] = Self.readLegacyJSON(defaults, key: "bunpro_saved_grammar_ids", fallback: isFreshStart ? [] : TracksData.defaultSavedIds)
        let flashcards: [FlashcardItem] = Self.readLegacyJSON(defaults, key: "bunpro_custom_flashcards_v2", fallback: [])
        let customNews: [NewsArticle] = Self.readLegacyJSON(defaults, key: "bunpro_custom_news_v2", fallback: [])
        let customQuizzes: [String: [QuizQuestion]] = Self.readLegacyJSON(defaults, key: "bunpro_custom_quizzes_v2", fallback: [:])
        let practicedChars: [String] = Self.readLegacyJSON(defaults, key: "bunpro_practiced_chars_v1", fallback: [])
        let studyHistory: [StudyHistoryEntry] = Self.readLegacyJSON(defaults, key: "bunpro_study_history_v1", fallback: isFreshStart ? [] : TracksData.initialStudyHistory)
        let notifications: [NotificationItem] = Self.readLegacyJSON(defaults, key: "bunpro_notifications_v2", fallback: isFreshStart ? [] : TracksData.initialNotifications)
        let weeklyCheckins: [Bool] = Self.readLegacyJSON(defaults, key: "bunpro_weekly_checkins", fallback: [])
        let legacyLevelsDict: [String: String] = Self.readLegacyJSON(defaults, key: "bunpro_current_levels_v1", fallback: [:])
        let currentLevelsJSON = Self.encodeLevelsJSON(TrackRoadmap.normalizeLevelMap(fromStringDict: legacyLevelsDict))

        let migratedLastStreakDate: String? = (isFreshStart || streakDays == 0) ? nil : todayIso
        try inTransaction {
            try runUpdate(
                """
                INSERT INTO profiles (
                    id, learner_name, active_track, current_levels_json, dark_mode, voice_preset, srs_multiplier,
                    vacation_mode, haptics_enabled, translation_lang, furigana_on,
                    daily_goal_minutes, xp_earned, streak_days, reviews_completed_today,
                    last_active_date, is_fresh_start,
                    completed_stages_json, xp_today, daily_xp_goal, last_streak_date, longest_streak, streak_freezes,
                    created_at, updated_at
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                """,
                params: [
                    .text("default"), .text(learnerName), .text(activeTrack.rawValue), .text(currentLevelsJSON),
                    .bool(darkMode), .text(voicePreset.rawValue), .text(srsMultiplier.rawValue),
                    .bool(vacationMode), .bool(hapticsEnabled), .text(translationLang.rawValue),
                    .bool(furiganaOn), .int(dailyGoal), .int(xpEarned), .int(streakDays),
                    .int(reviewsToday), .text(todayIso), .bool(isFreshStart),
                    .text("{}"), .int(0), .int(GamificationEngine.defaultDailyXpGoal),
                    .optionalText(migratedLastStreakDate), .int(streakDays), .int(GamificationEngine.defaultStreakFreezes),
                    .text(nowIso), .text(nowIso)
                ]
            )

            for (gid, gp) in grammarProgress {
                try runUpdate(
                    """
                    INSERT OR IGNORE INTO grammar_progress (
                        profile_id, grammar_id, srs_stage_num, srs_stage, score, status,
                        reviews_count, correct_count, last_reviewed_at, due_at, next_due_label
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                    params: [
                        .text("default"), .text(gid), .int(gp.srsStageNum), .text(gp.srsStage),
                        .int(gp.score), .text(gp.status.rawValue), .int(gp.reviewsCount),
                        .int(gp.correctCount), .text(gp.lastReviewedAt),
                        .text(Self.resolvedGrammarDueAt(gp, multiplier: srsMultiplier)), .text(gp.nextDueLabel)
                    ]
                )
            }

            for gid in savedIds {
                try runUpdate(
                    "INSERT OR IGNORE INTO saved_grammar (profile_id, grammar_id, created_at) VALUES (?, ?, ?)",
                    params: [.text("default"), .text(gid), .text(nowIso)]
                )
            }

            for fc in flashcards {
                try insertFlashcardTx(profileId: "default", card: fc, createdAt: nowIso)
            }

            for article in customNews {
                try insertNewsTx(profileId: "default", article: article, createdAt: nowIso)
            }

            for (trackRaw, questions) in customQuizzes where !questions.isEmpty {
                if let tk = TrackKey(rawValue: trackRaw) {
                    try runUpdate(
                        "INSERT OR IGNORE INTO custom_quizzes (id, profile_id, track, title, questions_json, created_at) VALUES (?, ?, ?, ?, ?, ?)",
                        params: [
                            .text(Self.generateId("custom-quiz")),
                            .text("default"),
                            .text(tk.rawValue),
                            .text("\(tk.rawValue.uppercased()) Custom Quiz"),
                            .text(Self.encodeJSON(questions)),
                            .text(nowIso)
                        ]
                    )
                }
            }

            for ck in practicedChars {
                let prefix = String(ck.split(separator: ":").first ?? "")
                let tk = TrackKey(rawValue: prefix) ?? activeTrack
                try runUpdate(
                    "INSERT OR IGNORE INTO practiced_chars (profile_id, track, char_key, stroke_count, practiced_at) VALUES (?, ?, ?, 1, ?)",
                    params: [.text("default"), .text(tk.rawValue), .text(ck), .text(nowIso)]
                )
            }

            for (idx, h) in studyHistory.enumerated() {
                let ts = h.timestamp ?? SRSEngine.formatISO8601(now.addingTimeInterval(Double(-idx * 3600)))
                try runUpdate(
                    """
                    INSERT OR IGNORE INTO study_history (
                        id, profile_id, grammar_id, track, title, subtitle, date_label,
                        kind, rating, correct, xp_delta, timestamp
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                    params: [
                        .text(h.id), .text("default"), .optionalText(h.grammarId), .text(h.track.rawValue),
                        .text(h.title), .text(h.subtitle), .text(h.dateLabel), .text(h.kind.rawValue),
                        .optionalText(h.rating?.rawValue), .optionalInt(h.correct.map { $0 ? 1 : 0 }),
                        .int(h.xp), .text(ts)
                    ]
                )
            }

            for (idx, n) in notifications.enumerated() {
                let created = n.createdAt ?? SRSEngine.formatISO8601(now.addingTimeInterval(Double(-idx * 3600)))
                let targetRoute = n.targetRoute ?? TracksData.notificationTargets[n.id] ?? .review
                try runUpdate(
                    """
                    INSERT OR IGNORE INTO notifications (
                        id, profile_id, section, sf_symbol, icon_style, title, body,
                        time_label, unread, target_route, target_grammar_id, created_at
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                    params: [
                        .text(n.id), .text("default"), .text(n.section.rawValue), .text(n.sfSymbol),
                        .text(n.iconStyle.rawValue), .text(n.title), .text(n.body), .text(n.time),
                        .bool(n.unread), .text(targetRoute.rawValue), .optionalText(n.targetGrammarId), .text(created)
                    ]
                )
            }

            let week = Self.currentWeekDates(now: now)
            if weeklyCheckins.count == 7 {
                for (i, checked) in weeklyCheckins.enumerated() where checked {
                    try runUpdate(
                        "INSERT OR IGNORE INTO daily_checkins (profile_id, date_iso, completed_minutes, reviews_count) VALUES (?, ?, ?, ?)",
                        params: [.text("default"), .text(week.dates[i]), .int(dailyGoal), .int(reviewsToday)]
                    )
                }
            }
        }
    }

    private func seedCleanDefaultProfile() throws {
        let now = Date()
        let nowIso = SRSEngine.formatISO8601(now)
        let todayIso = Self.todayDateISO(now: now)
        let defaultLevelsJSON = Self.encodeLevelsJSON(TrackRoadmap.defaultLevelByTrack)

        try inTransaction {
            try runUpdate(
                """
                INSERT INTO profiles (
                    id, learner_name, active_track, current_levels_json, dark_mode, voice_preset, srs_multiplier,
                    vacation_mode, haptics_enabled, translation_lang, furigana_on,
                    daily_goal_minutes, xp_earned, streak_days, reviews_completed_today,
                    last_active_date, is_fresh_start,
                    completed_stages_json, xp_today, daily_xp_goal, last_streak_date, longest_streak, streak_freezes,
                    created_at, updated_at
                ) VALUES (?, 'Kenji', 'jlpt', ?, 0, 'keiko', '1.0x', 0, 1, 'English', 1, 20, 0, 0, 0, ?, 1, '{}', 0, 50, NULL, 0, 2, ?, ?)
                """,
                params: [.text("default"), .text(defaultLevelsJSON), .text(todayIso), .text(nowIso), .text(nowIso)]
            )
        }
    }

    private static func readLegacyJSON<T: Decodable>(_ defaults: UserDefaults, key: String, fallback: T) -> T {
        guard let data = defaults.data(forKey: key) else { return fallback }
        return (try? JSONDecoder().decode(T.self, from: data)) ?? fallback
    }

    // MARK: - Profiles

    private func mapProfile(_ row: SQLRow) -> ProfileRecord {
        let levels = Self.decodeLevelsJSON(row.optionalString("current_levels_json"))
        let completedStages = Self.decodeCompletedStagesJSON(row.optionalString("completed_stages_json"))
        let streakDays = max(0, row.int("streak_days"))
        let xpToday = max(0, row.int("xp_today", fallback: 0))
        let dailyXpGoal = min(500, max(10, row.int("daily_xp_goal", fallback: GamificationEngine.defaultDailyXpGoal)))
        let rawLastStreak = row.optionalString("last_streak_date")?.trimmingCharacters(in: .whitespacesAndNewlines)
        let lastStreakDate = (rawLastStreak?.isEmpty == false) ? rawLastStreak : nil
        let longestStreak = max(streakDays, max(0, row.int("longest_streak", fallback: streakDays)))
        let streakFreezes = min(10, max(0, row.int("streak_freezes", fallback: GamificationEngine.defaultStreakFreezes)))

        return ProfileRecord(
            id: row.string("id"),
            learnerName: row.string("learner_name", fallback: "Kenji"),
            activeTrack: TrackKey(rawValue: row.string("active_track")) ?? .jlpt,
            currentLevelByTrack: levels,
            darkMode: row.bool("dark_mode"),
            voicePreset: VoicePreset(rawValue: row.string("voice_preset")) ?? .keiko,
            srsMultiplier: SRSMultiplier(rawValue: row.string("srs_multiplier")) ?? .standard,
            vacationMode: row.bool("vacation_mode"),
            hapticsEnabled: row.bool("haptics_enabled", fallback: true),
            translationLang: TranslationLang(rawValue: row.string("translation_lang")) ?? .english,
            furiganaOn: row.bool("furigana_on", fallback: true),
            dailyGoalMinutes: max(5, row.int("daily_goal_minutes", fallback: 20)),
            xpEarned: max(0, row.int("xp_earned")),
            streakDays: streakDays,
            reviewsCompletedToday: max(0, row.int("reviews_completed_today")),
            lastActiveDate: row.string("last_active_date"),
            isFreshStart: row.bool("is_fresh_start"),
            completedStages: completedStages,
            xpToday: xpToday,
            dailyXpGoal: dailyXpGoal,
            lastStreakDate: lastStreakDate,
            longestStreak: longestStreak,
            streakFreezes: streakFreezes,
            createdAt: row.string("created_at"),
            updatedAt: row.string("updated_at")
        )
    }

    public func listProfiles() throws -> [ProfileSummary] {
        let rows = try queryRows(
            "SELECT id, learner_name, active_track, xp_earned, streak_days, is_fresh_start FROM profiles ORDER BY CASE WHEN id = 'default' THEN 0 ELSE 1 END, created_at ASC"
        )
        return rows.map { r in
            ProfileSummary(
                id: r.string("id"),
                learnerName: r.string("learner_name", fallback: "Kenji"),
                activeTrack: TrackKey(rawValue: r.string("active_track")) ?? .jlpt,
                xpEarned: max(0, r.int("xp_earned")),
                streakDays: max(0, r.int("streak_days")),
                isFreshStart: r.bool("is_fresh_start")
            )
        }
    }

    public func getProfile(_ profileId: String = "default") throws -> ProfileRecord? {
        guard let row = try queryOne("SELECT * FROM profiles WHERE id = ?", params: [.text(profileId)]) else {
            return nil
        }
        return mapProfile(row)
    }

    public func requireProfile(_ profileId: String = "default") throws -> ProfileRecord {
        if let profile = try getProfile(profileId) {
            return profile
        }
        throw SQLiteDatabaseError.notFound("Profile \"\(profileId)\" not found.")
    }

    @discardableResult
    public func createProfile(
        id explicitId: String? = nil,
        learnerName: String,
        activeTrack: TrackKey = .jlpt,
        dailyGoalMinutes: Int = 20,
        translationLang: TranslationLang = .english,
        freshStart: Bool = true
    ) throws -> ProfileRecord {
        let now = Date()
        let nowIso = SRSEngine.formatISO8601(now)
        let todayIso = Self.todayDateISO(now: now)

        let cleanName = learnerName.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = cleanName.isEmpty ? "Learner" : cleanName
        let rawId = (explicitId ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let id = rawId.isEmpty ? Self.generateId("profile") : rawId

        if try getProfile(id) != nil {
            throw SQLiteDatabaseError.conflict("Profile \"\(id)\" already exists.")
        }

        let clampedGoal = min(180, max(5, dailyGoalMinutes))
        let defaultLevelsJSON = Self.encodeLevelsJSON(TrackRoadmap.defaultLevelByTrack)

        try inTransaction {
            try runUpdate(
                """
                INSERT INTO profiles (
                    id, learner_name, active_track, current_levels_json, dark_mode, voice_preset, srs_multiplier,
                    vacation_mode, haptics_enabled, translation_lang, furigana_on,
                    daily_goal_minutes, xp_earned, streak_days, reviews_completed_today,
                    last_active_date, is_fresh_start,
                    completed_stages_json, xp_today, daily_xp_goal, last_streak_date, longest_streak, streak_freezes,
                    created_at, updated_at
                ) VALUES (?, ?, ?, ?, 0, 'keiko', '1.0x', 0, 1, ?, 1, ?, 0, 0, 0, ?, ?, '{}', 0, 50, NULL, 0, 2, ?, ?)
                """,
                params: [
                    .text(id), .text(finalName), .text(activeTrack.rawValue), .text(defaultLevelsJSON),
                    .text(translationLang.rawValue), .int(clampedGoal), .text(todayIso),
                    .bool(freshStart), .text(nowIso), .text(nowIso)
                ]
            )

            try insertNotificationTx(
                profileId: id,
                sfSymbol: "hand.wave.fill",
                iconStyle: .primarySoft,
                title: "Welcome, \(finalName)!",
                body: "Start your first SRS review session to build a daily study streak.",
                targetRoute: .srsSession,
                now: now
            )
        }

        return try requireProfile(id)
    }

    @discardableResult
    public func updateProfile(
        _ profileId: String,
        learnerName: String? = nil,
        activeTrack: TrackKey? = nil,
        currentLevelByTrack: [TrackKey: String]? = nil,
        darkMode: Bool? = nil,
        voicePreset: VoicePreset? = nil,
        srsMultiplier: SRSMultiplier? = nil,
        vacationMode: Bool? = nil,
        hapticsEnabled: Bool? = nil,
        translationLang: TranslationLang? = nil,
        furiganaOn: Bool? = nil,
        dailyGoalMinutes: Int? = nil,
        xpEarned: Int? = nil,
        addXp: Int? = nil,
        reviewsCompletedToday: Int? = nil,
        incrementReviews: Int? = nil,
        completedStages: [String: StageCompletionRecord]? = nil,
        xpToday: Int? = nil,
        dailyXpGoal: Int? = nil,
        lastStreakDate: String?? = nil,
        longestStreak: Int? = nil,
        streakFreezes: Int? = nil,
        streakDays: Int? = nil
    ) throws -> ProfileRecord {
        return try inTransaction {
            let current = try requireProfile(profileId)
            let nowIso = SRSEngine.formatISO8601(Date())

            let nextName: String
            if let learnerName = learnerName {
                let trimmed = learnerName.trimmingCharacters(in: .whitespacesAndNewlines)
                nextName = trimmed.isEmpty ? current.learnerName : trimmed
            } else {
                nextName = current.learnerName
            }

            let nextLevels = TrackRoadmap.normalizeLevelMap(
                currentLevelByTrack ?? current.currentLevelByTrack
            )
            let nextLevelsJSON = Self.encodeLevelsJSON(nextLevels)

            let nextGoal = dailyGoalMinutes.map { min(240, max(5, $0)) } ?? current.dailyGoalMinutes
            var nextXp = current.xpEarned
            if let xpEarned = xpEarned {
                nextXp = max(0, xpEarned)
            } else if let addXp = addXp {
                nextXp = max(0, current.xpEarned + addXp)
            }

            var nextReviews = current.reviewsCompletedToday
            if let reviewsCompletedToday = reviewsCompletedToday {
                nextReviews = max(0, reviewsCompletedToday)
            } else if let incrementReviews = incrementReviews {
                nextReviews = max(0, current.reviewsCompletedToday + incrementReviews)
            }

            let nextStages = completedStages ?? (current.completedStages ?? [:])
            let nextStagesJSON = Self.encodeCompletedStagesJSON(nextStages)
            let nextXpToday = xpToday.map { max(0, $0) } ?? (current.xpToday ?? 0)
            let nextDailyXpGoal = dailyXpGoal.map { min(500, max(10, $0)) }
                ?? (current.dailyXpGoal ?? GamificationEngine.defaultDailyXpGoal)
            let nextStreakDays = streakDays.map { max(0, $0) } ?? current.streakDays
            let nextLastStreakDate: String?
            if let explicitLast = lastStreakDate {
                nextLastStreakDate = explicitLast
            } else {
                nextLastStreakDate = current.lastStreakDate
            }
            let nextLongest = max(
                nextStreakDays,
                longestStreak.map { max(0, $0) } ?? (current.longestStreak ?? nextStreakDays)
            )
            let nextFreezes = streakFreezes.map { min(10, max(0, $0)) }
                ?? (current.streakFreezes ?? GamificationEngine.defaultStreakFreezes)

            try runUpdate(
                """
                UPDATE profiles SET
                    learner_name = ?, active_track = ?, current_levels_json = ?, dark_mode = ?, voice_preset = ?,
                    srs_multiplier = ?, vacation_mode = ?, haptics_enabled = ?,
                    translation_lang = ?, furigana_on = ?, daily_goal_minutes = ?,
                    xp_earned = ?, streak_days = ?, reviews_completed_today = ?,
                    completed_stages_json = ?, xp_today = ?, daily_xp_goal = ?,
                    last_streak_date = ?, longest_streak = ?, streak_freezes = ?,
                    updated_at = ?
                WHERE id = ?
                """,
                params: [
                    .text(nextName),
                    .text((activeTrack ?? current.activeTrack).rawValue),
                    .text(nextLevelsJSON),
                    .bool(darkMode ?? current.darkMode),
                    .text((voicePreset ?? current.voicePreset).rawValue),
                    .text((srsMultiplier ?? current.srsMultiplier).rawValue),
                    .bool(vacationMode ?? current.vacationMode),
                    .bool(hapticsEnabled ?? current.hapticsEnabled),
                    .text((translationLang ?? current.translationLang).rawValue),
                    .bool(furiganaOn ?? current.furiganaOn),
                    .int(nextGoal),
                    .int(nextXp),
                    .int(nextStreakDays),
                    .int(nextReviews),
                    .text(nextStagesJSON),
                    .int(nextXpToday),
                    .int(nextDailyXpGoal),
                    .optionalText(nextLastStreakDate),
                    .int(nextLongest),
                    .int(nextFreezes),
                    .text(nowIso),
                    .text(profileId)
                ]
            )
            return try requireProfile(profileId)
        }
    }

    // MARK: - Activity & Notifications (Transaction Helpers)

    @discardableResult
    private func recordStudyActivityTx(
        profileId: String,
        xpDelta: Int,
        reviewsDelta: Int = 0,
        minutesDelta: Int = 1,
        countsAsActivity: Bool = false,
        now: Date = Date()
    ) throws -> (profile: ProfileRecord, streakUpdate: StreakUpdateResult) {
        let nowIso = SRSEngine.formatISO8601(now)
        let todayIso = GamificationEngine.getLocalDateIso(now)

        let profile = try requireProfile(profileId)
        let streakInput = StreakStateInput(
            streakDays: profile.streakDays,
            longestStreak: max(profile.streakDays, profile.longestStreak ?? profile.streakDays),
            xpToday: profile.xpToday ?? 0,
            dailyXpGoal: profile.dailyXpGoal ?? GamificationEngine.defaultDailyXpGoal,
            lastStreakDate: profile.lastStreakDate,
            streakFreezes: profile.streakFreezes ?? GamificationEngine.defaultStreakFreezes
        )
        let activity = GamificationEngine.applyDailyActivity(
            state: streakInput,
            gainedXp: max(0, xpDelta),
            todayIso: todayIso,
            vacationMode: profile.vacationMode,
            countsAsActivity: countsAsActivity || xpDelta > 0 || reviewsDelta > 0
        )

        var nextReviewsToday = profile.lastActiveDate == todayIso ? profile.reviewsCompletedToday : 0
        nextReviewsToday += reviewsDelta
        let nextXp = max(0, profile.xpEarned + xpDelta)
        let nextState = activity.nextState

        try runUpdate(
            """
            UPDATE profiles
            SET xp_earned = ?, streak_days = ?, longest_streak = ?, xp_today = ?,
                last_streak_date = ?, streak_freezes = ?,
                reviews_completed_today = ?, last_active_date = ?, updated_at = ?
            WHERE id = ?
            """,
            params: [
                .int(nextXp),
                .int(nextState.streakDays),
                .int(nextState.longestStreak),
                .int(nextState.xpToday),
                .optionalText(nextState.lastStreakDate),
                .int(nextState.streakFreezes),
                .int(nextReviewsToday),
                .text(todayIso),
                .text(nowIso),
                .text(profileId)
            ]
        )

        try runUpdate(
            """
            INSERT INTO daily_checkins (profile_id, date_iso, completed_minutes, reviews_count)
            VALUES (?, ?, ?, ?)
            ON CONFLICT(profile_id, date_iso) DO UPDATE SET
                completed_minutes = completed_minutes + excluded.completed_minutes,
                reviews_count = reviews_count + excluded.reviews_count
            """,
            params: [.text(profileId), .text(todayIso), .int(minutesDelta), .int(reviewsDelta)]
        )

        let milestones = [1, 7, 14, 30, 50, 100]
        if nextState.streakDays > profile.streakDays && milestones.contains(nextState.streakDays) {
            try insertNotificationTx(
                profileId: profileId,
                sfSymbol: "flame.fill",
                iconStyle: .secondary,
                title: "\(nextState.streakDays)-Day Streak Milestone!",
                body: "You hit \(nextState.streakDays) consecutive days of study. Keep the momentum going!",
                targetRoute: .profile,
                now: now
            )
        }

        let updatedProfile = try requireProfile(profileId)
        return (updatedProfile, activity)
    }

    @discardableResult
    private func insertNotificationTx(
        profileId: String,
        sfSymbol: String,
        iconStyle: NotificationIconStyle,
        title: String,
        body: String,
        targetRoute: RouteId,
        targetGrammarId: String? = nil,
        now: Date = Date()
    ) throws -> NotificationItem {
        let nowIso = SRSEngine.formatISO8601(now)
        let id = Self.generateId("notif")
        try runUpdate(
            """
            INSERT INTO notifications (
                id, profile_id, section, sf_symbol, icon_style, title, body,
                time_label, unread, target_route, target_grammar_id, created_at
            ) VALUES (?, ?, 'today', ?, ?, ?, ?, 'Just now', 1, ?, ?, ?)
            """,
            params: [
                .text(id), .text(profileId), .text(sfSymbol), .text(iconStyle.rawValue),
                .text(title), .text(body), .text(targetRoute.rawValue),
                .optionalText(targetGrammarId), .text(nowIso)
            ]
        )
        return NotificationItem(
            id: id,
            section: .today,
            sfSymbol: sfSymbol,
            iconStyle: iconStyle,
            title: title,
            body: body,
            time: "Just now",
            unread: true,
            targetRoute: targetRoute,
            targetGrammarId: targetGrammarId,
            createdAt: nowIso
        )
    }

    @discardableResult
    private func insertStudyHistoryTx(
        profileId: String,
        grammarId: String? = nil,
        track: TrackKey,
        title: String,
        subtitle: String,
        kind: StudyHistoryKind,
        rating: SRSRating? = nil,
        correct: Bool? = nil,
        xpDelta: Int,
        now: Date = Date()
    ) throws -> StudyHistoryEntry {
        let nowIso = SRSEngine.formatISO8601(now)
        let todayIso = Self.todayDateISO(now: now)
        let id = Self.generateId("hist")
        let dateLabel = Self.formatDateLabel(isoTimestamp: nowIso, todayIso: todayIso)

        try runUpdate(
            """
            INSERT INTO study_history (
                id, profile_id, grammar_id, track, title, subtitle, date_label,
                kind, rating, correct, xp_delta, timestamp
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """,
            params: [
                .text(id), .text(profileId), .optionalText(grammarId), .text(track.rawValue),
                .text(title), .text(subtitle), .text(dateLabel), .text(kind.rawValue),
                .optionalText(rating?.rawValue), .optionalInt(correct.map { $0 ? 1 : 0 }),
                .int(xpDelta), .text(nowIso)
            ]
        )

        return StudyHistoryEntry(
            id: id,
            grammarId: grammarId,
            track: track,
            title: title,
            subtitle: subtitle,
            dateLabel: dateLabel,
            xp: xpDelta,
            kind: kind,
            rating: rating,
            correct: correct,
            timestamp: nowIso
        )
    }

    // MARK: - SRS & Grammar Progress

    private func applyAndUpsertGrammarProgressTx(
        profile: ProfileRecord,
        base: GrammarPointItem,
        rating: SRSRating,
        nowIso: String
    ) throws -> (applied: GrammarProgressEntry, wasMastered: Bool) {
        let existing = try queryOne(
            "SELECT * FROM grammar_progress WHERE profile_id = ? AND grammar_id = ?",
            params: [.text(profile.id), .text(base.id)]
        )

        let currentStageNum: Int
        let currentScore: Int
        let currentReviewsCount: Int
        let prevCorrectCount: Int

        if let row = existing {
            currentStageNum = row.int("srs_stage_num", fallback: 1)
            currentScore = row.int("score")
            currentReviewsCount = row.int("reviews_count")
            prevCorrectCount = row.int("correct_count")
        } else if profile.isFreshStart {
            currentStageNum = 1
            currentScore = 0
            currentReviewsCount = 0
            prevCorrectCount = 0
        } else {
            currentStageNum = base.srsStageNum
            currentScore = base.score
            currentReviewsCount = base.reviewsCount
            prevCorrectCount = Int((Double(base.reviewsCount) * Double(min(100, max(0, base.score))) / 100.0).rounded())
        }

        let wasMastered = currentStageNum >= 6
        let applied = SRSEngine.applySRSReview(
            srsStageNum: currentStageNum,
            score: currentScore,
            reviewsCount: currentReviewsCount,
            correctCount: prevCorrectCount,
            rating: rating,
            multiplier: profile.srsMultiplier,
            nowIso: nowIso
        )

        try runUpdate(
            """
            INSERT INTO grammar_progress (
                profile_id, grammar_id, srs_stage_num, srs_stage, score, status,
                reviews_count, correct_count, last_reviewed_at, due_at, next_due_label
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(profile_id, grammar_id) DO UPDATE SET
                srs_stage_num = excluded.srs_stage_num,
                srs_stage = excluded.srs_stage,
                score = excluded.score,
                status = excluded.status,
                reviews_count = excluded.reviews_count,
                correct_count = excluded.correct_count,
                last_reviewed_at = excluded.last_reviewed_at,
                due_at = excluded.due_at,
                next_due_label = excluded.next_due_label
            """,
            params: [
                .text(profile.id), .text(base.id), .int(applied.srsStageNum),
                .text(applied.srsStage), .int(applied.score), .text(applied.status.rawValue),
                .int(applied.reviewsCount), .int(applied.correctCount),
                .text(applied.lastReviewedAt), .text(applied.dueAt ?? nowIso),
                .text(applied.nextDueLabel)
            ]
        )

        return (applied, wasMastered)
    }

    public func recordSRSReview(
        profileId: String,
        grammarId: String,
        rating: SRSRating,
        now: Date = Date()
    ) throws -> GrammarProgressEntry {
        guard let base = TracksData.grammarPoints.first(where: { $0.id == grammarId }) else {
            throw SQLiteDatabaseError.notFound("Grammar point \"\(grammarId)\" not found.")
        }

        return try inTransaction {
            let profile = try requireProfile(profileId)
            let nowIso = SRSEngine.formatISO8601(now)
            let (applied, wasMastered) = try applyAndUpsertGrammarProgressTx(
                profile: profile,
                base: base,
                rating: rating,
                nowIso: nowIso
            )

            let xpDelta = rating == .again ? 5 : 15
            _ = try recordStudyActivityTx(profileId: profileId, xpDelta: xpDelta, reviewsDelta: 1, minutesDelta: 2, now: now)

            _ = try insertStudyHistoryTx(
                profileId: profileId,
                grammarId: grammarId,
                track: base.track,
                title: base.title,
                subtitle: "\(applied.srsStage) · Rated \(rating.rawValue) (\(applied.nextDueLabel))",
                kind: .srs,
                rating: rating,
                correct: rating != .again,
                xpDelta: xpDelta,
                now: now
            )

            if !wasMastered && applied.srsStageNum >= 6 {
                try insertNotificationTx(
                    profileId: profileId,
                    sfSymbol: "trophy.fill",
                    iconStyle: .tertiary,
                    title: "Mastered \(base.title)!",
                    body: "You reached \(applied.srsStage) on \"\(base.title)\" (\(base.level)).",
                    targetRoute: .grammarPoint,
                    targetGrammarId: grammarId,
                    now: now
                )
            }

            return applied
        }
    }

    public func toggleSavedGrammar(profileId: String, grammarId: String) throws -> (added: Bool, ids: [String]) {
        return try inTransaction {
            _ = try requireProfile(profileId)
            let existing = try queryOne(
                "SELECT grammar_id FROM saved_grammar WHERE profile_id = ? AND grammar_id = ?",
                params: [.text(profileId), .text(grammarId)]
            )
            let added: Bool
            if existing != nil {
                try runUpdate(
                    "DELETE FROM saved_grammar WHERE profile_id = ? AND grammar_id = ?",
                    params: [.text(profileId), .text(grammarId)]
                )
                added = false
            } else {
                try runUpdate(
                    "INSERT OR IGNORE INTO saved_grammar (profile_id, grammar_id, created_at) VALUES (?, ?, ?)",
                    params: [.text(profileId), .text(grammarId), .text(SRSEngine.formatISO8601(Date()))]
                )
                added = true
            }
            return (added, try listSavedGrammarIds(profileId))
        }
    }

    private func listSavedGrammarIds(_ profileId: String) throws -> [String] {
        let rows = try queryRows(
            "SELECT grammar_id FROM saved_grammar WHERE profile_id = ? ORDER BY created_at DESC",
            params: [.text(profileId)]
        )
        return rows.map { $0.string("grammar_id") }
    }

    // MARK: - Custom Flashcards

    private func mapFlashcard(_ row: SQLRow) -> FlashcardItem {
        FlashcardItem(
            id: row.string("id"),
            track: TrackKey(rawValue: row.string("track")) ?? .jlpt,
            lang: row.string("lang"),
            level: row.optionalString("level").flatMap { $0.isEmpty ? nil : $0 },
            stage: row.string("stage"),
            pattern: row.string("pattern"),
            pos: row.string("pos"),
            meaning: row.string("meaning"),
            nuance: row.string("nuance"),
            jp: row.string("jp"),
            en: row.string("en"),
            isCustom: true,
            srsStageNum: row.int("srs_stage_num", fallback: 1),
            reviewsCount: row.int("reviews_count"),
            correctCount: row.int("correct_count"),
            lastReviewedAt: row.optionalString("last_reviewed_at"),
            dueAt: row.optionalString("due_at")
        )
    }

    private func insertFlashcardTx(profileId: String, card: FlashcardItem, createdAt: String) throws {
        let cleanLevel = card.level.flatMap { $0.isEmpty ? nil : $0 }
        try runUpdate(
            """
            INSERT OR IGNORE INTO custom_flashcards (
                id, profile_id, track, lang, level, stage, pattern, pos, meaning, nuance,
                jp, en, srs_stage_num, reviews_count, correct_count, last_reviewed_at, due_at, created_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """,
            params: [
                .text(card.id), .text(profileId), .text(card.track.rawValue), .text(card.lang),
                .optionalText(cleanLevel), .text(card.stage), .text(card.pattern), .text(card.pos),
                .text(card.meaning), .text(card.nuance), .text(card.jp), .text(card.en),
                .int(card.srsStageNum ?? 1), .int(card.reviewsCount ?? 0), .int(card.correctCount ?? 0),
                .optionalText(card.lastReviewedAt), .text(card.dueAt ?? createdAt), .text(createdAt)
            ]
        )
    }

    public func addCustomFlashcard(profileId: String, card: FlashcardItem) throws -> FlashcardItem {
        return try inTransaction {
            _ = try requireProfile(profileId)
            let nowIso = SRSEngine.formatISO8601(Date())
            var normalized = card
            normalized.isCustom = true
            if normalized.srsStageNum == nil { normalized.srsStageNum = 1 }
            if normalized.reviewsCount == nil { normalized.reviewsCount = 0 }
            if normalized.correctCount == nil { normalized.correctCount = 0 }
            if normalized.dueAt == nil { normalized.dueAt = nowIso }
            try insertFlashcardTx(profileId: profileId, card: normalized, createdAt: nowIso)
            return normalized
        }
    }

    public func updateCustomFlashcard(
        profileId: String,
        id: String,
        track: TrackKey? = nil,
        stage: String? = nil,
        pattern: String? = nil,
        pos: String? = nil,
        meaning: String? = nil,
        nuance: String? = nil,
        jp: String? = nil,
        en: String? = nil
    ) throws -> FlashcardItem {
        return try inTransaction {
            _ = try requireProfile(profileId)
            guard let row = try queryOne(
                "SELECT * FROM custom_flashcards WHERE id = ? AND profile_id = ?",
                params: [.text(id), .text(profileId)]
            ) else {
                throw SQLiteDatabaseError.notFound("Flashcard \"\(id)\" not found.")
            }
            let cur = mapFlashcard(row)
            let nextTrack = track ?? cur.track
            let nextLang = TracksData.trackMeta[nextTrack]?.langCode ?? cur.lang
            let nextPattern = pattern?.trimmingCharacters(in: .whitespacesAndNewlines) ?? cur.pattern
            let nextMeaning = meaning?.trimmingCharacters(in: .whitespacesAndNewlines) ?? cur.meaning
            if nextPattern.isEmpty || nextMeaning.isEmpty {
                throw SQLiteDatabaseError.validation("Flashcard pattern and meaning cannot be empty.")
            }

            try runUpdate(
                """
                UPDATE custom_flashcards SET
                    track = ?, lang = ?, stage = ?, pattern = ?, pos = ?,
                    meaning = ?, nuance = ?, jp = ?, en = ?
                WHERE id = ? AND profile_id = ?
                """,
                params: [
                    .text(nextTrack.rawValue),
                    .text(nextLang),
                    .text(stage?.trimmingCharacters(in: .whitespacesAndNewlines) ?? cur.stage),
                    .text(nextPattern),
                    .text(pos?.trimmingCharacters(in: .whitespacesAndNewlines) ?? cur.pos),
                    .text(nextMeaning),
                    .text(nuance?.trimmingCharacters(in: .whitespacesAndNewlines) ?? cur.nuance),
                    .text(jp?.trimmingCharacters(in: .whitespacesAndNewlines) ?? cur.jp),
                    .text(en?.trimmingCharacters(in: .whitespacesAndNewlines) ?? cur.en),
                    .text(id),
                    .text(profileId)
                ]
            )
            let updatedRow = try queryOne(
                "SELECT * FROM custom_flashcards WHERE id = ? AND profile_id = ?",
                params: [.text(id), .text(profileId)]
            )!
            return mapFlashcard(updatedRow)
        }
    }

    public func deleteCustomFlashcard(profileId: String, id: String) throws {
        _ = try runUpdate(
            "DELETE FROM custom_flashcards WHERE id = ? AND profile_id = ?",
            params: [.text(id), .text(profileId)]
        )
    }

    @discardableResult
    public func reviewCustomFlashcard(
        profileId: String,
        id: String,
        rating: SRSRating,
        now: Date = Date()
    ) throws -> FlashcardItem {
        return try inTransaction {
            let profile = try requireProfile(profileId)
            guard let row = try queryOne(
                "SELECT * FROM custom_flashcards WHERE id = ? AND profile_id = ?",
                params: [.text(id), .text(profileId)]
            ) else {
                throw SQLiteDatabaseError.notFound("Flashcard \"\(id)\" not found.")
            }
            let cur = mapFlashcard(row)
            let nowIso = SRSEngine.formatISO8601(now)
            let applied = SRSEngine.applyFlashcardSRSReview(
                srsStageNum: cur.srsStageNum,
                reviewsCount: cur.reviewsCount,
                correctCount: cur.correctCount,
                rating: rating,
                multiplier: profile.srsMultiplier,
                nowIso: nowIso
            )

            try runUpdate(
                """
                UPDATE custom_flashcards
                SET srs_stage_num = ?, reviews_count = ?, correct_count = ?, last_reviewed_at = ?, due_at = ?
                WHERE id = ? AND profile_id = ?
                """,
                params: [
                    .int(applied.srsStageNum), .int(applied.reviewsCount), .int(applied.correctCount),
                    .text(applied.lastReviewedAt), .text(applied.dueAt),
                    .text(id), .text(profileId)
                ]
            )

            let xpDelta = rating == .again ? 5 : 10
            _ = try recordStudyActivityTx(profileId: profileId, xpDelta: xpDelta, reviewsDelta: 1, minutesDelta: 1, now: now)
            _ = try insertStudyHistoryTx(
                profileId: profileId,
                track: cur.track,
                title: cur.pattern,
                subtitle: "Flashcard · Stage \(applied.srsStageNum) (\(applied.nextDueLabel))",
                kind: .flashcard,
                rating: rating,
                correct: rating != .again,
                xpDelta: xpDelta,
                now: now
            )

            let updatedRow = try queryOne(
                "SELECT * FROM custom_flashcards WHERE id = ? AND profile_id = ?",
                params: [.text(id), .text(profileId)]
            )!
            return mapFlashcard(updatedRow)
        }
    }

    // MARK: - Custom News & Read Tracking

    private func insertNewsTx(profileId: String, article: NewsArticle, createdAt: String) throws {
        let titleText = article.titleSegments.map(\.text).joined()
        let preview = String(article.paragraphs.first?.map(\.text).joined().prefix(140) ?? "")
        let highlights = article.paragraphs.flatMap { $0 }.compactMap(\.dictWord)

        try runUpdate(
            """
            INSERT OR IGNORE INTO custom_news (
                id, profile_id, track, category, title, date_label, level, preview,
                paragraphs_json, translation, highlights_json, lang, badge, read_time,
                title_segments_json, speech, grammar_ids_json, created_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """,
            params: [
                .text(article.id), .text(profileId), .text(article.track.rawValue),
                .text("AI Read"), .text(titleText.isEmpty ? "Custom Article" : titleText),
                .text(article.date), .text(article.level ?? ""), .text(preview),
                .text(Self.encodeJSON(article.paragraphs)), .text(article.translation),
                .text(Self.encodeJSON(highlights)), .text(article.lang), .text(article.badge),
                .text(article.readTime), .text(Self.encodeJSON(article.titleSegments)),
                .text(article.speech), .text(Self.encodeJSON(article.grammarIds)), .text(createdAt)
            ]
        )
    }

    public func addCustomNews(profileId: String, article: NewsArticle) throws {
        try inTransaction {
            _ = try requireProfile(profileId)
            var copy = article
            copy.isCustom = true
            try insertNewsTx(profileId: profileId, article: copy, createdAt: SRSEngine.formatISO8601(Date()))
        }
    }

    public func deleteCustomNews(profileId: String, id: String) throws {
        _ = try runUpdate(
            "DELETE FROM custom_news WHERE id = ? AND profile_id = ?",
            params: [.text(id), .text(profileId)]
        )
    }

    public func markNewsRead(
        profileId: String,
        articleId: String,
        track: TrackKey? = nil,
        title: String? = nil,
        subtitle: String? = nil,
        now: Date = Date()
    ) throws -> (alreadyRead: Bool, xpDelta: Int, readNewsIds: [String]) {
        let cleanId = articleId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanId.isEmpty else {
            throw SQLiteDatabaseError.validation("Article ID is required.")
        }

        return try inTransaction {
            let profile = try requireProfile(profileId)
            let existing = try queryOne(
                "SELECT article_id FROM news_reads WHERE profile_id = ? AND article_id = ?",
                params: [.text(profileId), .text(cleanId)]
            )
            if existing != nil {
                return (true, 0, try listReadNewsIds(profileId))
            }

            let nowIso = SRSEngine.formatISO8601(now)
            let xpDelta = 15
            try runUpdate(
                "INSERT INTO news_reads (profile_id, article_id, xp_awarded, read_at) VALUES (?, ?, ?, ?)",
                params: [.text(profileId), .text(cleanId), .int(xpDelta), .text(nowIso)]
            )

            _ = try recordStudyActivityTx(profileId: profileId, xpDelta: xpDelta, reviewsDelta: 0, minutesDelta: 3, now: now)
            _ = try insertStudyHistoryTx(
                profileId: profileId,
                track: track ?? profile.activeTrack,
                title: title ?? "Daily News · \(cleanId)",
                subtitle: subtitle ?? "Article read",
                kind: .news,
                xpDelta: xpDelta,
                now: now
            )

            return (false, xpDelta, try listReadNewsIds(profileId))
        }
    }

    private func listReadNewsIds(_ profileId: String) throws -> [String] {
        let rows = try queryRows(
            "SELECT article_id FROM news_reads WHERE profile_id = ? ORDER BY read_at DESC",
            params: [.text(profileId)]
        )
        return rows.map { $0.string("article_id") }
    }

    // MARK: - Custom Quizzes & Quiz Attempts

    @discardableResult
    public func addCustomQuiz(
        profileId: String,
        track: TrackKey,
        questions: [QuizQuestion],
        title: String? = nil
    ) throws -> CustomQuizSet {
        return try inTransaction {
            _ = try requireProfile(profileId)
            let id = Self.generateId("custom-quiz")
            let nowIso = SRSEngine.formatISO8601(Date())
            let finalTitle = (title?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 }
                ?? "\(track.rawValue.uppercased()) AI Mini Test"

            try runUpdate(
                "INSERT INTO custom_quizzes (id, profile_id, track, title, questions_json, created_at) VALUES (?, ?, ?, ?, ?, ?)",
                params: [
                    .text(id), .text(profileId), .text(track.rawValue),
                    .text(finalTitle), .text(Self.encodeJSON(questions)), .text(nowIso)
                ]
            )
            return CustomQuizSet(id: id, track: track, title: finalTitle, questions: questions, createdAt: nowIso)
        }
    }

    public func deleteCustomQuiz(profileId: String, id: String) throws {
        _ = try runUpdate(
            "DELETE FROM custom_quizzes WHERE id = ? AND profile_id = ?",
            params: [.text(id), .text(profileId)]
        )
    }

    @discardableResult
    public func recordQuizAttempt(
        profileId: String,
        track: TrackKey,
        quizKey: String,
        title: String,
        score: Int,
        total: Int,
        durationSec: Int = 0,
        now: Date = Date()
    ) throws -> QuizAttempt {
        let safeTotal = max(1, total)
        let safeScore = max(0, min(safeTotal, score))
        let safeDuration = max(0, durationSec)
        let pct = Int(((Double(safeScore) / Double(safeTotal)) * 100.0).rounded())

        return try inTransaction {
            _ = try requireProfile(profileId)
            let id = Self.generateId("qa")
            let nowIso = SRSEngine.formatISO8601(now)
            try runUpdate(
                """
                INSERT INTO quiz_attempts (id, profile_id, track, quiz_key, title, score, total, duration_sec, completed_at)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
                """,
                params: [
                    .text(id), .text(profileId), .text(track.rawValue),
                    .text(quizKey), .text(title), .int(safeScore),
                    .int(safeTotal), .int(safeDuration), .text(nowIso)
                ]
            )

            let xpDelta = 50
            let minsDelta = max(1, Int((Double(safeDuration) / 60.0).rounded()))
            _ = try recordStudyActivityTx(profileId: profileId, xpDelta: xpDelta, reviewsDelta: safeTotal, minutesDelta: minsDelta, now: now)
            _ = try insertStudyHistoryTx(
                profileId: profileId,
                track: track,
                title: title,
                subtitle: "Score \(safeScore)/\(safeTotal) (\(pct)%)",
                kind: .test,
                correct: pct >= 60,
                xpDelta: xpDelta,
                now: now
            )

            return QuizAttempt(
                id: id,
                track: track,
                quizKey: quizKey,
                title: title,
                score: safeScore,
                total: safeTotal,
                pct: pct,
                durationSec: safeDuration,
                completedAt: nowIso
            )
        }
    }

    // MARK: - Writing Practice & Listening Progress

    @discardableResult
    public func recordWritingPractice(
        profileId: String,
        track: TrackKey,
        charKey: String,
        strokeCount: Int = 1,
        label: String? = nil,
        now: Date = Date()
    ) throws -> (firstTime: Bool, xpDelta: Int) {
        let cleanKey = charKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanKey.isEmpty else {
            throw SQLiteDatabaseError.validation("charKey is required.")
        }

        return try inTransaction {
            _ = try requireProfile(profileId)
            let existing = try queryOne(
                "SELECT stroke_count FROM practiced_chars WHERE profile_id = ? AND char_key = ?",
                params: [.text(profileId), .text(cleanKey)]
            )
            let firstTime = existing == nil
            let nextStrokes = max(existing?.int("stroke_count") ?? 0, max(0, strokeCount))
            let nowIso = SRSEngine.formatISO8601(now)

            try runUpdate(
                """
                INSERT INTO practiced_chars (profile_id, track, char_key, stroke_count, practiced_at)
                VALUES (?, ?, ?, ?, ?)
                ON CONFLICT(profile_id, char_key) DO UPDATE SET
                    stroke_count = MAX(practiced_chars.stroke_count, excluded.stroke_count),
                    practiced_at = excluded.practiced_at
                """,
                params: [.text(profileId), .text(track.rawValue), .text(cleanKey), .int(nextStrokes), .text(nowIso)]
            )

            var xpDelta = 0
            if firstTime {
                xpDelta = 15
                _ = try recordStudyActivityTx(profileId: profileId, xpDelta: xpDelta, reviewsDelta: 0, minutesDelta: 2, now: now)
                _ = try insertStudyHistoryTx(
                    profileId: profileId,
                    track: track,
                    title: (label ?? cleanKey).trimmingCharacters(in: .whitespacesAndNewlines),
                    subtitle: "Writing practice (\(max(1, nextStrokes)) strokes)",
                    kind: .writing,
                    xpDelta: xpDelta,
                    now: now
                )
            }
            return (firstTime, xpDelta)
        }
    }

    @discardableResult
    public func recordListeningProgress(
        profileId: String,
        track: TrackKey,
        episodeId: String,
        comprehensionPassed: Bool? = nil,
        selectedAnswer: Int? = nil,
        shadowScore: Int? = nil,
        title: String? = nil,
        now: Date = Date()
    ) throws -> (progress: ListeningProgress, xpDelta: Int) {
        let cleanEpisode = episodeId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanEpisode.isEmpty else {
            throw SQLiteDatabaseError.validation("episodeId is required.")
        }

        return try inTransaction {
            _ = try requireProfile(profileId)
            let existing = try queryOne(
                "SELECT * FROM listening_progress WHERE profile_id = ? AND episode_id = ?",
                params: [.text(profileId), .text(cleanEpisode)]
            )
            let prevPassed = existing?.bool("comprehension_passed") ?? false
            let prevShadow = existing?.int("best_shadow_score") ?? 0
            let prevAttempts = existing?.int("attempts_count") ?? 0

            let finalPassed = prevPassed || (comprehensionPassed ?? false)
            let finalAnswer = selectedAnswer ?? existing?.optionalInt("selected_answer")
            let incomingShadow = shadowScore.map { min(100, max(0, $0)) }
            let bestShadow = max(prevShadow, incomingShadow ?? 0)
            let attemptsCount = prevAttempts + 1
            let nowIso = SRSEngine.formatISO8601(now)

            try runUpdate(
                """
                INSERT INTO listening_progress (
                    profile_id, track, episode_id, comprehension_passed, selected_answer,
                    best_shadow_score, attempts_count, updated_at
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT(profile_id, episode_id) DO UPDATE SET
                    comprehension_passed = MAX(listening_progress.comprehension_passed, excluded.comprehension_passed),
                    selected_answer = COALESCE(excluded.selected_answer, listening_progress.selected_answer),
                    best_shadow_score = MAX(listening_progress.best_shadow_score, excluded.best_shadow_score),
                    attempts_count = listening_progress.attempts_count + 1,
                    updated_at = excluded.updated_at
                """,
                params: [
                    .text(profileId), .text(track.rawValue), .text(cleanEpisode),
                    .bool(finalPassed), .optionalInt(finalAnswer),
                    .int(bestShadow), .int(attemptsCount), .text(nowIso)
                ]
            )

            var xpDelta = 0
            if !prevPassed && finalPassed { xpDelta += 20 }
            if let s = incomingShadow, prevShadow == 0 && s > 0 { xpDelta += 15 }

            if xpDelta > 0 {
                _ = try recordStudyActivityTx(profileId: profileId, xpDelta: xpDelta, reviewsDelta: 0, minutesDelta: 2, now: now)
                _ = try insertStudyHistoryTx(
                    profileId: profileId,
                    track: track,
                    title: "Listening · \((title ?? cleanEpisode).trimmingCharacters(in: .whitespacesAndNewlines))",
                    subtitle: incomingShadow != nil ? "Shadowing \(incomingShadow!)%" : "Comprehension passed",
                    kind: .listening,
                    correct: true,
                    xpDelta: xpDelta,
                    now: now
                )
            }

            let progress = ListeningProgress(
                track: track,
                episodeId: cleanEpisode,
                comprehensionPassed: finalPassed,
                selectedAnswer: finalAnswer,
                bestShadowScore: bestShadow,
                attemptsCount: attemptsCount,
                updatedAt: nowIso
            )
            return (progress, xpDelta)
        }
    }

    // MARK: - Daily Check-ins, Study History, XP

    @discardableResult
    public func toggleDailyCheckin(profileId: String, dateIso: String? = nil, now: Date = Date()) throws -> Bool {
        let todayIso = Self.todayDateISO(now: now)
        let targetDate = (dateIso?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 } ?? todayIso

        return try inTransaction {
            let profile = try requireProfile(profileId)
            let existing = try queryOne(
                "SELECT date_iso FROM daily_checkins WHERE profile_id = ? AND date_iso = ?",
                params: [.text(profileId), .text(targetDate)]
            )
            if existing != nil {
                try runUpdate(
                    "DELETE FROM daily_checkins WHERE profile_id = ? AND date_iso = ?",
                    params: [.text(profileId), .text(targetDate)]
                )
                return false
            } else {
                try runUpdate(
                    "INSERT INTO daily_checkins (profile_id, date_iso, completed_minutes, reviews_count) VALUES (?, ?, ?, ?)",
                    params: [.text(profileId), .text(targetDate), .int(profile.dailyGoalMinutes), .int(profile.reviewsCompletedToday)]
                )
                if targetDate == todayIso {
                    _ = try recordStudyActivityTx(
                        profileId: profileId,
                        xpDelta: 0,
                        reviewsDelta: 0,
                        minutesDelta: 0,
                        countsAsActivity: true,
                        now: now
                    )
                }
                return true
            }
        }
    }

    public func addStudyHistory(
        profileId: String,
        grammarId: String? = nil,
        track: TrackKey,
        title: String,
        subtitle: String,
        xp: Int,
        kind: StudyHistoryKind,
        now: Date = Date()
    ) throws {
        try inTransaction {
            _ = try requireProfile(profileId)
            _ = try insertStudyHistoryTx(
                profileId: profileId,
                grammarId: grammarId,
                track: track,
                title: title,
                subtitle: subtitle,
                kind: kind,
                xpDelta: xp,
                now: now
            )
            let todayIso = Self.todayDateISO(now: now)
            try runUpdate(
                """
                INSERT INTO daily_checkins (profile_id, date_iso, completed_minutes, reviews_count)
                VALUES (?, ?, 1, 0)
                ON CONFLICT(profile_id, date_iso) DO UPDATE SET
                    completed_minutes = completed_minutes + 1
                """,
                params: [.text(profileId), .text(todayIso)]
            )
            _ = try recordStudyActivityTx(
                profileId: profileId,
                xpDelta: 0,
                reviewsDelta: 0,
                minutesDelta: 0,
                countsAsActivity: true,
                now: now
            )
        }
    }

    @discardableResult
    public func addXP(profileId: String, amount: Int, now: Date = Date()) throws -> StreakUpdateResult {
        return try inTransaction {
            if amount <= 0 {
                let profile = try requireProfile(profileId)
                let todayIso = GamificationEngine.getLocalDateIso(now)
                let reconciled = GamificationEngine.reconcileStreakOnLaunch(
                    state: StreakStateInput(
                        streakDays: profile.streakDays,
                        longestStreak: max(profile.streakDays, profile.longestStreak ?? profile.streakDays),
                        xpToday: profile.xpToday ?? 0,
                        dailyXpGoal: profile.dailyXpGoal ?? GamificationEngine.defaultDailyXpGoal,
                        lastStreakDate: profile.lastStreakDate,
                        streakFreezes: profile.streakFreezes ?? GamificationEngine.defaultStreakFreezes
                    ),
                    todayIso: todayIso,
                    vacationMode: profile.vacationMode
                )
                return StreakUpdateResult(
                    nextState: reconciled,
                    streakExtendedToday: false,
                    freezeUsed: false,
                    dailyGoalJustReached: false
                )
            }
            let res = try recordStudyActivityTx(
                profileId: profileId,
                xpDelta: amount,
                reviewsDelta: 0,
                minutesDelta: 1,
                now: now
            )
            return res.streakUpdate
        }
    }

    @discardableResult
    public func reconcileStreakOnLaunch(profileId: String, now: Date = Date()) throws -> StreakSnapshot {
        return try inTransaction {
            let profile = try requireProfile(profileId)
            let todayIso = GamificationEngine.getLocalDateIso(now)
            let reconciled = GamificationEngine.reconcileStreakOnLaunch(
                state: StreakStateInput(
                    streakDays: profile.streakDays,
                    longestStreak: max(profile.streakDays, profile.longestStreak ?? profile.streakDays),
                    xpToday: profile.xpToday ?? 0,
                    dailyXpGoal: profile.dailyXpGoal ?? GamificationEngine.defaultDailyXpGoal,
                    lastStreakDate: profile.lastStreakDate,
                    streakFreezes: profile.streakFreezes ?? GamificationEngine.defaultStreakFreezes
                ),
                todayIso: todayIso,
                vacationMode: profile.vacationMode
            )

            let prevXpToday = profile.xpToday ?? 0
            let prevLongest = profile.longestStreak ?? profile.streakDays
            let prevFreezes = profile.streakFreezes ?? GamificationEngine.defaultStreakFreezes
            let changed = reconciled.streakDays != profile.streakDays
                || reconciled.xpToday != prevXpToday
                || reconciled.longestStreak != prevLongest
                || reconciled.streakFreezes != prevFreezes

            if changed {
                try runUpdate(
                    """
                    UPDATE profiles
                    SET streak_days = ?, longest_streak = ?, xp_today = ?, streak_freezes = ?, updated_at = ?
                    WHERE id = ?
                    """,
                    params: [
                        .int(reconciled.streakDays),
                        .int(reconciled.longestStreak),
                        .int(reconciled.xpToday),
                        .int(reconciled.streakFreezes),
                        .text(SRSEngine.formatISO8601(now)),
                        .text(profileId)
                    ]
                )
            }
            return reconciled
        }
    }

    @discardableResult
    public func completeStagePractice(
        profileId: String,
        stage: LessonStage,
        reward: StageRewardResult,
        exerciseSummary: [StageExerciseSummary] = [],
        now: Date = Date()
    ) throws -> (record: StageCompletionRecord?, streakUpdate: StreakUpdateResult, autoUnlockedLevel: String?) {
        return try inTransaction {
            let profile = try requireProfile(profileId)
            let nowIso = SRSEngine.formatISO8601(now)
            let todayIso = GamificationEngine.getLocalDateIso(now)

            var summaryByGrammar: [String: (correct: Int, wrong: Int)] = [:]
            if !exerciseSummary.isEmpty {
                for item in exerciseSummary {
                    var counts = summaryByGrammar[item.grammarId] ?? (correct: 0, wrong: 0)
                    if item.correct {
                        counts.correct += 1
                    } else {
                        counts.wrong += 1
                    }
                    summaryByGrammar[item.grammarId] = counts
                }
            } else if reward.passed {
                for gid in stage.grammarIds {
                    summaryByGrammar[gid] = (correct: 1, wrong: 0)
                }
            }
            for (gid, counts) in summaryByGrammar {
                guard let base = TracksData.grammarPoints.first(where: { $0.id == gid }) else { continue }
                let rating: SRSRating
                if counts.wrong == 0 && reward.stars == 3 {
                    rating = .easy
                } else if counts.correct >= counts.wrong {
                    rating = .good
                } else if counts.correct > 0 {
                    rating = .hard
                } else {
                    rating = .again
                }
                _ = try applyAndUpsertGrammarProgressTx(
                    profile: profile,
                    base: base,
                    rating: rating,
                    nowIso: nowIso
                )
            }

            var stages = profile.completedStages ?? [:]
            let prev = stages[stage.id]
            let record: StageCompletionRecord?
            let streakUpdate: StreakUpdateResult
            var autoUnlockedLevel: String? = nil

            if reward.passed {
                let updatedRecord = StageCompletionRecord(
                    stageId: stage.id,
                    track: stage.track,
                    level: TrackRoadmap.normalizeTrackLevel(stage.track, level: stage.level),
                    stars: max(prev?.stars ?? 0, min(3, max(1, reward.stars))),
                    bestAccuracy: max(prev?.bestAccuracy ?? 0, min(100, max(0, reward.accuracyPct))),
                    attempts: (prev?.attempts ?? 0) + 1,
                    xpEarned: (prev?.xpEarned ?? 0) + max(0, reward.totalXp),
                    completedAt: nowIso
                )
                stages[stage.id] = updatedRecord
                record = updatedRecord

                let stagesJSON = Self.encodeCompletedStagesJSON(stages)

                var nextLevels = TrackRoadmap.normalizeLevelMap(profile.currentLevelByTrack)
                let currentTrackLvl = TrackRoadmap.normalizeTrackLevel(stage.track, level: nextLevels[stage.track])
                let stageLvl = TrackRoadmap.normalizeTrackLevel(stage.track, level: stage.level)
                if stage.isBoss && stageLvl == currentTrackLvl,
                   let nextLvl = TrackRoadmap.getNextLevel(stage.track, currentLevel: currentTrackLvl) {
                    nextLevels[stage.track] = nextLvl
                    autoUnlockedLevel = nextLvl
                }
                let nextLevelsJSON = Self.encodeLevelsJSON(nextLevels)

                try runUpdate(
                    """
                    UPDATE profiles
                    SET completed_stages_json = ?, current_levels_json = ?, updated_at = ?
                    WHERE id = ?
                    """,
                    params: [
                        .text(stagesJSON),
                        .text(nextLevelsJSON),
                        .text(nowIso),
                        .text(profileId)
                    ]
                )

                let activityRes = try recordStudyActivityTx(
                    profileId: profileId,
                    xpDelta: reward.totalXp,
                    reviewsDelta: max(1, stage.grammarIds.count),
                    minutesDelta: stage.isBoss ? 5 : 3,
                    now: now
                )
                streakUpdate = activityRes.streakUpdate

                _ = try insertStudyHistoryTx(
                    profileId: profileId,
                    grammarId: stage.grammarIds.first,
                    track: stage.track,
                    title: stage.isBoss ? "\(stage.level) Boss Cleared" : stage.title,
                    subtitle: "\(reward.stars)★ · \(reward.accuracyPct)% accuracy · +\(reward.totalXp) XP",
                    kind: stage.isBoss ? .test : .srs,
                    correct: true,
                    xpDelta: reward.totalXp,
                    now: now
                )

                if let unlocked = autoUnlockedLevel {
                    try insertNotificationTx(
                        profileId: profileId,
                        sfSymbol: "trophy.fill",
                        iconStyle: .secondary,
                        title: "Unlocked \(unlocked)!",
                        body: "You cleared the \(stage.level) Boss Checkpoint and unlocked \(unlocked) lessons.",
                        targetRoute: .roadmap,
                        now: now
                    )
                }
            } else {
                record = prev
                let reconciled = GamificationEngine.reconcileStreakOnLaunch(
                    state: StreakStateInput(
                        streakDays: profile.streakDays,
                        longestStreak: max(profile.streakDays, profile.longestStreak ?? profile.streakDays),
                        xpToday: profile.xpToday ?? 0,
                        dailyXpGoal: profile.dailyXpGoal ?? GamificationEngine.defaultDailyXpGoal,
                        lastStreakDate: profile.lastStreakDate,
                        streakFreezes: profile.streakFreezes ?? GamificationEngine.defaultStreakFreezes
                    ),
                    todayIso: todayIso,
                    vacationMode: profile.vacationMode
                )
                streakUpdate = StreakUpdateResult(
                    nextState: reconciled,
                    streakExtendedToday: false,
                    freezeUsed: false,
                    dailyGoalJustReached: false
                )
            }

            return (record, streakUpdate, autoUnlockedLevel)
        }
    }

    public func incrementReviewsCompleted(profileId: String, now: Date = Date()) throws {
        try inTransaction {
            _ = try recordStudyActivityTx(
                profileId: profileId,
                xpDelta: 0,
                reviewsDelta: 1,
                minutesDelta: 1,
                now: now
            )
        }
    }

    // MARK: - Notifications

    public func markAllNotificationsRead(profileId: String) throws {
        _ = try runUpdate("UPDATE notifications SET unread = 0 WHERE profile_id = ?", params: [.text(profileId)])
    }

    public func markNotificationRead(profileId: String, id: String) throws {
        _ = try runUpdate("UPDATE notifications SET unread = 0 WHERE id = ? AND profile_id = ?", params: [.text(id), .text(profileId)])
    }

    public func dismissNotification(profileId: String, id: String) throws {
        _ = try runUpdate("DELETE FROM notifications WHERE id = ? AND profile_id = ?", params: [.text(id), .text(profileId)])
    }

    // MARK: - Chat Messages

    public func replaceChatMessages(profileId: String, defaultTrack: TrackKey, messages: [ChatMessage]) throws {
        try inTransaction {
            _ = try requireProfile(profileId)
            try runUpdate("DELETE FROM chat_messages WHERE profile_id = ?", params: [.text(profileId)])
            let now = Date()
            for (idx, msg) in messages.enumerated() where msg.id != "welcome" {
                let ts = msg.createdAt ?? SRSEngine.formatISO8601(now.addingTimeInterval(Double(idx) * 0.001))
                try runUpdate(
                    "INSERT OR IGNORE INTO chat_messages (id, profile_id, track, sender, display_sender, text, created_at) VALUES (?, ?, ?, ?, ?, ?, ?)",
                    params: [
                        .text(msg.id), .text(profileId), .text((msg.track ?? defaultTrack).rawValue),
                        .text(msg.isUser ? "user" : "ai"), .text(msg.sender), .text(msg.text), .text(ts)
                    ]
                )
            }
        }
    }

    public func clearChatMessages(profileId: String, track: TrackKey? = nil) throws {
        if let track = track {
            _ = try runUpdate(
                "DELETE FROM chat_messages WHERE profile_id = ? AND track = ?",
                params: [.text(profileId), .text(track.rawValue)]
            )
        } else {
            _ = try runUpdate("DELETE FROM chat_messages WHERE profile_id = ?", params: [.text(profileId)])
        }
    }

    // MARK: - Bootstrap Snapshot

    public func getBootstrap(
        profileId: String = "default",
        now: Date = Date(),
        studyHistoryLimit: Int? = 50
    ) throws -> DatabaseSnapshot {
        return try withLock {
            var profile = try requireProfile(profileId)
            let todayIso = GamificationEngine.getLocalDateIso(now)
            if profile.lastActiveDate != todayIso {
                profile.reviewsCompletedToday = 0
            }
            let reconciled = GamificationEngine.reconcileStreakOnLaunch(
                state: StreakStateInput(
                    streakDays: profile.streakDays,
                    longestStreak: max(profile.streakDays, profile.longestStreak ?? profile.streakDays),
                    xpToday: profile.xpToday ?? 0,
                    dailyXpGoal: profile.dailyXpGoal ?? GamificationEngine.defaultDailyXpGoal,
                    lastStreakDate: profile.lastStreakDate,
                    streakFreezes: profile.streakFreezes ?? GamificationEngine.defaultStreakFreezes
                ),
                todayIso: todayIso,
                vacationMode: profile.vacationMode
            )
            profile.streakDays = reconciled.streakDays
            profile.longestStreak = reconciled.longestStreak
            profile.xpToday = reconciled.xpToday
            profile.dailyXpGoal = reconciled.dailyXpGoal
            profile.streakFreezes = reconciled.streakFreezes
            let profiles = try listProfiles()

            let gpRows = try queryRows("SELECT * FROM grammar_progress WHERE profile_id = ?", params: [.text(profileId)])
            var grammarProgress: [String: GrammarProgressEntry] = [:]
            for r in gpRows {
                grammarProgress[r.string("grammar_id")] = GrammarProgressEntry(
                    srsStageNum: r.int("srs_stage_num", fallback: 1),
                    srsStage: r.string("srs_stage", fallback: "SRS Stage 1"),
                    score: r.int("score"),
                    status: r.string("status") == "mastered" ? .mastered : .pending,
                    reviewsCount: r.int("reviews_count"),
                    correctCount: r.int("correct_count"),
                    lastReviewedAt: r.string("last_reviewed_at"),
                    dueAt: r.string("due_at"),
                    nextDueLabel: r.string("next_due_label", fallback: "2d")
                )
            }

            var dueGrammarIds: [String] = []
            for g in TracksData.grammarPoints {
                if let entry = grammarProgress[g.id] {
                    if SRSEngine.isItemDue(dueAt: entry.dueAt, now: now, vacationMode: profile.vacationMode) {
                        dueGrammarIds.append(g.id)
                    }
                } else if !profile.vacationMode && !profile.isFreshStart && g.status == .pending {
                    dueGrammarIds.append(g.id)
                }
            }

            let savedGrammarIds = try listSavedGrammarIds(profileId)

            let fcRows = try queryRows(
                "SELECT * FROM custom_flashcards WHERE profile_id = ? ORDER BY created_at DESC",
                params: [.text(profileId)]
            )
            let customFlashcards = fcRows.map { mapFlashcard($0) }

            let newsRows = try queryRows(
                "SELECT * FROM custom_news WHERE profile_id = ? ORDER BY created_at DESC",
                params: [.text(profileId)]
            )
            let customNews: [NewsArticle] = newsRows.map { r in
                let track = TrackKey(rawValue: r.string("track")) ?? .jlpt
                let titleSegs = Self.decodeJSON(r.string("title_segments_json"), fallback: [NewsSegment(text: r.string("title"))])
                let paras = Self.decodeJSON(r.string("paragraphs_json"), fallback: [[NewsSegment]]())
                let gids = Self.decodeJSON(r.string("grammar_ids_json"), fallback: [String]())
                return NewsArticle(
                    id: r.string("id"),
                    track: track,
                    lang: r.string("lang", fallback: TracksData.trackMeta[track]?.langCode ?? "ja-JP"),
                    level: r.optionalString("level").flatMap { $0.isEmpty ? nil : $0 },
                    badge: r.string("badge", fallback: "AI Read"),
                    date: r.string("date_label", fallback: "Just now"),
                    readTime: r.string("read_time", fallback: "2 min"),
                    titleSegments: titleSegs.isEmpty ? [NewsSegment(text: r.string("title"))] : titleSegs,
                    paragraphs: paras,
                    translation: r.string("translation"),
                    speech: r.string("speech"),
                    grammarIds: gids,
                    isCustom: true
                )
            }

            let readNewsIds = try listReadNewsIds(profileId)

            let quizRows = try queryRows(
                "SELECT * FROM custom_quizzes WHERE profile_id = ? ORDER BY created_at DESC",
                params: [.text(profileId)]
            )
            var customQuizSets: [CustomQuizSet] = []
            var customQuizzes: [TrackKey: [QuizQuestion]] = [:]
            for r in quizRows {
                let track = TrackKey(rawValue: r.string("track")) ?? .jlpt
                let questions = Self.decodeJSON(r.string("questions_json"), fallback: [QuizQuestion]())
                let qSet = CustomQuizSet(
                    id: r.string("id"),
                    track: track,
                    title: r.string("title"),
                    questions: questions,
                    createdAt: r.string("created_at")
                )
                customQuizSets.append(qSet)
                let prev = customQuizzes[track] ?? []
                customQuizzes[track] = Array((prev + questions).prefix(12))
            }

            let attemptRows = try queryRows(
                "SELECT * FROM quiz_attempts WHERE profile_id = ? ORDER BY completed_at DESC",
                params: [.text(profileId)]
            )
            var quizAttempts: [QuizAttempt] = []
            var quizBestScores: [String: QuizBestScore] = [:]
            for r in attemptRows {
                let score = r.int("score")
                let total = max(1, r.int("total", fallback: 1))
                let pct = Int(((Double(score) / Double(total)) * 100.0).rounded())
                let track = TrackKey(rawValue: r.string("track")) ?? .jlpt
                let quizKey = r.string("quiz_key")
                let compoundKey = "\(track.rawValue):\(quizKey)"
                quizAttempts.append(
                    QuizAttempt(
                        id: r.string("id"),
                        track: track,
                        quizKey: quizKey,
                        title: r.string("title"),
                        score: score,
                        total: total,
                        pct: pct,
                        durationSec: r.int("duration_sec"),
                        completedAt: r.string("completed_at")
                    )
                )
                if var existing = quizBestScores[compoundKey] {
                    existing.attempts += 1
                    if pct > existing.bestPct {
                        existing.bestPct = pct
                        existing.bestScore = score
                        existing.total = total
                    }
                    quizBestScores[compoundKey] = existing
                } else {
                    quizBestScores[compoundKey] = QuizBestScore(bestPct: pct, bestScore: score, total: total, attempts: 1)
                }
            }

            let charRows = try queryRows(
                "SELECT * FROM practiced_chars WHERE profile_id = ? ORDER BY practiced_at DESC",
                params: [.text(profileId)]
            )
            let practicedCharDetails: [PracticedCharEntry] = charRows.map { r in
                PracticedCharEntry(
                    track: TrackKey(rawValue: r.string("track")) ?? .jlpt,
                    charKey: r.string("char_key"),
                    strokeCount: r.int("stroke_count", fallback: 1),
                    practicedAt: r.string("practiced_at")
                )
            }
            let practicedChars = practicedCharDetails.map(\.charKey)

            let listenRows = try queryRows(
                "SELECT * FROM listening_progress WHERE profile_id = ? ORDER BY updated_at DESC",
                params: [.text(profileId)]
            )
            let listeningProgress: [ListeningProgress] = listenRows.map { r in
                ListeningProgress(
                    track: TrackKey(rawValue: r.string("track")) ?? .jlpt,
                    episodeId: r.string("episode_id"),
                    comprehensionPassed: r.bool("comprehension_passed"),
                    selectedAnswer: r.optionalInt("selected_answer"),
                    bestShadowScore: r.int("best_shadow_score"),
                    attemptsCount: r.int("attempts_count", fallback: 1),
                    updatedAt: r.string("updated_at")
                )
            }

            let histSQL = studyHistoryLimit.map {
                "SELECT * FROM study_history WHERE profile_id = ? ORDER BY timestamp DESC LIMIT \(max(0, $0))"
            } ?? "SELECT * FROM study_history WHERE profile_id = ? ORDER BY timestamp DESC"
            let histRows = try queryRows(histSQL, params: [.text(profileId)])
            let studyHistory: [StudyHistoryEntry] = histRows.map { r in
                let ts = r.string("timestamp")
                let label = ts.prefix(10) == todayIso ? "Today" : r.string("date_label", fallback: "Today")
                return StudyHistoryEntry(
                    id: r.string("id"),
                    grammarId: r.optionalString("grammar_id"),
                    track: TrackKey(rawValue: r.string("track")) ?? .jlpt,
                    title: r.string("title"),
                    subtitle: r.string("subtitle"),
                    dateLabel: label,
                    xp: r.int("xp_delta"),
                    kind: StudyHistoryKind(rawValue: r.string("kind")) ?? .srs,
                    rating: r.optionalString("rating").flatMap { SRSRating(rawValue: $0) },
                    correct: r.optionalInt("correct").map { $0 != 0 },
                    timestamp: ts
                )
            }

            let checkinRows = try queryRows(
                "SELECT * FROM daily_checkins WHERE profile_id = ? ORDER BY date_iso DESC",
                params: [.text(profileId)]
            )
            let dailyCheckins = checkinRows.map { r in
                DailyCheckin(
                    dateIso: r.string("date_iso"),
                    completedMinutes: r.int("completed_minutes"),
                    reviewsCount: r.int("reviews_count")
                )
            }
            let checkinDates = Set(dailyCheckins.map(\.dateIso))
            let week = Self.currentWeekDates(now: now)
            let weeklyCheckins = week.dates.map { checkinDates.contains($0) }

            let notifRows = try queryRows(
                "SELECT * FROM notifications WHERE profile_id = ? ORDER BY created_at DESC",
                params: [.text(profileId)]
            )
            let notifications = notifRows.map { r in
                NotificationItem(
                    id: r.string("id"),
                    section: NotificationSection(rawValue: r.string("section")) ?? .today,
                    sfSymbol: r.string("sf_symbol", fallback: "bell.fill"),
                    iconStyle: NotificationIconStyle(rawValue: r.string("icon_style")) ?? .primarySoft,
                    title: r.string("title"),
                    body: r.string("body"),
                    time: r.string("time_label", fallback: "Just now"),
                    unread: r.bool("unread"),
                    targetRoute: RouteId(rawValue: r.string("target_route")),
                    targetGrammarId: r.optionalString("target_grammar_id"),
                    createdAt: r.string("created_at")
                )
            }

            let chatRows = try queryRows(
                "SELECT * FROM chat_messages WHERE profile_id = ? ORDER BY created_at ASC",
                params: [.text(profileId)]
            )
            let chatMessages = chatRows.map { r in
                ChatMessage(
                    id: r.string("id"),
                    sender: r.string("display_sender", fallback: "Bunpro AI"),
                    text: r.string("text"),
                    isUser: r.string("sender") == "user",
                    track: TrackKey(rawValue: r.string("track")),
                    createdAt: r.string("created_at")
                )
            }

            return DatabaseSnapshot(
                profile: profile,
                profiles: profiles,
                grammarProgress: grammarProgress,
                dueGrammarIds: dueGrammarIds,
                savedGrammarIds: savedGrammarIds,
                customFlashcards: customFlashcards,
                customNews: customNews,
                readNewsIds: readNewsIds,
                customQuizzes: customQuizzes,
                customQuizSets: customQuizSets,
                quizAttempts: quizAttempts,
                quizBestScores: quizBestScores,
                practicedChars: practicedChars,
                practicedCharDetails: practicedCharDetails,
                listeningProgress: listeningProgress,
                studyHistory: studyHistory,
                dailyCheckins: dailyCheckins,
                weeklyCheckins: weeklyCheckins,
                todayIndex: week.todayIndex,
                notifications: notifications,
                chatMessages: chatMessages
            )
        }
    }

    // MARK: - Export, Import & Reset

    public func exportBackup(profileId: String = "default") throws -> ProgressBackupPayload {
        let snap = try getBootstrap(profileId: profileId, studyHistoryLimit: nil)
        let p = snap.profile
        return ProgressBackupPayload(
            version: 2,
            exportedAt: SRSEngine.formatISO8601(Date()),
            learnerName: p.learnerName,
            activeTrack: p.activeTrack,
            currentLevelByTrack: TrackRoadmap.normalizeLevelMap(p.currentLevelByTrack),
            xpEarned: p.xpEarned,
            reviewsCompletedToday: p.reviewsCompletedToday,
            srsMultiplier: p.srsMultiplier,
            dailyGoalMinutes: p.dailyGoalMinutes,
            savedGrammarIds: snap.savedGrammarIds,
            grammarProgress: snap.grammarProgress,
            customFlashcards: snap.customFlashcards,
            customNews: snap.customNews,
            customQuizzes: snap.customQuizzes,
            customQuizSets: snap.customQuizSets,
            readNewsIds: snap.readNewsIds,
            quizAttempts: snap.quizAttempts,
            listeningProgress: snap.listeningProgress,
            practicedChars: snap.practicedChars,
            practicedCharDetails: snap.practicedCharDetails,
            studyHistory: snap.studyHistory,
            dailyCheckins: snap.dailyCheckins,
            weeklyCheckins: snap.weeklyCheckins,
            notifications: snap.notifications,
            chatMessages: snap.chatMessages,
            streakDays: p.streakDays,
            isFreshStart: p.isFreshStart,
            darkMode: p.darkMode,
            voicePreset: p.voicePreset,
            vacationMode: p.vacationMode,
            hapticsEnabled: p.hapticsEnabled,
            translationLang: p.translationLang,
            furiganaOn: p.furiganaOn,
            completedStages: p.completedStages ?? [:],
            xpToday: p.xpToday ?? 0,
            dailyXpGoal: p.dailyXpGoal ?? GamificationEngine.defaultDailyXpGoal,
            lastStreakDate: p.lastStreakDate,
            longestStreak: max(p.streakDays, p.longestStreak ?? p.streakDays),
            streakFreezes: p.streakFreezes ?? GamificationEngine.defaultStreakFreezes,
            profile: p
        )
    }

    @discardableResult
    public func importBackup(profileId: String = "default", payload: ProgressBackupPayload) throws -> DatabaseSnapshot {
        let now = Date()
        let nowIso = SRSEngine.formatISO8601(now)
        let todayIso = Self.todayDateISO(now: now)

        try inTransaction {
            let existingProfile = try requireProfile(profileId)
            let tables = [
                "grammar_progress", "saved_grammar", "custom_flashcards", "custom_news",
                "news_reads", "custom_quizzes", "quiz_attempts", "practiced_chars",
                "listening_progress", "study_history", "daily_checkins", "notifications", "chat_messages"
            ]
            for table in tables {
                try runUpdate("DELETE FROM \(table) WHERE profile_id = ?", params: [.text(profileId)])
            }

            let cleanName = payload.learnerName.trimmingCharacters(in: .whitespacesAndNewlines)
            let finalName = cleanName.isEmpty ? existingProfile.learnerName : cleanName
            let p = payload.profile
            let importedLevels = TrackRoadmap.normalizeLevelMap(
                payload.currentLevelByTrack ?? p?.currentLevelByTrack ?? existingProfile.currentLevelByTrack
            )
            let importedLevelsJSON = Self.encodeLevelsJSON(importedLevels)

            let importedStages = payload.completedStages ?? p?.completedStages ?? [:]
            let importedStagesJSON = Self.encodeCompletedStagesJSON(importedStages)
            let importedXpToday = max(0, payload.xpToday ?? p?.xpToday ?? 0)
            let importedDailyXpGoal = min(
                500,
                max(10, payload.dailyXpGoal ?? p?.dailyXpGoal ?? GamificationEngine.defaultDailyXpGoal)
            )
            let importedLastStreakDate = payload.lastStreakDate ?? p?.lastStreakDate
            let importedStreakDays = max(0, payload.streakDays)
            let importedLongestStreak = max(
                importedStreakDays,
                max(0, payload.longestStreak ?? p?.longestStreak ?? importedStreakDays)
            )
            let importedStreakFreezes = min(
                10,
                max(0, payload.streakFreezes ?? p?.streakFreezes ?? GamificationEngine.defaultStreakFreezes)
            )

            try runUpdate(
                """
                UPDATE profiles SET
                    learner_name = ?, active_track = ?, current_levels_json = ?, dark_mode = ?, voice_preset = ?,
                    srs_multiplier = ?, vacation_mode = ?, haptics_enabled = ?,
                    translation_lang = ?, furigana_on = ?, daily_goal_minutes = ?,
                    xp_earned = ?, streak_days = ?, reviews_completed_today = ?,
                    last_active_date = ?, is_fresh_start = ?,
                    completed_stages_json = ?, xp_today = ?, daily_xp_goal = ?,
                    last_streak_date = ?, longest_streak = ?, streak_freezes = ?,
                    updated_at = ?
                WHERE id = ?
                """,
                params: [
                    .text(finalName),
                    .text(payload.activeTrack.rawValue),
                    .text(importedLevelsJSON),
                    .bool(payload.darkMode ?? p?.darkMode ?? existingProfile.darkMode),
                    .text((payload.voicePreset ?? p?.voicePreset ?? existingProfile.voicePreset).rawValue),
                    .text(payload.srsMultiplier.rawValue),
                    .bool(payload.vacationMode ?? p?.vacationMode ?? existingProfile.vacationMode),
                    .bool(payload.hapticsEnabled ?? p?.hapticsEnabled ?? existingProfile.hapticsEnabled),
                    .text((payload.translationLang ?? p?.translationLang ?? existingProfile.translationLang).rawValue),
                    .bool(payload.furiganaOn ?? p?.furiganaOn ?? existingProfile.furiganaOn),
                    .int(max(5, payload.dailyGoalMinutes)),
                    .int(max(0, payload.xpEarned)),
                    .int(importedStreakDays),
                    .int(max(0, payload.reviewsCompletedToday)),
                    .text(p?.lastActiveDate ?? todayIso),
                    .bool(payload.isFreshStart ?? p?.isFreshStart ?? false),
                    .text(importedStagesJSON),
                    .int(importedXpToday),
                    .int(importedDailyXpGoal),
                    .optionalText(importedLastStreakDate),
                    .int(importedLongestStreak),
                    .int(importedStreakFreezes),
                    .text(nowIso),
                    .text(profileId)
                ]
            )

            for (gid, gp) in payload.grammarProgress {
                let resolvedDue = Self.resolvedGrammarDueAt(gp, multiplier: payload.srsMultiplier)
                try runUpdate(
                    """
                    INSERT OR IGNORE INTO grammar_progress (
                        profile_id, grammar_id, srs_stage_num, srs_stage, score, status,
                        reviews_count, correct_count, last_reviewed_at, due_at, next_due_label
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                    params: [
                        .text(profileId), .text(gid), .int(gp.srsStageNum), .text(gp.srsStage),
                        .int(gp.score), .text(gp.status.rawValue), .int(gp.reviewsCount),
                        .int(gp.correctCount), .text(gp.lastReviewedAt),
                        .text(resolvedDue), .text(gp.nextDueLabel)
                    ]
                )
            }

            for gid in payload.savedGrammarIds {
                try runUpdate(
                    "INSERT OR IGNORE INTO saved_grammar (profile_id, grammar_id, created_at) VALUES (?, ?, ?)",
                    params: [.text(profileId), .text(gid), .text(nowIso)]
                )
            }

            for fc in payload.customFlashcards {
                try insertFlashcardTx(profileId: profileId, card: fc, createdAt: nowIso)
            }

            for article in payload.customNews {
                try insertNewsTx(profileId: profileId, article: article, createdAt: nowIso)
            }

            for aid in payload.readNewsIds {
                try runUpdate(
                    "INSERT OR IGNORE INTO news_reads (profile_id, article_id, xp_awarded, read_at) VALUES (?, ?, 15, ?)",
                    params: [.text(profileId), .text(aid), .text(nowIso)]
                )
            }

            var importedQuestionKeys = Set<String>()
            if let sets = payload.customQuizSets {
                for s in sets {
                    for q in s.questions {
                        importedQuestionKeys.insert("\(s.track.rawValue)\u{1f}\(q.cat)\u{1f}\(q.prompt)\u{1f}\(q.answer)\u{1f}\(q.options.joined(separator: "\u{1e}"))")
                    }
                    try runUpdate(
                        "INSERT OR IGNORE INTO custom_quizzes (id, profile_id, track, title, questions_json, created_at) VALUES (?, ?, ?, ?, ?, ?)",
                        params: [
                            .text(s.id), .text(profileId), .text(s.track.rawValue),
                            .text(s.title), .text(Self.encodeJSON(s.questions)), .text(s.createdAt)
                        ]
                    )
                }
            }
            for (track, questions) in payload.customQuizzes where !questions.isEmpty {
                let extra = questions.filter { q in
                    let key = "\(track.rawValue)\u{1f}\(q.cat)\u{1f}\(q.prompt)\u{1f}\(q.answer)\u{1f}\(q.options.joined(separator: "\u{1e}"))"
                    return importedQuestionKeys.insert(key).inserted
                }
                guard !extra.isEmpty else { continue }
                try runUpdate(
                    "INSERT OR IGNORE INTO custom_quizzes (id, profile_id, track, title, questions_json, created_at) VALUES (?, ?, ?, ?, ?, ?)",
                    params: [
                        .text(Self.generateId("custom-quiz")), .text(profileId), .text(track.rawValue),
                        .text("\(track.rawValue.uppercased()) Custom Quiz"), .text(Self.encodeJSON(extra)), .text(nowIso)
                    ]
                )
            }

            for qa in payload.quizAttempts {
                try runUpdate(
                    "INSERT OR IGNORE INTO quiz_attempts (id, profile_id, track, quiz_key, title, score, total, duration_sec, completed_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)",
                    params: [
                        .text(qa.id), .text(profileId), .text(qa.track.rawValue),
                        .text(qa.quizKey), .text(qa.title), .int(qa.score),
                        .int(max(1, qa.total)), .int(qa.durationSec), .text(qa.completedAt)
                    ]
                )
            }

            for pc in payload.practicedCharDetails {
                try runUpdate(
                    "INSERT OR IGNORE INTO practiced_chars (profile_id, track, char_key, stroke_count, practiced_at) VALUES (?, ?, ?, ?, ?)",
                    params: [.text(profileId), .text(pc.track.rawValue), .text(pc.charKey), .int(max(1, pc.strokeCount)), .text(pc.practicedAt)]
                )
            }
            for ck in payload.practicedChars {
                let prefix = String(ck.split(separator: ":").first ?? "")
                let track = TrackKey(rawValue: prefix) ?? payload.activeTrack
                try runUpdate(
                    "INSERT OR IGNORE INTO practiced_chars (profile_id, track, char_key, stroke_count, practiced_at) VALUES (?, ?, ?, 1, ?)",
                    params: [.text(profileId), .text(track.rawValue), .text(ck), .text(nowIso)]
                )
            }

            for lp in payload.listeningProgress {
                let canonicalEpId = Self.canonicalListeningEpisodeId(track: lp.track, episodeId: lp.episodeId)
                try upsertMergedListeningProgress(
                    profileId: profileId,
                    trackRaw: lp.track.rawValue,
                    episodeId: canonicalEpId,
                    comprehensionPassed: lp.comprehensionPassed,
                    selectedAnswer: lp.selectedAnswer,
                    bestShadowScore: lp.bestShadowScore,
                    attemptsCount: lp.attemptsCount,
                    updatedAt: lp.updatedAt
                )
            }

            for (idx, sh) in payload.studyHistory.enumerated() {
                let ts = sh.timestamp ?? SRSEngine.formatISO8601(now.addingTimeInterval(Double(-idx * 60)))
                try runUpdate(
                    """
                    INSERT OR IGNORE INTO study_history (
                        id, profile_id, grammar_id, track, title, subtitle, date_label,
                        kind, rating, correct, xp_delta, timestamp
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                    params: [
                        .text(sh.id), .text(profileId), .optionalText(sh.grammarId), .text(sh.track.rawValue),
                        .text(sh.title), .text(sh.subtitle), .text(sh.dateLabel), .text(sh.kind.rawValue),
                        .optionalText(sh.rating?.rawValue), .optionalInt(sh.correct.map { $0 ? 1 : 0 }),
                        .int(sh.xp), .text(ts)
                    ]
                )
            }

            if !payload.dailyCheckins.isEmpty {
                for dc in payload.dailyCheckins {
                    try runUpdate(
                        "INSERT OR IGNORE INTO daily_checkins (profile_id, date_iso, completed_minutes, reviews_count) VALUES (?, ?, ?, ?)",
                        params: [.text(profileId), .text(dc.dateIso), .int(dc.completedMinutes), .int(dc.reviewsCount)]
                    )
                }
            } else if payload.weeklyCheckins.count == 7 {
                let week = Self.currentWeekDates(now: now)
                for (i, checked) in payload.weeklyCheckins.enumerated() where checked {
                    try runUpdate(
                        "INSERT OR IGNORE INTO daily_checkins (profile_id, date_iso, completed_minutes, reviews_count) VALUES (?, ?, ?, ?)",
                        params: [.text(profileId), .text(week.dates[i]), .int(payload.dailyGoalMinutes), .int(payload.reviewsCompletedToday)]
                    )
                }
            }

            for (idx, n) in payload.notifications.enumerated() {
                let created = n.createdAt ?? SRSEngine.formatISO8601(now.addingTimeInterval(Double(-idx * 60)))
                let route = n.targetRoute ?? TracksData.notificationTargets[n.id] ?? .review
                try runUpdate(
                    """
                    INSERT OR IGNORE INTO notifications (
                        id, profile_id, section, sf_symbol, icon_style, title, body,
                        time_label, unread, target_route, target_grammar_id, created_at
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                    params: [
                        .text(n.id), .text(profileId), .text(n.section.rawValue), .text(n.sfSymbol),
                        .text(n.iconStyle.rawValue), .text(n.title), .text(n.body), .text(n.time),
                        .bool(n.unread), .text(route.rawValue), .optionalText(n.targetGrammarId), .text(created)
                    ]
                )
            }

            for (idx, cm) in payload.chatMessages.enumerated() where cm.id != "welcome" {
                let ts = cm.createdAt ?? SRSEngine.formatISO8601(now.addingTimeInterval(Double(idx) * 0.001))
                try runUpdate(
                    "INSERT OR IGNORE INTO chat_messages (id, profile_id, track, sender, display_sender, text, created_at) VALUES (?, ?, ?, ?, ?, ?, ?)",
                    params: [
                        .text(cm.id), .text(profileId), .text((cm.track ?? payload.activeTrack).rawValue),
                        .text(cm.isUser ? "user" : "ai"), .text(cm.sender), .text(cm.text), .text(ts)
                    ]
                )
            }
        }

        return try getBootstrap(profileId: profileId)
    }

    @discardableResult
    public func resetProfile(_ profileId: String = "default") throws -> DatabaseSnapshot {
        let now = Date()
        let nowIso = SRSEngine.formatISO8601(now)
        let todayIso = Self.todayDateISO(now: now)
        let defaultLevelsJSON = Self.encodeLevelsJSON(TrackRoadmap.defaultLevelByTrack)

        try inTransaction {
            _ = try requireProfile(profileId)
            let tables = [
                "grammar_progress", "saved_grammar", "custom_flashcards", "custom_news",
                "news_reads", "custom_quizzes", "quiz_attempts", "practiced_chars",
                "listening_progress", "study_history", "daily_checkins", "notifications", "chat_messages"
            ]
            for table in tables {
                try runUpdate("DELETE FROM \(table) WHERE profile_id = ?", params: [.text(profileId)])
            }

            try runUpdate(
                """
                UPDATE profiles SET
                    learner_name = 'Kenji', active_track = 'jlpt', current_levels_json = ?, dark_mode = 0,
                    voice_preset = 'keiko', srs_multiplier = '1.0x', vacation_mode = 0,
                    haptics_enabled = 1, translation_lang = 'English', furigana_on = 1,
                    daily_goal_minutes = 20, xp_earned = 0, streak_days = 0,
                    reviews_completed_today = 0, last_active_date = ?, is_fresh_start = 1,
                    completed_stages_json = '{}', xp_today = 0, daily_xp_goal = 50,
                    last_streak_date = NULL, longest_streak = 0, streak_freezes = 2,
                    updated_at = ?
                WHERE id = ?
                """,
                params: [.text(defaultLevelsJSON), .text(todayIso), .text(nowIso), .text(profileId)]
            )
        }

        return try getBootstrap(profileId: profileId, now: now)
    }

    @discardableResult
    public func seedLocalSampleData(profileId: String = "default", now: Date = Date()) throws -> DatabaseSnapshot {
        let nowIso = SRSEngine.formatISO8601(now)
        let todayIso = Self.todayDateISO(now: now)
        let sampleLevelsJSON = Self.encodeLevelsJSON([
            .jlpt: "JLPT N3",
            .toeic: "TOEIC 750",
            .hsk: "HSK 4",
            .topik: "TOPIK II (3-4)",
        ])
        let sampleStages: [String: StageCompletionRecord] = [
            "stage-jlpt-n5-wa": StageCompletionRecord(
                stageId: "stage-jlpt-n5-wa",
                track: .jlpt,
                level: "JLPT N5",
                stars: 3,
                bestAccuracy: 100,
                attempts: 1,
                xpEarned: 67,
                completedAt: nowIso
            ),
            "stage-jlpt-n5-teiru": StageCompletionRecord(
                stageId: "stage-jlpt-n5-teiru",
                track: .jlpt,
                level: "JLPT N5",
                stars: 2,
                bestAccuracy: 80,
                attempts: 1,
                xpEarned: 54,
                completedAt: nowIso
            ),
        ]
        let sampleStagesJSON = Self.encodeCompletedStagesJSON(sampleStages)

        try inTransaction {
            _ = try requireProfile(profileId)
            let tables = [
                "grammar_progress", "saved_grammar", "custom_flashcards", "custom_news",
                "news_reads", "custom_quizzes", "quiz_attempts", "practiced_chars",
                "listening_progress", "study_history", "daily_checkins", "notifications", "chat_messages"
            ]
            for table in tables {
                try runUpdate("DELETE FROM \(table) WHERE profile_id = ?", params: [.text(profileId)])
            }

            try runUpdate(
                """
                UPDATE profiles SET
                    current_levels_json = ?, xp_earned = 240, streak_days = 7, reviews_completed_today = 12,
                    last_active_date = ?, is_fresh_start = 0,
                    completed_stages_json = ?, xp_today = 35, daily_xp_goal = 50,
                    last_streak_date = ?, longest_streak = 14, streak_freezes = 2,
                    updated_at = ?
                WHERE id = ?
                """,
                params: [
                    .text(sampleLevelsJSON), .text(todayIso),
                    .text(sampleStagesJSON), .text(todayIso),
                    .text(nowIso), .text(profileId)
                ]
            )

            let due14d = SRSEngine.formatISO8601(now.addingTimeInterval(14 * 86400))
            let due7d = SRSEngine.formatISO8601(now.addingTimeInterval(7 * 86400))
            let due2d = SRSEngine.formatISO8601(now.addingTimeInterval(2 * 86400))
            let due1d = SRSEngine.formatISO8601(now.addingTimeInterval(1 * 86400))
            let due12h = SRSEngine.formatISO8601(now.addingTimeInterval(12 * 3600))
            let duePast3h = SRSEngine.formatISO8601(now.addingTimeInterval(-3 * 3600))
            let duePast1h = SRSEngine.formatISO8601(now.addingTimeInterval(-3600))
            let duePast30m = SRSEngine.formatISO8601(now.addingTimeInterval(-1800))
            let reviewedYesterday = SRSEngine.formatISO8601(now.addingTimeInterval(-86400))

            for track in TrackKey.allCases {
                let items = TracksData.grammarPoints.filter { $0.track == track }
                for (idx, item) in items.enumerated() {
                    let entry: (stageNum: Int, stage: String, score: Int, status: GrammarStatus, reviews: Int, correct: Int, dueAt: String, label: String)
                    switch idx {
                    case 0:
                        entry = (7, "Master", 100, .mastered, 18, 17, due14d, "14d")
                    case 1:
                        entry = (6, "Master", 92, .mastered, 14, 13, due7d, "7d")
                    case 2:
                        entry = (4, "SRS Stage 4", 75, .pending, 8, 6, duePast3h, "Due now")
                    case 3:
                        entry = (3, "SRS Stage 3", 67, .pending, 6, 4, duePast1h, "Due now")
                    case 4:
                        entry = (2, "SRS Stage 2", 50, .pending, 4, 2, duePast30m, "Due now")
                    case 5:
                        entry = (5, "SRS Stage 5", 86, .pending, 10, 9, due2d, "2d")
                    case 6:
                        entry = (3, "SRS Stage 3", 70, .pending, 5, 4, due1d, "1d")
                    default:
                        entry = (2, "SRS Stage 2", 60, .pending, 3, 2, due12h, "12h")
                    }

                    try runUpdate(
                        """
                        INSERT INTO grammar_progress (
                            profile_id, grammar_id, srs_stage_num, srs_stage, score, status,
                            reviews_count, correct_count, last_reviewed_at, due_at, next_due_label
                        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                        """,
                        params: [
                            .text(profileId), .text(item.id), .int(entry.stageNum), .text(entry.stage),
                            .int(entry.score), .text(entry.status.rawValue), .int(entry.reviews),
                            .int(entry.correct), .text(reviewedYesterday), .text(entry.dueAt),
                            .text(entry.label)
                        ]
                    )
                }
            }

            let sampleSavedIds = Array(Set(TracksData.defaultSavedIds + [
                "toeic-inspite", "toeic-prior", "hsk-budan", "hsk-ba", "topik-ppunman", "topik-deokbune"
            ])).sorted()
            for gid in sampleSavedIds {
                try runUpdate(
                    "INSERT OR IGNORE INTO saved_grammar (profile_id, grammar_id, created_at) VALUES (?, ?, ?)",
                    params: [.text(profileId), .text(gid), .text(nowIso)]
                )
            }

            let sampleFlashcards: [FlashcardItem] = [
                FlashcardItem(
                    id: "sample-fc-jlpt",
                    track: .jlpt,
                    lang: "ja-JP",
                    stage: "JLPT N3 · Custom",
                    pattern: "～せいで",
                    pos: "Plain form / Noun の + せいで",
                    meaning: "Because of (negative result / blame)",
                    nuance: "Opposite of おかげで; attributes an undesirable outcome.",
                    jp: "寝坊したせいで、始発電車に乗り遅れた。",
                    en: "Because I overslept, I missed the first train.",
                    isCustom: true,
                    srsStageNum: 3,
                    reviewsCount: 4,
                    correctCount: 3,
                    lastReviewedAt: reviewedYesterday,
                    dueAt: duePast1h
                ),
                FlashcardItem(
                    id: "sample-fc-toeic",
                    track: .toeic,
                    lang: "en-US",
                    stage: "TOEIC 750 · Custom",
                    pattern: "Contingent on",
                    pos: "Adjective Phrase",
                    meaning: "Dependent on a specific condition",
                    nuance: "Common in TOEIC Part 6/7 contract approvals.",
                    jp: "The bonus is contingent on meeting Q4 sales targets.",
                    en: "The bonus depends on achieving the Q4 sales targets.",
                    isCustom: true,
                    srsStageNum: 4,
                    reviewsCount: 5,
                    correctCount: 4,
                    lastReviewedAt: reviewedYesterday,
                    dueAt: due1d
                ),
                FlashcardItem(
                    id: "sample-fc-hsk",
                    track: .hsk,
                    lang: "zh-CN",
                    stage: "HSK 4 · Custom",
                    pattern: "不管……都……",
                    pos: "Conjunction Pair",
                    meaning: "No matter what..., still...",
                    nuance: "Used with question words or A还是B.",
                    jp: "不管天气怎么样，我每天都去散步。",
                    en: "No matter what the weather is like, I go for a walk every day.",
                    isCustom: true,
                    srsStageNum: 3,
                    reviewsCount: 3,
                    correctCount: 2,
                    lastReviewedAt: reviewedYesterday,
                    dueAt: duePast30m
                ),
                FlashcardItem(
                    id: "sample-fc-topik",
                    track: .topik,
                    lang: "ko-KR",
                    stage: "TOPIK II · Custom",
                    pattern: "-(으)ㄹ 수밖에 없다",
                    pos: "Verb + -(으)ㄹ 수밖에 없다",
                    meaning: "Have no choice but to",
                    nuance: "Expresses inevitability when no other option remains.",
                    jp: "시간이 없어서 택시를 탈 수밖에 없었어요.",
                    en: "Because there was no time, I had no choice but to take a taxi.",
                    isCustom: true,
                    srsStageNum: 2,
                    reviewsCount: 2,
                    correctCount: 2,
                    lastReviewedAt: reviewedYesterday,
                    dueAt: due12h
                ),
            ]
            for card in sampleFlashcards {
                try insertFlashcardTx(profileId: profileId, card: card, createdAt: nowIso)
            }

            let sampleNewsReads = ["news-jlpt-1", "news-toeic-1", "news-hsk-1", "news-topik-1"]
            for aid in sampleNewsReads {
                try runUpdate(
                    "INSERT OR IGNORE INTO news_reads (profile_id, article_id, xp_awarded, read_at) VALUES (?, ?, 15, ?)",
                    params: [.text(profileId), .text(aid), .text(reviewedYesterday)]
                )
            }

            let sampleQuizzes: [(id: String, track: TrackKey, key: String, title: String, score: Int, total: Int, dur: Int)] = [
                ("sample-qa-jlpt", .jlpt, "daily", "JLPT N3 Daily Test", 3, 3, 52),
                ("sample-qa-toeic", .toeic, "daily", "TOEIC 750 Daily Test", 2, 2, 41),
                ("sample-qa-hsk", .hsk, "daily", "HSK 4 Daily Test", 2, 2, 38),
                ("sample-qa-topik", .topik, "daily", "TOPIK II Daily Test", 2, 2, 44),
            ]
            for q in sampleQuizzes {
                try runUpdate(
                    "INSERT OR IGNORE INTO quiz_attempts (id, profile_id, track, quiz_key, title, score, total, duration_sec, completed_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)",
                    params: [
                        .text(q.id), .text(profileId), .text(q.track.rawValue), .text(q.key),
                        .text(q.title), .int(q.score), .int(q.total), .int(q.dur), .text(reviewedYesterday)
                    ]
                )
            }

            let sampleChars: [(track: TrackKey, key: String, strokes: Int)] = [
                (.jlpt, "jlpt:鉄", 13), (.jlpt, "jlpt:駅", 14),
                (.toeic, "toeic:KPI", 7), (.toeic, "toeic:ROI", 6),
                (.hsk, "hsk:铁", 10), (.hsk, "hsk:站", 10),
                (.topik, "topik:한", 6), (.topik, "topik:글", 5),
            ]
            for ch in sampleChars {
                try runUpdate(
                    "INSERT OR IGNORE INTO practiced_chars (profile_id, track, char_key, stroke_count, practiced_at) VALUES (?, ?, ?, ?, ?)",
                    params: [.text(profileId), .text(ch.track.rawValue), .text(ch.key), .int(ch.strokes), .text(reviewedYesterday)]
                )
            }

            for track in TrackKey.allCases {
                if let firstEp = TracksData.listeningByTrack[track]?.first {
                    try runUpdate(
                        """
                        INSERT OR IGNORE INTO listening_progress (
                            profile_id, track, episode_id, comprehension_passed, selected_answer,
                            best_shadow_score, attempts_count, updated_at
                        ) VALUES (?, ?, ?, 1, 0, 92, 2, ?)
                        """,
                        params: [.text(profileId), .text(track.rawValue), .text(firstEp.id), .text(reviewedYesterday)]
                    )
                }
            }

            let sampleHistory: [(id: String, gid: String?, track: TrackKey, title: String, sub: String, kind: StudyHistoryKind, rating: SRSRating?, correct: Bool?, xp: Int, offsetSec: Double)] = [
                ("sample-h1", "jlpt-wake", .jlpt, "～わけにはいかない", "Master · Rated Good (14d)", .srs, .good, true, 15, -1800),
                ("sample-h2", "jlpt-zaru", .jlpt, "～ざるを得ない", "SRS Stage 4 · Rated Good (2d)", .srs, .good, true, 15, -3600),
                ("sample-h3", nil, .jlpt, "Daily News · 日本の鉄道とキャッシュレス化", "Article read", .news, nil, true, 15, -7200),
                ("sample-h4", nil, .jlpt, "JLPT N3 Daily Test", "Score 3/3 (100%)", .test, nil, true, 50, -86400),
                ("sample-h5", "toeic-inspite", .toeic, "In spite of + Noun", "SRS Stage 4 · Rated Good (2d)", .srs, .good, true, 15, -90000),
                ("sample-h6", "hsk-budan", .hsk, "不但……而且……", "Master · Rated Easy (7d)", .srs, .easy, true, 15, -93600),
                ("sample-h7", "topik-ppunman", .topik, "-(으)ㄹ 뿐만 아니라", "SRS Stage 5 · Rated Good (2d)", .srs, .good, true, 15, -97200),
                ("sample-h8", nil, .jlpt, "Listening · Station Conversation", "Shadowing 92%", .listening, nil, true, 20, -100800),
            ]
            for h in sampleHistory {
                let ts = SRSEngine.formatISO8601(now.addingTimeInterval(h.offsetSec))
                let dateLabel = Self.formatDateLabel(isoTimestamp: ts, todayIso: todayIso)
                try runUpdate(
                    """
                    INSERT OR IGNORE INTO study_history (
                        id, profile_id, grammar_id, track, title, subtitle, date_label,
                        kind, rating, correct, xp_delta, timestamp
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                    params: [
                        .text(h.id), .text(profileId), .optionalText(h.gid), .text(h.track.rawValue),
                        .text(h.title), .text(h.sub), .text(dateLabel), .text(h.kind.rawValue),
                        .optionalText(h.rating?.rawValue), .optionalInt(h.correct.map { $0 ? 1 : 0 }),
                        .int(h.xp), .text(ts)
                    ]
                )
            }

            let week = Self.currentWeekDates(now: now)
            for i in 0...week.todayIndex {
                try runUpdate(
                    "INSERT OR IGNORE INTO daily_checkins (profile_id, date_iso, completed_minutes, reviews_count) VALUES (?, ?, 20, 12)",
                    params: [.text(profileId), .text(week.dates[i])]
                )
            }

            let sampleNotifications: [(id: String, section: NotificationSection, sym: String, style: NotificationIconStyle, title: String, body: String, time: String, unread: Bool, route: RouteId, gid: String?, offsetSec: Double)] = [
                ("sample-n1", .today, "rectangle.stack.fill", .primarySoft, "3 JLPT N3 Reviews Ready", "Local sample reviews are ready in your SRS queue.", "Just now", true, .srsSession, nil, -60),
                ("sample-n2", .today, "flame.fill", .secondary, "7-Day Streak Milestone!", "You hit 7 consecutive days of local study. Keep going!", "2h ago", true, .profile, nil, -7200),
                ("sample-n3", .earlier, "trophy.fill", .tertiary, "Mastered ～わけにはいかない!", "You reached Master stage on JLPT N3 grammar.", "Yesterday", false, .grammarPoint, "jlpt-wake", -86400),
                ("sample-n4", .earlier, "newspaper.fill", .surface2, "New Graded News Ready", "3 graded reading articles per track are available offline.", "2d ago", false, .dailyNews, nil, -172800),
            ]
            for n in sampleNotifications {
                let created = SRSEngine.formatISO8601(now.addingTimeInterval(n.offsetSec))
                try runUpdate(
                    """
                    INSERT OR IGNORE INTO notifications (
                        id, profile_id, section, sf_symbol, icon_style, title, body,
                        time_label, unread, target_route, target_grammar_id, created_at
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                    params: [
                        .text(n.id), .text(profileId), .text(n.section.rawValue), .text(n.sym),
                        .text(n.style.rawValue), .text(n.title), .text(n.body), .text(n.time),
                        .bool(n.unread), .text(n.route.rawValue), .optionalText(n.gid), .text(created)
                    ]
                )
            }
        }

        return try getBootstrap(profileId: profileId, now: now)
    }
}
