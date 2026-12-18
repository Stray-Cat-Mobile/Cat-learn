// Port of server.ts sync endpoints (/api/health, /api/bootstrap, /api/import, /api/curriculum) and src/context/AppContext.tsx apiJson
// Evidence: apps/Cat-learn/server.ts, apps/Cat-learn/server/mongo.ts, apps/Cat-learn/src/context/AppContext.tsx

import Foundation

public struct BackendHealthResult: Decodable, Equatable, Sendable {
    public let ok: Bool
    public let status: String
    public let db: String?
    public let profileCount: Int?
    public let curriculumCount: Int?
    public let geminiConfigured: Bool?
    public let authRequired: Bool?
    public let errorMessage: String?

    enum CodingKeys: String, CodingKey {
        case ok, status, db, profileCount, curriculumCount, geminiConfigured, authRequired
        case errorMessage = "error"
    }

    public init(
        ok: Bool,
        status: String,
        db: String? = nil,
        profileCount: Int? = nil,
        curriculumCount: Int? = nil,
        geminiConfigured: Bool? = nil,
        authRequired: Bool? = nil,
        errorMessage: String? = nil
    ) {
        self.ok = ok
        self.status = status
        self.db = db
        self.profileCount = profileCount
        self.curriculumCount = curriculumCount
        self.geminiConfigured = geminiConfigured
        self.authRequired = authRequired
        self.errorMessage = errorMessage
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let rawOk = try c.decodeIfPresent(Bool.self, forKey: .ok)
        let rawStatus = try c.decodeIfPresent(String.self, forKey: .status)
        db = try c.decodeIfPresent(String.self, forKey: .db)
        profileCount = try c.decodeIfPresent(Int.self, forKey: .profileCount)
        curriculumCount = try c.decodeIfPresent(Int.self, forKey: .curriculumCount)
        geminiConfigured = try c.decodeIfPresent(Bool.self, forKey: .geminiConfigured)
        authRequired = try c.decodeIfPresent(Bool.self, forKey: .authRequired)
        errorMessage = try c.decodeIfPresent(String.self, forKey: .errorMessage)
        ok = rawOk ?? (rawStatus?.lowercased() == "ok" || (rawStatus == nil && db != nil))
        status = rawStatus ?? (ok ? "ok" : "error")
    }
}

public struct SyncPullResult: Equatable, Sendable {
    public let ok: Bool
    public let payload: ProgressBackupPayload?
    public let errorMessage: String?

    public init(ok: Bool, payload: ProgressBackupPayload? = nil, errorMessage: String? = nil) {
        self.ok = ok
        self.payload = payload
        self.errorMessage = errorMessage
    }
}

public struct SyncPushResult: Equatable, Sendable {
    public let ok: Bool
    public let importedBootstrap: ProgressBackupPayload?
    public let errorMessage: String?

    public init(ok: Bool, importedBootstrap: ProgressBackupPayload? = nil, errorMessage: String? = nil) {
        self.ok = ok
        self.importedBootstrap = importedBootstrap
        self.errorMessage = errorMessage
    }
}

public struct CurriculumFetchResult: Equatable, Sendable {
    public let ok: Bool
    public let bundle: CurriculumBundle?
    public let errorMessage: String?

    public init(ok: Bool, bundle: CurriculumBundle? = nil, errorMessage: String? = nil) {
        self.ok = ok
        self.bundle = bundle
        self.errorMessage = errorMessage
    }
}

public enum SyncService {

    private struct ImportEnvelope: Decodable {
        let imported: Bool?
        let bootstrap: ProgressBackupPayload?
        let error: String?
    }

    private struct ErrorEnvelope: Decodable {
        let error: String?
    }

    private static func normalizedProfileId(_ profileId: String) -> String {
        let trimmed = profileId.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "default" : trimmed
    }

