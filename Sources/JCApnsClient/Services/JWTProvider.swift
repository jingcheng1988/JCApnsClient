import Foundation
import Security

final class JWTProvider: @unchecked Sendable {
    let keyID: String
    let teamID: String
    private let privateKey: SecKey

    private let lock = NSLock()
    private var cachedToken: String?
    private var cachedAt: Date?
    private static let tokenLifetime: TimeInterval = 50 * 60

    init(keyID: String, teamID: String, p8FilePath: String) throws {
        self.keyID = keyID
        self.teamID = teamID
        self.privateKey = try Self.loadP8Key(at: p8FilePath)
    }

    func generateToken() throws -> String {
        try lock.withLock {
            if let cached = cachedToken, let cachedAt,
               Date().timeIntervalSince(cachedAt) < Self.tokenLifetime {
                return cached
            }

            let header = try base64url(json: ["alg": "ES256", "kid": keyID])
            let now = Int(Date().timeIntervalSince1970)
            let claims = try base64url(json: ["iss": teamID, "iat": now])
            let signingInput = "\(header).\(claims)"

            guard let inputData = signingInput.data(using: .ascii) else {
                throw JWTError.encodingFailed
            }

            var error: Unmanaged<CFError>?
            guard let signature = SecKeyCreateSignature(
                privateKey,
                .ecdsaSignatureMessageX962SHA256,
                inputData as CFData,
                &error
            ) as Data? else {
                throw JWTError.signingFailed(error?.takeRetainedValue().localizedDescription ?? "Unknown")
            }

            let rawSignature = try Self.derToRaw(signature)
            let token = "\(signingInput).\(rawSignature.base64urlEncoded)"
            cachedToken = token
            cachedAt = Date()
            return token
        }
    }

    // MARK: - P8 Key Loading

    private static func loadP8Key(at path: String) throws -> SecKey {
        let expandedPath = NSString(string: path).expandingTildeInPath
        let content = try String(contentsOfFile: expandedPath, encoding: .utf8)

        let pemContent = content
            .replacingOccurrences(of: "-----BEGIN PRIVATE KEY-----", with: "")
            .replacingOccurrences(of: "-----END PRIVATE KEY-----", with: "")
            .replacingOccurrences(of: "\n", with: "")
            .replacingOccurrences(of: "\r", with: "")

        guard let keyData = Data(base64Encoded: pemContent) else {
            throw JWTError.invalidP8File
        }

        let attributes: [String: Any] = [
            kSecAttrKeyType as String: kSecAttrKeyTypeECSECPrimeRandom,
            kSecAttrKeyClass as String: kSecAttrKeyClassPrivate,
            kSecAttrKeySizeInBits as String: 256
        ]

        var error: Unmanaged<CFError>?
        guard let key = SecKeyCreateWithData(keyData as CFData, attributes as CFDictionary, &error) else {
            throw JWTError.keyCreationFailed(error?.takeRetainedValue().localizedDescription ?? "Unknown")
        }

        return key
    }

    // MARK: - JWT Encoding Helpers

    private func base64url(json: [String: Any]) throws -> String {
        let data = try JSONSerialization.data(withJSONObject: json, options: [.sortedKeys])
        return data.base64urlEncoded
    }

    static func derToRaw(_ derSignature: Data) throws -> Data {
        let bytes = [UInt8](derSignature)
        guard bytes.count > 2, bytes[0] == 0x30 else {
            throw JWTError.invalidSignature
        }

        var offset = 2
        // ES256 签名总长不超过 127 字节，不应出现长格式 DER 长度
        guard bytes[1] & 0x80 == 0 else {
            throw JWTError.invalidSignature
        }
        let sequenceLength = Int(bytes[1])
        guard sequenceLength == bytes.count - 2 else {
            throw JWTError.invalidSignature
        }

        guard offset + 1 < bytes.count, bytes[offset] == 0x02 else {
            throw JWTError.invalidSignature
        }

        offset += 1
        let rLengthByte = bytes[offset]
        guard rLengthByte & 0x80 == 0 else { throw JWTError.invalidSignature }
        let rLength = Int(rLengthByte)
        offset += 1
        guard offset + rLength <= bytes.count else {
            throw JWTError.invalidSignature
        }
        var r = Data(bytes[offset..<(offset + rLength)])
        offset += rLength

        guard offset + 1 < bytes.count, bytes[offset] == 0x02 else {
            throw JWTError.invalidSignature
        }

        offset += 1
        let sLengthByte = bytes[offset]
        guard sLengthByte & 0x80 == 0 else { throw JWTError.invalidSignature }
        let sLength = Int(sLengthByte)
        offset += 1
        guard offset + sLength <= bytes.count else {
            throw JWTError.invalidSignature
        }
        var s = Data(bytes[offset..<(offset + sLength)])

        while r.count < 32 { r.insert(0, at: 0) }
        while s.count < 32 { s.insert(0, at: 0) }
        if r.count > 32 { r = r.suffix(32) }
        if s.count > 32 { s = s.suffix(32) }

        return r + s
    }
}

// MARK: - Errors

enum JWTError: LocalizedError {
    case invalidP8File
    case keyCreationFailed(String)
    case encodingFailed
    case signingFailed(String)
    case invalidSignature

    var errorDescription: String? {
        switch self {
        case .invalidP8File: "无效的 .p8 文件格式"
        case .keyCreationFailed(let d): "密钥创建失败: \(d)"
        case .encodingFailed: "JWT 编码失败"
        case .signingFailed(let d): "签名失败: \(d)"
        case .invalidSignature: "签名格式解析失败"
        }
    }
}

// MARK: - Base64URL

extension Data {
    var base64urlEncoded: String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
