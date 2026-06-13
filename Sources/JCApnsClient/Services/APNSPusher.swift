import Foundation
import Security

final class APNSPusher: @unchecked Sendable {
    private let lock = NSLock()
    private var _identity: SecIdentity?
    private var _jwtProvider: JWTProvider?
    private var _session: URLSession?
    private var _sessionDelegate: SessionDelegate?
    private let delegateQueue: OperationQueue = {
        let queue = OperationQueue()
        queue.name = "com.jc.apns.session"
        queue.maxConcurrentOperationCount = 1
        return queue
    }()

    fileprivate var identity: SecIdentity? {
        lock.withLock { _identity }
    }

    init(identity: SecIdentity) {
        self._identity = identity
    }

    init(jwtProvider: JWTProvider) {
        self._jwtProvider = jwtProvider
    }

    deinit {
        lock.withLock { _session }?.invalidateAndCancel()
    }

    func updateIdentity(_ identity: SecIdentity) {
        lock.withLock {
            let oldSession = _session
            _session = nil
            _sessionDelegate = nil
            _identity = identity
            _jwtProvider = nil
            // 让旧 session 自然完成已发出的请求后再释放，避免中断飞行中的推送
            oldSession?.finishTasksAndInvalidate()
        }
    }

    func updateJWTProvider(_ provider: JWTProvider) {
        lock.withLock {
            let oldSession = _session
            _session = nil
            _sessionDelegate = nil
            _jwtProvider = provider
            _identity = nil
            oldSession?.finishTasksAndInvalidate()
        }
    }

    func invalidate() {
        lock.withLock {
            _session?.finishTasksAndInvalidate()
            _session = nil
            _sessionDelegate = nil
        }
    }

    private func getSession() -> URLSession {
        lock.withLock { getSessionUnlocked() }
    }

    private func getSessionUnlocked() -> URLSession {
        if let session = _session { return session }
        let config = URLSessionConfiguration.default
        let delegate: URLSessionDelegate?
        if _identity != nil {
            let d = SessionDelegate(pusher: self)
            _sessionDelegate = d
            delegate = d
        } else {
            delegate = nil
        }
        let newSession = URLSession(
            configuration: config,
            delegate: delegate,
            delegateQueue: delegateQueue
        )
        _session = newSession
        return newSession
    }

