import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public struct Session: Codable, Equatable {
    public var accessToken: String
    public var refreshToken: String
    public var expiresAt: Date
    public var userId: String
    public var email: String
}

public struct CloudError: LocalizedError, Equatable {
    public var message: String
    public var signedOut = false
    public var errorDescription: String? { message }
}

/// Talks to the Supabase project "Atom". The publishable key is meant to ship in clients:
/// row level security limits every request to the signed-in user's own rows.
public struct Cloud {
    public static let atom = Cloud(url: URL(string: "https://tbwbcxacblsasjcxqwqh.supabase.co")!,
                                   key: "sb_publishable_358lwN0wj3hVUt9L3-qgag_zWBstiWk")
    let url: URL
    let key: String
    static let pageSize = 500

    // MARK: Account

    public func signUp(email: String, password: String) async throws -> Session {
        try await auth("signup", ["email": email, "password": password])
    }
    public func signIn(email: String, password: String) async throws -> Session {
        try await auth("token?grant_type=password", ["email": email, "password": password])
    }
    public func refreshed(_ s: Session) async throws -> Session {
        guard s.expiresAt.timeIntervalSinceNow < 120 else { return s }
        return try await auth("token?grant_type=refresh_token", ["refresh_token": s.refreshToken])
    }
    public func signOut(_ s: Session) async {
        _ = try? await send("POST", "auth/v1/logout?scope=local", body: nil, token: s.accessToken)
    }

    private func auth(_ path: String, _ body: [String: String]) async throws -> Session {
        let data = try await send("POST", "auth/v1/" + path, body: JSONSerialization.data(withJSONObject: body), token: nil)
        struct User: Decodable { let id: String; let email: String? }
        struct Reply: Decodable {
            let access_token: String?, refresh_token: String?, expires_in: Double?, user: User?
        }
        let r = try JSONDecoder().decode(Reply.self, from: data)
        guard let access = r.access_token, let refresh = r.refresh_token, let user = r.user else {
            throw CloudError(message: "Check your email to confirm the account, then sign in.")
        }
        return Session(accessToken: access, refreshToken: refresh,
                       expiresAt: Date().addingTimeInterval(r.expires_in ?? 3600), userId: user.id, email: user.email ?? "")
    }

    // MARK: Records

    public func push(_ c: AppData.Changes, _ s: Session) async throws {
        try await upsert(c.workplaces, s)
        try await upsert(c.shifts, s)
        try await upsert(c.paychecks, s)
        if let p = c.preferences {
            let value = try JSONSerialization.jsonObject(with: Self.encoder.encode(p.value))
            let row: [String: Any] = ["data": value, "updated_at": Self.format(p.updatedAt)]
            _ = try await send("POST", "rest/v1/tipsy_preferences?on_conflict=user_id",
                               body: JSONSerialization.data(withJSONObject: row), token: s.accessToken,
                               prefer: "resolution=merge-duplicates,return=minimal")
        }
    }

    public func pull(since cursors: [String: Date], _ s: Session) async throws -> AppData.Changes {
        var c = AppData.Changes()
        c.workplaces = try await fetch(cursors, &c.cursors, s)
        c.shifts = try await fetch(cursors, &c.cursors, s)
        c.paychecks = try await fetch(cursors, &c.cursors, s)
        struct Row: Decodable { let data: Preferences; let updatedAt: Date }
        let data = try await send("GET", "rest/v1/tipsy_preferences?select=data,updated_at", body: nil, token: s.accessToken)
        if let row = try Self.decoder.decode([Row].self, from: data).first { c.preferences = (row.data, row.updatedAt) }
        return c
    }

    public func deleteEverything(_ s: Session) async throws {
        for table in [Shift.table, Paycheck.table, Workplace.table, "tipsy_preferences"] {
            _ = try await send("DELETE", "rest/v1/\(table)?user_id=eq.\(s.userId)", body: nil, token: s.accessToken)
        }
    }

    private func upsert<R: SyncRecord>(_ records: [R], _ s: Session) async throws {
        for start in stride(from: 0, to: records.count, by: 200) {
            let chunk = records[start..<min(start + 200, records.count)]
            _ = try await send("POST", "rest/v1/\(R.table)?on_conflict=user_id,id", body: Self.rows(Array(chunk)),
                               token: s.accessToken, prefer: "resolution=merge-duplicates,return=minimal")
        }
    }

    /// Every row needs the same keys, and cleared values must be sent as null rather than left out.
    static func rows<R: SyncRecord>(_ records: [R]) throws -> Data {
        let rows = try records.map { record -> [String: Any] in
            var row = try JSONSerialization.jsonObject(with: encoder.encode(record)) as? [String: Any] ?? [:]
            for column in R.columns where row[column] == nil { row[column] = NSNull() }
            return row
        }
        return try JSONSerialization.data(withJSONObject: rows)
    }

