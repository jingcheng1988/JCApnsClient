import Foundation

// MARK: - Push Mode

enum PushMode: String, CaseIterable, Identifiable, Codable {
    case apns
    case liveActivity

    var id: String { rawValue }

    var label: String {
        switch self {
        case .apns: "普通推送"
        case .liveActivity: "实时活动"
        }
    }

    init(from decoder: Decoder) throws {
        let value = try decoder.singleValueContainer().decode(String.self)
        switch value {
        case "apns", "普通推送": self = .apns
        case "liveActivity", "实时活动": self = .liveActivity
        default: self = .apns
        }
    }
}

// MARK: - Live Activity Event

enum LiveActivityEvent: String, CaseIterable, Identifiable, Codable {
    case start
    case update
    case end

    var id: String { rawValue }

    var label: String {
        switch self {
        case .start: "启动活动"
        case .update: "更新活动"
        case .end: "结束活动"
        }
    }
}

// MARK: - Priority

enum APNSPriority: Int, CaseIterable, Identifiable, Codable {
    case conserve = 1
    case low = 5
    case high = 10

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .conserve: "节能 (1)"
        case .low: "低优先级 (5)"
        case .high: "立即 (10)"
        }
    }
}

// MARK: - Push Type

enum APNSPushType: String, CaseIterable, Identifiable, Codable {
    case alert
    case background
    case voip
    case complication
    case fileprovider
    case mdm
    case liveactivity
    case pushtotalk
    case location

    var id: String { rawValue }
}

// MARK: - Interruption Level

enum APNSInterruptionLevel: String, CaseIterable, Identifiable, Codable {
    case passive
    case active
    case timeSensitive = "time-sensitive"
    case critical

    var id: String { rawValue }
}

// MARK: - Environment

enum APNSEnvironment: String, CaseIterable, Identifiable, Codable {
    case sandbox
    case production

    var id: String { rawValue }

    var label: String {
        switch self {
        case .sandbox: "Sandbox"
        case .production: "Production"
        }
    }

    var host: String {
        switch self {
        case .sandbox: "api.development.push.apple.com"
        case .production: "api.push.apple.com"
        }
    }
}
