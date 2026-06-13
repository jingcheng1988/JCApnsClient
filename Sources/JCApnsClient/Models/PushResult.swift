import Foundation

struct PushResult: Identifiable, Codable {
    let id: UUID
    let statusCode: Int
    let apnsID: String?
    let reason: String?
    let timestamp: Date
    let mode: PushMode
    let token: String?
    let environment: APNSEnvironment
    let unregisteredAt: Date?
    let duration: TimeInterval
    let topic: String
    let pushType: APNSPushType
    let payload: String

    init(
        id: UUID = UUID(),
        statusCode: Int,
        apnsID: String?,
        reason: String?,
        timestamp: Date,
        mode: PushMode,
        token: String?,
        environment: APNSEnvironment,
        unregisteredAt: Date?,
        duration: TimeInterval,
        topic: String,
        pushType: APNSPushType,
        payload: String
    ) {
        self.id = id
        self.statusCode = statusCode
        self.apnsID = apnsID
        self.reason = reason
        self.timestamp = timestamp
        self.mode = mode
        self.token = token
        self.environment = environment
        self.unregisteredAt = unregisteredAt
        self.duration = duration
        self.topic = topic
        self.pushType = pushType
        self.payload = payload
    }

    var isSuccess: Bool { statusCode == 200 }

    var payloadPreview: String {
        let flat = payload
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        if flat.count <= 60 { return flat }
        return String(flat.prefix(60)) + "…"
    }

    var durationDisplay: String {
        if duration < 1 {
            return String(format: "%.0fms", duration * 1000)
        }
        return String(format: "%.1fs", duration)
    }

    var displayMessage: String {
        let prefix = mode == .liveActivity ? "[Live Activity] " : ""
        if isSuccess {
            return prefix + "200 OK" + (apnsID.map { " — apns-id: \($0)" } ?? "")
        }
        var msg = prefix + "\(statusCode): \(reason ?? "Unknown error")"
        if let unregisteredAt {
            msg += " (注销于 \(Self.displayDateFormatter.string(from: unregisteredAt)))"
        }
        return msg
    }

    var copyableDetail: String {
        var lines = ["\(statusCode) \(isSuccess ? "OK" : (reason ?? "Error"))"]
        lines.append("environment: \(environment.label)")
        lines.append("push-type: \(pushType.rawValue)")
        lines.append("topic: \(topic)")
        lines.append("duration: \(durationDisplay)")
        if let apnsID { lines.append("apns-id: \(apnsID)") }
        if let reason { lines.append("reason: \(reason)") }
        if let token { lines.append("token: \(token)") }
        if let unregisteredAt {
            lines.append("unregistered-at: \(Self.iso8601Formatter.string(from: unregisteredAt))")
        }
        lines.append("payload: \(payload)")
        return lines.joined(separator: "\n")
    }

    static func maskedToken(_ token: String) -> String {
        guard token.count > 8 else { return String(repeating: "*", count: token.count) }
        return "\(token.prefix(4))****\(token.suffix(4))"
    }

    private static let displayDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return f
    }()

    private static let iso8601Formatter = ISO8601DateFormatter()
}