    private struct Stamped<R: Decodable>: Decodable {
        let record: R
        let syncedAt: String
        enum Keys: String, CodingKey { case syncedAt }
        init(from decoder: Decoder) throws {
            record = try R(from: decoder)
            syncedAt = try decoder.container(keyedBy: Keys.self).decode(String.self, forKey: .syncedAt)
        }
    }

    private func fetch<R: SyncRecord>(_ old: [String: Date], _ new: inout [String: Date], _ s: Session) async throws -> [R] {
        var out: [R] = []
        // Look back a little so a row committed out of order on another device is not skipped. Merging is idempotent.
        var after = old[R.table].map { Self.format($0.addingTimeInterval(-60)) }
        while true {
            var path = "rest/v1/\(R.table)?select=*&order=synced_at.asc&limit=\(Self.pageSize)"
            if let after {
                path += "&synced_at=gt." + (after.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? after)
            }
            let page = try Self.decoder.decode([Stamped<R>].self, from: await send("GET", path, body: nil, token: s.accessToken))
            out += page.map(\.record)
            if let last = page.last {
                after = last.syncedAt
                new[R.table] = Self.parse(last.syncedAt)
            }
            if page.count < Self.pageSize { return out }
        }
    }

    // MARK: Transport

    private func send(_ method: String, _ path: String, body: Data?, token: String?, prefer: String? = nil) async throws -> Data {
        var request = URLRequest(url: URL(string: url.absoluteString + "/" + path)!)
        request.httpMethod = method
        request.httpBody = body
        request.timeoutInterval = 20
        request.setValue(key, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let token { request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization") }
        if let prefer { request.setValue(prefer, forHTTPHeaderField: "Prefer") }
        let data: Data, response: URLResponse
        do { (data, response) = try await URLSession.shared.data(for: request) }
        catch { throw CloudError(message: "Can’t reach the server. Your records are safe on this iPhone.") }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else { throw Self.error(status, data, path) }
        return data
    }

    static func error(_ status: Int, _ data: Data, _ path: String) -> CloudError {
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        switch json?["error_code"] as? String {
        case "invalid_credentials": return CloudError(message: "That email and password don’t match.")
        case "user_already_exists", "email_exists": return CloudError(message: "There’s already an account with that email. Sign in instead.")
        case "weak_password": return CloudError(message: "Choose a longer password.")
        case "email_address_invalid", "validation_failed": return CloudError(message: "Enter a valid email address.")
        case "refresh_token_not_found", "refresh_token_already_used", "session_not_found", "session_expired", "user_not_found":
            return CloudError(message: "Your session ended. Sign in again to keep syncing.", signedOut: true)
        default: break
        }
        if status == 401 { return CloudError(message: "Your session ended. Sign in again to keep syncing.", signedOut: true) }
        if status == 429 { return CloudError(message: "Too many tries. Wait a minute and try again.") }
        return CloudError(message: "Sync didn’t finish (error \(status)). Your records are safe on this iPhone.")
    }

    // MARK: Coding

    static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.keyEncodingStrategy = .convertToSnakeCase
        e.dateEncodingStrategy = .custom { date, encoder in
            var c = encoder.singleValueContainer()
            try c.encode(format(date))
        }
        return e
    }()
    static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        d.dateDecodingStrategy = .custom { decoder in
            let c = try decoder.singleValueContainer()
            let s = try c.decode(String.self)
            guard let date = parse(s) else { throw DecodingError.dataCorruptedError(in: c, debugDescription: "Bad date \(s)") }
            return date
        }
        return d
    }()

    static func format(_ date: Date) -> String {
        // Rounded to the millisecond by hand: the formatter truncates, which could shift an edit time.
        let ms = Int((date.timeIntervalSince1970 * 1000).rounded())
        let part = ((ms % 1000) + 1000) % 1000
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        let base = f.string(from: Date(timeIntervalSince1970: Double((ms - part) / 1000)))
        return base.dropLast() + String(format: ".%03dZ", part)
    }
    /// Postgres sends anywhere from zero to six fractional digits, which ISO8601DateFormatter rejects.
    static func parse(_ s: String) -> Date? {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        guard let dot = s.firstIndex(of: ".") else { return f.date(from: s) }
        let tail = s[s.index(after: dot)...]
        let digits = tail.prefix { $0.isNumber }
        guard let base = f.date(from: s[..<dot] + String(tail.dropFirst(digits.count))) else { return nil }
        return base.addingTimeInterval(Double("0." + digits) ?? 0)
    }
}
