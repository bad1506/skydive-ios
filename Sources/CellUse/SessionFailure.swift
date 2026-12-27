import Foundation

/// A bounded diagnostic for a rejected session offer. Never exposes raw server
/// bodies, access tokens, SDP, account identifiers or arbitrary error messages.
public struct SessionFailure: LocalizedError, Sendable {
    public let status: Int
    public let category: Category
    public let requestID: String?
    public let retrySeconds: Int?

    public enum Category: String, Sendable {
        case signIn, accessDenied, rateLimited, verificationRequired, unavailable, invalidResponse, rejected
    }

    public init(status: Int, headers: [String: String], body: Data) {
        self.status = status
        func header(_ name: String) -> String? {
            headers.first { $0.key.caseInsensitiveCompare(name) == .orderedSame }?.value
        }
        let knownQuota: Set<String> = ["rate_limit_exceeded", "rate_limit_error", "insufficient_quota", "usage_limit_reached"]
        var quota = false
        if body.count <= 16_384,
           let json = (try? JSONSerialization.jsonObject(with: body)) as? [String: Any] {
            let error = json["error"] as? [String: Any]
            let detail = json["detail"] as? [String: Any]
            quota = [json["code"], error?["code"], error?["type"], detail?["code"]]
                .compactMap { $0 as? String }.contains(where: knownQuota.contains)
        }
        let retry = header("Retry-After").flatMap(Int.init).flatMap { (1...86400).contains($0) ? $0 : nil }
        retrySeconds = retry
        if status == 403 && header("cf-mitigated")?.lowercased() == "challenge" { category = .verificationRequired }
        else if status == 401 { category = .signIn }
        else if status == 429 || (status == 403 && (quota || retry != nil)) { category = .rateLimited }
        else if status == 403 { category = .accessDenied }
        else if (500...599).contains(status) { category = .unavailable }
        else if status == 200 || status == 201 || status == 0 { category = .invalidResponse }
        else { category = .rejected }
        // Only accept conventional opaque request correlation IDs, never a body or generic header.
        let candidate = header("x-request-id") ?? header("openai-request-id")
        if let candidate, candidate.utf8.count <= 96,
           UUID(uuidString: candidate) != nil || candidate.range(of: #"^req_[A-Za-z0-9]{12,80}$"#, options: .regularExpression) != nil {
            requestID = candidate
        } else { requestID = nil }
    }

    public var errorDescription: String? {
        let prefix = "Live session failed (HTTP \(status)). "
        let hint: String
        switch category {
        case .signIn: hint = "Sign-in expired. Connect your account again."
        case .accessDenied: hint = "The service denied access. Local pairing and account usage do not prove live-session eligibility. Keep your pairing; contact support."
        case .rateLimited:
            hint = retrySeconds.map { "Usage or rate limit reached. Try again in \($0) seconds." } ?? "Usage or rate limit reached. Try again later."
        case .verificationRequired: hint = "The service requires browser verification. Use a supported client."
        case .unavailable: hint = "The service is temporarily unavailable. Try again later."
        case .invalidResponse: hint = "The service returned an unexpected response. The protocol may have changed."
        case .rejected: hint = "The service rejected this request. Check supported access and client compatibility."
        }
        return prefix + hint + (requestID.map { " Request ID: \($0)." } ?? "")
    }
}
