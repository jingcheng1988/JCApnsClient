import Foundation

struct PushConfiguration: Equatable, Codable {
    var mode: PushMode = .apns
    var token = ""
    var payload = PayloadTemplate.defaultAPNS
    var priority: APNSPriority = .high
    var pushType: APNSPushType = .alert
    var topic = ""
    var collapseID = ""
    var environment: APNSEnvironment = .sandbox
    var expiration: Int?
    var apnsID: String?

    // Payload helpers (injected into aps dict before sending)
    var interruptionLevel: APNSInterruptionLevel? = nil
    var threadID: String = ""
    var relevanceScore: Double? = nil

    // Auth
    var authMode: AuthMode = .certificate
    var jwtConfig = JWTConfig()

    // Live Activity
    var liveActivityEvent: LiveActivityEvent = .update

    var effectivePushType: APNSPushType {
        mode == .liveActivity ? .liveactivity : pushType
    }

    var effectiveTopic: String {
        guard !topic.isEmpty else { return "" }
        if mode == .liveActivity && !topic.lowercased().hasSuffix(".push-type.liveactivity") {
            return "\(topic).push-type.liveactivity"
        }
        return topic
    }

    var payloadSize: Int {
        payload.data(using: .utf8)?.count ?? 0
    }

    var payloadMaxSize: Int {
        effectivePushType == .voip ? 5120 : 4096
    }

    private enum CodingKeys: String, CodingKey {
        case mode, token, payload, priority, pushType, topic, collapseID
        case environment, expiration, apnsID, authMode, jwtConfig, liveActivityEvent
        case interruptionLevel, threadID, relevanceScore
    }
}
