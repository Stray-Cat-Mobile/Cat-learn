// Port of server.ts sync endpoints (/api/health, /api/bootstrap, /api/import) and src/context/AppContext.tsx apiJson
// Evidence: apps/Cat-learn/server.ts, apps/Cat-learn/src/context/AppContext.tsx

import Foundation

public struct BackendHealthResult: Equatable, Sendable {
    public let ok: Bool
    public let status: String
    public let db: String?
    public let profileCount: Int?
    public let errorMessage: String?

    public init(
        ok: Bool,
        status: String,
        db: String? = nil,
        profileCount: Int? = nil,
        errorMessage: String? = nil
    ) {
        self.ok = ok
        self.status = status
        self.db = db
        self.profileCount = profileCount
        self.errorMessage = errorMessage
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

public enum SyncService {
    private struct HealthEnvelope: Decodable {
        let ok: Bool?
        let status: String?
        let db: String?
        let profileCount: Int?
        let error: String?
    }

    private struct ImportEnvelope: Decodable {
        let imported: Bool?
        let bootstrap: ProgressBackupPayload?
        let error: String?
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

    // Port of GET /api/health (server.ts L119-132)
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
                return BackendHealthResult(ok: false, status: "error", errorMessage: "HTTP \(http.statusCode)")
            }
            if let decoded = try? JSONDecoder().decode(HealthEnvelope.self, from: data) {
                return BackendHealthResult(
                    ok: decoded.ok ?? true,
                    status: decoded.status ?? "ok",
                    db: decoded.db,
                    profileCount: decoded.profileCount,
                    errorMessage: decoded.error
                )
            }
            return BackendHealthResult(ok: true, status: "ok")
        } catch {
            return BackendHealthResult(ok: false, status: "offline", errorMessage: error.localizedDescription)
        }
    }

    // Port of GET /api/bootstrap (server.ts L134-141)
    public static func pullBootstrap(serverURL: String, profileId: String) async -> SyncPullResult {
        guard let url = makeEndpointURL(serverURL: serverURL, path: "/api/bootstrap") else {
            return SyncPullResult(ok: false, errorMessage: "Server URL is not configured or invalid.")
        }

        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.timeoutInterval = 12
        req.setValue(profileId.isEmpty ? "default" : profileId, forHTTPHeaderField: "X-Profile-Id")

        do {
            let (data, response) = try await URLSession.shared.data(for: req)
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                return SyncPullResult(ok: false, errorMessage: "HTTP \(http.statusCode)")
            }
            let decoded = try JSONDecoder().decode(ProgressBackupPayload.self, from: data)
            return SyncPullResult(ok: true, payload: decoded)
        } catch {
            return SyncPullResult(ok: false, errorMessage: error.localizedDescription)
        }
    }

    // Port of POST /api/import (server.ts L706-714)
    public static func pushBackup(
        serverURL: String,
        profileId: String,
        payload: ProgressBackupPayload
    ) async -> SyncPushResult {
        guard let url = makeEndpointURL(serverURL: serverURL, path: "/api/import") else {
            return SyncPushResult(ok: false, errorMessage: "Server URL is not configured or invalid.")
        }

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 15
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(profileId.isEmpty ? "default" : profileId, forHTTPHeaderField: "X-Profile-Id")

        do {
            req.httpBody = try JSONEncoder().encode(payload)
            let (data, response) = try await URLSession.shared.data(for: req)
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                if let env = try? JSONDecoder().decode(ImportEnvelope.self, from: data), let err = env.error {
                    return SyncPushResult(ok: false, errorMessage: err)
                }
                return SyncPushResult(ok: false, errorMessage: "HTTP \(http.statusCode)")
            }
            let env = try? JSONDecoder().decode(ImportEnvelope.self, from: data)
            return SyncPushResult(ok: env?.imported ?? true, importedBootstrap: env?.bootstrap)
        } catch {
            return SyncPushResult(ok: false, errorMessage: error.localizedDescription)
        }
    }
}