    private static func applyAuthHeader(_ req: inout URLRequest, token: String) {
        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            req.setValue("Bearer \(trimmed)", forHTTPHeaderField: "Authorization")
        }
    }

    private static func httpErrorMessage(statusCode: Int, data: Data) -> String {
        if statusCode == 401 {
            return "Unauthorized — set API Auth Token in Settings."
        }
        if let env = try? JSONDecoder().decode(ErrorEnvelope.self, from: data),
           let err = env.error?.trimmingCharacters(in: .whitespacesAndNewlines),
           !err.isEmpty {
            return err
        }
        if statusCode == 503 {
            return "Service unavailable (HTTP 503)."
        }
        return "HTTP \(statusCode)"
    }

    public static func makeEndpointURL(serverURL: String, path: String) -> URL? {
        let trimmed = serverURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let normalized = trimmed.hasSuffix("/") ? String(trimmed.dropLast()) : trimmed
        guard let url = URL(string: normalized + path),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else {
            return nil
        }
        return url
    }

    // Port of GET /api/health (server.ts L59-62)
    public static func checkHealth(serverURL: String) async -> BackendHealthResult {
        let trimmed = serverURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return BackendHealthResult(ok: false, status: "unconfigured", errorMessage: "Server URL is not configured.")
        }
        guard let url = makeEndpointURL(serverURL: trimmed, path: "/api/health") else {
            return BackendHealthResult(ok: false, status: "invalid", errorMessage: "Invalid server URL.")
        }

        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.timeoutInterval = 6

        do {
            let (data, response) = try await URLSession.shared.data(for: req)
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                return BackendHealthResult(ok: false, status: "error", errorMessage: httpErrorMessage(statusCode: http.statusCode, data: data))
            }
            if let decoded = try? JSONDecoder().decode(BackendHealthResult.self, from: data) {
                return decoded
            }
            return BackendHealthResult(ok: false, status: "invalid", errorMessage: "Invalid JSON response from server.")
        } catch {
            return BackendHealthResult(ok: false, status: "offline", errorMessage: error.localizedDescription)
        }
    }

    // Port of GET /api/bootstrap (server.ts L64-74)
    public static func pullBootstrap(
        serverURL: String,
        profileId: String = "default",
        authToken: String = ""
    ) async -> SyncPullResult {
        guard let url = makeEndpointURL(serverURL: serverURL, path: "/api/bootstrap") else {
            return SyncPullResult(ok: false, errorMessage: "Server URL is not configured or invalid.")
        }

        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.timeoutInterval = 12
        req.setValue(normalizedProfileId(profileId), forHTTPHeaderField: "X-Profile-Id")
        applyAuthHeader(&req, token: authToken)

        do {
            let (data, response) = try await URLSession.shared.data(for: req)
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                return SyncPullResult(ok: false, errorMessage: httpErrorMessage(statusCode: http.statusCode, data: data))
            }
            guard let rawObj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
                  ProgressBackupPayload.hasRecognizedBackupField(rawObj) else {
                return SyncPullResult(ok: false, errorMessage: "Invalid JSON response from sync server.")
            }
            let decoded = try JSONDecoder().decode(ProgressBackupPayload.self, from: data)
            return SyncPullResult(ok: true, payload: decoded)
        } catch {
            return SyncPullResult(ok: false, errorMessage: error.localizedDescription)
        }
    }

    // Port of POST /api/import (server.ts L76-90)
    public static func pushBackup(
        serverURL: String,
        profileId: String = "default",
        payload: ProgressBackupPayload,
        authToken: String = "",
        replace: Bool = false,
        baseUpdatedAt: String? = nil
    ) async -> SyncPushResult {
        guard let url = makeEndpointURL(serverURL: serverURL, path: "/api/import") else {
            return SyncPushResult(ok: false, errorMessage: "Server URL is not configured or invalid.")
        }

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 15
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(normalizedProfileId(profileId), forHTTPHeaderField: "X-Profile-Id")
        applyAuthHeader(&req, token: authToken)
        if replace {
            req.setValue("true", forHTTPHeaderField: "X-Sync-Replace")
        }
        if let base = baseUpdatedAt?.trimmingCharacters(in: .whitespacesAndNewlines), !base.isEmpty {
            req.setValue(base, forHTTPHeaderField: "X-Base-Updated-At")
        }

        do {
            req.httpBody = try JSONEncoder().encode(payload)
            let (data, response) = try await URLSession.shared.data(for: req)
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                return SyncPushResult(ok: false, errorMessage: httpErrorMessage(statusCode: http.statusCode, data: data))
            }
            let rawObj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
            let env = try JSONDecoder().decode(ImportEnvelope.self, from: data)
            let imported = env.imported == true
            let validBootstrap: ProgressBackupPayload?
            if let bootstrapDict = rawObj?["bootstrap"] as? [String: Any],
               ProgressBackupPayload.hasRecognizedBackupField(bootstrapDict) {
                validBootstrap = env.bootstrap
            } else {
                validBootstrap = nil
            }
            return SyncPushResult(
                ok: imported,
                importedBootstrap: validBootstrap,
                errorMessage: imported ? nil : (env.error ?? "Server rejected import.")
            )
        } catch {
            return SyncPushResult(ok: false, errorMessage: error.localizedDescription)
        }
    }

    // Port of GET /api/curriculum (server.ts L92-100)
    public static func fetchCurriculum(
        serverURL: String,
        authToken: String = ""
    ) async -> CurriculumFetchResult {
        guard let url = makeEndpointURL(serverURL: serverURL, path: "/api/curriculum") else {
            return CurriculumFetchResult(ok: false, errorMessage: "Server URL is not configured or invalid.")
        }

        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.timeoutInterval = 12
        applyAuthHeader(&req, token: authToken)

        do {
            let (data, response) = try await URLSession.shared.data(for: req)
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                return CurriculumFetchResult(ok: false, errorMessage: httpErrorMessage(statusCode: http.statusCode, data: data))
            }
            let decoded = try JSONDecoder().decode(CurriculumBundle.self, from: data)
            return CurriculumFetchResult(ok: true, bundle: decoded)
        } catch {
            return CurriculumFetchResult(ok: false, errorMessage: error.localizedDescription)
        }
    }
}