    func push(configuration: PushConfiguration) async throws -> PushResult {
        let rawInput = configuration.token
        let token = sanitizeToken(rawInput)

        try validateToken(token, originalCount: rawInput.count)

        let host = configuration.environment.host

        guard let url = URL(string: "https://\(host)/3/device/\(token)") else {
            throw PushError.invalidURL
        }

        let rawPayload = configuration.payload
        let needsInjection = configuration.interruptionLevel != nil
            || !configuration.threadID.isEmpty
            || configuration.relevanceScore != nil
        let finalPayload: String

        if needsInjection {
            guard let data = rawPayload.data(using: .utf8),
                  var root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  var aps = root["aps"] as? [String: Any] else {
                throw PushError.invalidJSON("设置了注入字段但 Payload 不是有效 JSON")
            }
            if let level = configuration.interruptionLevel, aps["interruption-level"] == nil {
                aps["interruption-level"] = level.rawValue
            }
            if !configuration.threadID.isEmpty, aps["thread-id"] == nil {
                aps["thread-id"] = configuration.threadID
            }
            if let score = configuration.relevanceScore, aps["relevance-score"] == nil {
                aps["relevance-score"] = score
            }
            root["aps"] = aps
            guard let out = try? JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys]),
                  let str = String(data: out, encoding: .utf8) else {
                throw PushError.invalidPayload
            }
            finalPayload = str
        } else {
            finalPayload = rawPayload
        }

        guard let payloadData = finalPayload.data(using: .utf8) else {
            throw PushError.invalidPayload
        }

        do {
            _ = try JSONSerialization.jsonObject(with: payloadData)
        } catch {
            throw PushError.invalidJSON(error.localizedDescription)
        }

        let maxSize = configuration.effectivePushType == .voip ? 5120 : 4096
        if payloadData.count > maxSize {
            throw PushError.payloadTooLarge(payloadData.count, max: maxSize)
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = payloadData
        request.timeoutInterval = 30
        request.setValue("application/json", forHTTPHeaderField: "content-type")

        let topic = configuration.effectiveTopic
        if !topic.isEmpty {
            request.setValue(topic, forHTTPHeaderField: "apns-topic")
        }

        request.setValue("\(configuration.priority.rawValue)", forHTTPHeaderField: "apns-priority")
        request.setValue(configuration.effectivePushType.rawValue, forHTTPHeaderField: "apns-push-type")

        if !configuration.collapseID.isEmpty {
            let collapseBytes = configuration.collapseID.utf8.count
            guard collapseBytes <= 64 else {
                throw PushError.invalidCollapseID(collapseBytes)
            }
            request.setValue(configuration.collapseID, forHTTPHeaderField: "apns-collapse-id")
        }

        if let expiration = configuration.expiration {
            request.setValue("\(expiration)", forHTTPHeaderField: "apns-expiration")
        }

        if let apnsID = configuration.apnsID, !apnsID.isEmpty {
            guard UUID(uuidString: apnsID) != nil else {
                throw PushError.invalidAPNSID
            }
            request.setValue(apnsID.lowercased(), forHTTPHeaderField: "apns-id")
        }

        let (snapshotProvider, snapshotSession): (JWTProvider?, URLSession) = lock.withLock {
            (_jwtProvider, getSessionUnlocked())
        }

        if let provider = snapshotProvider {
            let jwt = try provider.generateToken()
            request.setValue("bearer \(jwt)", forHTTPHeaderField: "authorization")
        }

        let startTime = CFAbsoluteTimeGetCurrent()
        let (data, response) = try await snapshotSession.data(for: request)
        let duration = CFAbsoluteTimeGetCurrent() - startTime

        guard let httpResponse = response as? HTTPURLResponse else {
            throw PushError.invalidResponse
        }

        let apnsID = httpResponse.value(forHTTPHeaderField: "apns-id")
        var reason: String?
        var unregisteredAt: Date?

        if httpResponse.statusCode != 200, !data.isEmpty {
            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                reason = json["reason"] as? String
                if httpResponse.statusCode == 410 {
                    let ts: TimeInterval
                    if let d = json["timestamp"] as? Double { ts = d }
                    else if let i = json["timestamp"] as? Int { ts = Double(i) }
                    else { ts = 0 }
                    if ts > 0 {
                        // Apple 文档对此字段的单位描述不一致（秒 vs 毫秒），自适应处理
                        let seconds = ts > 1_000_000_000_000 ? ts / 1000 : ts
                        unregisteredAt = Date(timeIntervalSince1970: seconds)
                    }
                }
            }
        }

        return PushResult(
            statusCode: httpResponse.statusCode,
            apnsID: apnsID,
            reason: reason,
            timestamp: Date(),
            mode: configuration.mode,
            token: PushResult.maskedToken(token),
            environment: configuration.environment,
            unregisteredAt: unregisteredAt,
            duration: duration,
            topic: configuration.effectiveTopic,
            pushType: configuration.effectivePushType,
            payload: finalPayload
        )
    }

    private func sanitizeToken(_ token: String) -> String {
        var result = ""
        result.reserveCapacity(token.count)
        for c in token where c.isHexDigit {
            result.append(c)
        }
        return result.lowercased()
    }

    private func validateToken(_ token: String, originalCount: Int) throws {
        guard !token.isEmpty else {
            throw PushError.invalidToken("Token 不能为空")
        }
        guard token.count == 64 else {
            var msg = "Token 长度应为 64 位（当前 \(token.count) 位）"
            if token.count != originalCount {
                msg += "，已自动去除分隔符和空白字符"
            }
            throw PushError.invalidToken(msg)
        }
    }
}

// MARK: - Session Delegate (weak wrapper to break retain cycle)

private final class SessionDelegate: NSObject, URLSessionDelegate {
    weak var pusher: APNSPusher?

    init(pusher: APNSPusher) {
        self.pusher = pusher
    }

    func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge
    ) async -> (URLSession.AuthChallengeDisposition, URLCredential?) {
        if challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust {
            return (.performDefaultHandling, nil)
        }

        guard let identity = pusher?.identity else {
            return (.cancelAuthenticationChallenge, nil)
        }

        var certificate: SecCertificate?
        SecIdentityCopyCertificate(identity, &certificate)

        guard let cert = certificate else {
            return (.cancelAuthenticationChallenge, nil)
        }

        let credential = URLCredential(
            identity: identity,
            certificates: [cert],
            persistence: .forSession
        )
        return (.useCredential, credential)
    }
}

// MARK: - Errors

enum PushError: LocalizedError {
    case invalidURL
    case invalidPayload
    case invalidJSON(String)
    case invalidResponse
    case payloadTooLarge(Int, max: Int)
    case invalidToken(String)
    case invalidCollapseID(Int)
    case invalidAPNSID

    var errorDescription: String? {
        switch self {
        case .invalidURL: "无效的请求 URL"
        case .invalidPayload: "Payload 编码失败"
        case .invalidJSON(let detail): "Payload 不是有效的 JSON: \(detail)"
        case .invalidResponse: "收到无效的服务端响应"
        case .payloadTooLarge(let size, let max): "Payload 大小 \(size) 字节，超过限制 \(max) 字节"
        case .invalidToken(let detail): "Device Token 无效: \(detail)"
        case .invalidCollapseID(let size): "Collapse ID 长度 \(size) 字节，超过 64 字节限制"
        case .invalidAPNSID: "apns-id 格式无效，需为合法的 UUID（如 123e4567-e89b-12d3-a456-426614174000）"
        }
    }
}
