import Foundation
import Testing
@testable import CellUse

@Test func forbiddenIsNotEvidenceOfQuotaOrLocalPairingFailure() {
    let failure = SessionFailure(status: 403, headers: [:], body: Data("<html>private-token</html>".utf8))
    #expect(failure.category == .accessDenied)
    #expect(failure.errorDescription?.contains("Local pairing") == true)
    #expect(failure.errorDescription?.contains("private-token") == false)
}
@Test func quotaAndVerificationHaveDistinctMessages() {
    let quota = SessionFailure(status: 403, headers: ["retry-after": "60"], body: Data())
    #expect(quota.category == .rateLimited)
    #expect(quota.retrySeconds == 60)
    let limit = SessionFailure(status: 403, headers: [:], body: Data(#"{"error":{"code":"rate_limit_exceeded","message":"secret"}}"#.utf8))
    #expect(limit.category == .rateLimited)
    #expect(limit.errorDescription?.contains("secret") == false)
    let challenge = SessionFailure(status: 403, headers: ["CF-Mitigated":"challenge"], body: Data())
    #expect(challenge.category == .verificationRequired)
}
@Test func diagnosticsAreBoundedAndDoNotEchoSecrets() {
    let id = "req_1a2b3c4d5e6f"
    let accepted = SessionFailure(status: 503, headers: ["X-Request-ID": id], body: Data())
    #expect(accepted.category == .unavailable)
    #expect(accepted.requestID == id)
    #expect(accepted.errorDescription?.contains(id) == true)
    let unsafe = SessionFailure(status: 403, headers: ["X-Request-ID":"private token\n"], body: Data(repeating: 65, count: 16_385))
    #expect(unsafe.requestID == nil)
    #expect(unsafe.category == .accessDenied)
    #expect(unsafe.errorDescription?.contains("private") == false)
    #expect(SessionFailure(status: 401, headers: [:], body: Data()).category == .signIn)
    #expect(SessionFailure(status: 200, headers: [:], body: Data()).category == .invalidResponse)
}
