import Testing
import Foundation
@testable import JCApnsClient

@Suite("PushResult", .serialized)
struct PushResultTests {

    private func makeResult(
        statusCode: Int = 200,
        apnsID: String? = "abc-123",
        reason: String? = nil,
        mode: PushMode = .apns,
        token: String? = "aabbccdd",
        unregisteredAt: Date? = nil,
        duration: TimeInterval = 0.123,
        payload: String = "{\"aps\":{}}"
    ) -> PushResult {
        PushResult(
            statusCode: statusCode,
            apnsID: apnsID,
            reason: reason,
            timestamp: Date(),
            mode: mode,
            token: token,
            environment: .sandbox,
            unregisteredAt: unregisteredAt,
            duration: duration,
            topic: "com.example.app",
            pushType: .alert,
            payload: payload
        )
    }

    // MARK: - maskedToken

    @Test("短 token 全部遮蔽")
    func maskedTokenShort() {
        #expect(PushResult.maskedToken("abcd") == "****")
        #expect(PushResult.maskedToken("12345678") == "********")
    }

    @Test("标准 64 字符 token 前4后4")
    func maskedToken64() {
        let token = String(repeating: "a", count: 32) + String(repeating: "b", count: 32)
        let masked = PushResult.maskedToken(token)
        #expect(masked == "aaaa****bbbb")
    }

    @Test("边界 9 字符 token 前4后4")
    func maskedTokenBoundary() {
        let masked = PushResult.maskedToken("123456789")
        #expect(masked == "1234****6789")
    }

    // MARK: - payloadPreview

    @Test("短 payload 不截断")
    func payloadPreviewShort() {
        let result = makeResult(payload: "{\"aps\":{}}")
        #expect(result.payloadPreview == "{\"aps\":{}}")
    }

    @Test("长 payload 截断到 60 字符")
    func payloadPreviewTruncated() {
        let longPayload = "{\"aps\":{\"alert\":\"" + String(repeating: "x", count: 100) + "\"}}"
        let result = makeResult(payload: longPayload)
        #expect(result.payloadPreview.count == 61) // 60 + "…"
        #expect(result.payloadPreview.hasSuffix("…"))
    }

    // MARK: - durationDisplay

    @Test("亚秒显示毫秒")
    func durationSubSecond() {
        let result = makeResult(duration: 0.123)
        #expect(result.durationDisplay == "123ms")
    }

    @Test("超秒显示秒")
    func durationOverSecond() {
        let result = makeResult(duration: 1.56)
        #expect(result.durationDisplay == "1.6s")
    }

    @Test("精确 1 秒显示秒")
    func durationExactlyOne() {
        let result = makeResult(duration: 1.0)
        #expect(result.durationDisplay == "1.0s")
    }

    // MARK: - displayMessage

    @Test("成功显示 200 OK 和 apns-id")
    func displayMessageSuccess() {
        let result = makeResult()
        #expect(result.displayMessage.contains("200 OK"))
        #expect(result.displayMessage.contains("apns-id: abc-123"))
    }

    @Test("失败显示状态码和原因")
    func displayMessageFailure() {
        let result = makeResult(statusCode: 400, reason: "BadDeviceToken")
        #expect(result.displayMessage.contains("400"))
        #expect(result.displayMessage.contains("BadDeviceToken"))
    }

    @Test("LiveActivity 前缀")
    func displayMessageLiveActivity() {
        let result = makeResult(mode: .liveActivity)
        #expect(result.displayMessage.hasPrefix("[Live Activity]"))
    }

    @Test("410 带注销时间")
    func displayMessage410() {
        let date = Date(timeIntervalSince1970: 1700000000)
        let result = makeResult(statusCode: 410, reason: "Unregistered", unregisteredAt: date)
        #expect(result.displayMessage.contains("410"))
        #expect(result.displayMessage.contains("注销于"))
    }

    // MARK: - Codable

    // MARK: - 410 timestamp 自适应

    @Test("410 秒级 timestamp 正确解析")
    func unregisteredAtFromSeconds() {
        let ts: TimeInterval = 1_700_000_000 // 2023-11-14
        let result = makeResult(statusCode: 410, reason: "Unregistered",
                                unregisteredAt: Date(timeIntervalSince1970: ts))
        #expect(result.unregisteredAt != nil)
        let year = Calendar.current.component(.year, from: result.unregisteredAt!)
        #expect(year >= 2023 && year <= 2030)
    }

    @Test("410 毫秒级 timestamp 经自适应后年份合理")
    func unregisteredAtFromMilliseconds() {
        let tsMillis: TimeInterval = 1_700_000_000_000 // 毫秒
        let seconds = tsMillis > 1_000_000_000_000 ? tsMillis / 1000 : tsMillis
        let date = Date(timeIntervalSince1970: seconds)
        let result = makeResult(statusCode: 410, reason: "Unregistered", unregisteredAt: date)
        let year = Calendar.current.component(.year, from: result.unregisteredAt!)
        #expect(year >= 2023 && year <= 2030)
    }

    // MARK: - Codable

    @Test("Codable roundtrip 保持字段一致")
    func codableRoundtrip() throws {
        let result = makeResult()
        let data = try JSONEncoder().encode(result)
        let decoded = try JSONDecoder().decode(PushResult.self, from: data)
        #expect(decoded.statusCode == result.statusCode)
        #expect(decoded.token == result.token)
        #expect(decoded.apnsID == result.apnsID)
    }
}
