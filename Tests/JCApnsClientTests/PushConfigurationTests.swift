import Testing
import Foundation
@testable import JCApnsClient

@Suite("PushConfiguration", .serialized)
struct PushConfigurationTests {

    // MARK: - effectiveTopic

    @Test("普通模式 topic 原样返回")
    func effectiveTopicNormal() {
        var config = PushConfiguration()
        config.topic = "com.example.app"
        config.mode = .apns
        #expect(config.effectiveTopic == "com.example.app")
    }

    @Test("LiveActivity 模式自动追加后缀")
    func effectiveTopicLiveActivity() {
        var config = PushConfiguration()
        config.topic = "com.example.app"
        config.mode = .liveActivity
        #expect(config.effectiveTopic == "com.example.app.push-type.liveactivity")
    }

    @Test("LiveActivity 模式已有后缀不重复追加")
    func effectiveTopicLiveActivityAlreadySuffixed() {
        var config = PushConfiguration()
        config.topic = "com.example.app.push-type.liveactivity"
        config.mode = .liveActivity
        #expect(config.effectiveTopic == "com.example.app.push-type.liveactivity")
    }

    @Test("空 topic 返回空字符串")
    func effectiveTopicEmpty() {
        var config = PushConfiguration()
        config.topic = ""
        #expect(config.effectiveTopic == "")
    }

    // MARK: - effectivePushType

    @Test("普通模式使用用户选择的 pushType")
    func effectivePushTypeNormal() {
        var config = PushConfiguration()
        config.mode = .apns
        config.pushType = .voip
        #expect(config.effectivePushType == .voip)
    }

    @Test("LiveActivity 模式强制使用 liveactivity")
    func effectivePushTypeLiveActivity() {
        var config = PushConfiguration()
        config.mode = .liveActivity
        config.pushType = .alert
        #expect(config.effectivePushType == .liveactivity)
    }

    // MARK: - Payload Size

    @Test("payload 大小正确计算")
    func payloadSize() {
        var config = PushConfiguration()
        config.payload = "{\"aps\":{}}"
        #expect(config.payloadSize == 10)
    }

    @Test("VoIP 最大限制为 5120")
    func voipMaxSize() {
        var config = PushConfiguration()
        config.pushType = .voip
        #expect(config.payloadMaxSize == 5120)
    }

    @Test("普通推送最大限制为 4096")
    func normalMaxSize() {
        var config = PushConfiguration()
        config.pushType = .alert
        #expect(config.payloadMaxSize == 4096)
    }

    // MARK: - Default Values

    @Test("默认值正确")
    func defaults() {
        let config = PushConfiguration()
        #expect(config.mode == .apns)
        #expect(config.priority == .high)
        #expect(config.pushType == .alert)
        #expect(config.environment == .sandbox)
        #expect(config.authMode == .certificate)
        #expect(config.expiration == nil)
        #expect(config.apnsID == nil)
        #expect(config.interruptionLevel == nil)
        #expect(config.threadID == "")
        #expect(config.relevanceScore == nil)
        #expect(config.collapseID == "")
        #expect(config.liveActivityEvent == .update)
    }

    // MARK: - Codable Roundtrip

    @Test("Codable roundtrip 保持一致")
    func codableRoundtrip() throws {
        var config = PushConfiguration()
        config.mode = .liveActivity
        config.topic = "com.test.app"
        config.priority = .low
        config.environment = .production
        config.authMode = .jwt
        config.collapseID = "test-collapse"
        config.interruptionLevel = .timeSensitive
        config.threadID = "thread-1"
        config.relevanceScore = 0.75

        let data = try JSONEncoder().encode(config)
        let decoded = try JSONDecoder().decode(PushConfiguration.self, from: data)

        #expect(decoded.mode == .liveActivity)
        #expect(decoded.topic == "com.test.app")
        #expect(decoded.priority == .low)
        #expect(decoded.environment == .production)
        #expect(decoded.authMode == .jwt)
        #expect(decoded.collapseID == "test-collapse")
        #expect(decoded.interruptionLevel == .timeSensitive)
        #expect(decoded.threadID == "thread-1")
        #expect(decoded.relevanceScore == 0.75)
    }

    // MARK: - Unicode Payload

    @Test("Unicode payload 字节数正确")
    func unicodePayloadSize() {
        var config = PushConfiguration()
        config.payload = "{\"aps\":{\"alert\":\"你好\"}}"
        let expected = config.payload.data(using: .utf8)!.count
        #expect(config.payloadSize == expected)
        #expect(config.payloadSize > config.payload.count)
    }

    // MARK: - LiveActivity payloadMaxSize

    @Test("LiveActivity 模式非 VoIP 最大为 4096")
    func liveActivityMaxSize() {
        var config = PushConfiguration()
        config.mode = .liveActivity
        #expect(config.payloadMaxSize == 4096)
    }

    // MARK: - JWTConfig

    @Test("JWTConfig 全空时无效")
    func jwtConfigInvalid() {
        let jwt = JWTConfig()
        #expect(jwt.isValid == false)
    }

    @Test("JWTConfig 全部填写时有效")
    func jwtConfigValid() {
        var jwt = JWTConfig()
        jwt.keyID = "ABC123"
        jwt.teamID = "TEAM456"
        jwt.p8FilePath = "/path/to/key.p8"
        #expect(jwt.isValid == true)
    }

    @Test("JWTConfig 缺少任一字段无效")
    func jwtConfigPartial() {
        var jwt = JWTConfig()
        jwt.keyID = "ABC"
        jwt.teamID = "TEAM"
        #expect(jwt.isValid == false)

        jwt.p8FilePath = "/path"
        jwt.keyID = ""
        #expect(jwt.isValid == false)
    }

    // MARK: - AuthMode / PushMode backward compat

    @Test("PushMode 兼容旧中文 rawValue")
    func pushModeBackwardCompat() throws {
        let jsonChinese = "\"普通推送\""
        let decoded = try JSONDecoder().decode(PushMode.self, from: jsonChinese.data(using: .utf8)!)
        #expect(decoded == .apns)

        let jsonEnglish = "\"liveActivity\""
        let decoded2 = try JSONDecoder().decode(PushMode.self, from: jsonEnglish.data(using: .utf8)!)
        #expect(decoded2 == .liveActivity)
    }

    @Test("AuthMode 兼容旧中文 rawValue")
    func authModeBackwardCompat() throws {
        let jsonChinese = "\"证书\""
        let decoded = try JSONDecoder().decode(AuthMode.self, from: jsonChinese.data(using: .utf8)!)
        #expect(decoded == .certificate)

        let jsonEnglish = "\"jwt\""
        let decoded2 = try JSONDecoder().decode(AuthMode.self, from: jsonEnglish.data(using: .utf8)!)
        #expect(decoded2 == .jwt)
    }
}
