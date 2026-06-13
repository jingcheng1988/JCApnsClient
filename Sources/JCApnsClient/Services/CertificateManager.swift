import Foundation
import Security

enum CertificateManager {

    // MARK: - OID Constants (Apple WWDR CPS)

    private static let developmentOID = "1.2.840.113635.100.6.3.1"
    private static let productionOID = "1.2.840.113635.100.6.3.2"
    private static let universalOID = "1.2.840.113635.100.6.3.6"

    // MARK: - Keychain Query

    private static func queryAllIdentities() -> [SecIdentity] {
        let query: [String: Any] = [
            kSecClass as String: kSecClassIdentity,
            kSecMatchLimit as String: kSecMatchLimitAll,
            kSecReturnRef as String: true
        ]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let identities = result as? [SecIdentity] else {
            return []
        }
        return identities
    }

    static func loadAPNSIdentities() -> [SecIdentity] {
        queryAllIdentities()
            .compactMap { identity -> (SecIdentity, String, CertificateType)? in
                guard let cert = copyCertificate(for: identity) else { return nil }
                let type = certificateType(from: cert)
                guard type != .invalid else { return nil }
                return (identity, certificateName(from: cert), type)
            }
            .sorted { $0.1 < $1.1 }
            .map(\.0)
    }

    static func findIdentity(byName name: String, type: CertificateType? = nil) -> SecIdentity? {
        queryAllIdentities().first { identity in
            guard let cert = copyCertificate(for: identity) else { return false }
            let certType = certificateType(from: cert)
            return certificateName(from: cert) == name
                && certType != .invalid
                && (type == nil || certType == type)
        }
    }

    static func buildCertificateInfo(for identity: SecIdentity) -> CertificateInfo {
        guard let cert = copyCertificate(for: identity) else {
            return CertificateInfo(identity: identity, name: "Unknown", type: .invalid, topics: [])
        }
        return CertificateInfo(
            identity: identity,
            name: certificateName(from: cert),
            type: certificateType(from: cert),
            topics: certificateTopics(from: cert)
        )
    }

    // MARK: - Certificate Extraction (single call per identity)

    private static func copyCertificate(for identity: SecIdentity) -> SecCertificate? {
        var certificate: SecCertificate?
        guard SecIdentityCopyCertificate(identity, &certificate) == errSecSuccess else { return nil }
        return certificate
    }

    // MARK: - Certificate Name

    static func certificateName(for identity: SecIdentity) -> String {
        guard let cert = copyCertificate(for: identity) else { return "Unknown" }
        return certificateName(from: cert)
    }

    private static func certificateName(from cert: SecCertificate) -> String {
        var commonName: CFString?
        SecCertificateCopyCommonName(cert, &commonName)
        return (commonName as String?) ?? "Unknown"
    }

    // MARK: - Certificate Type Detection

    private static func extensionValues(from cert: SecCertificate) -> [String: Any]? {
        let keys = [developmentOID, productionOID, universalOID] as CFArray
        return SecCertificateCopyValues(cert, keys, nil) as? [String: Any]
    }

    static func certificateType(for identity: SecIdentity) -> CertificateType {
        guard let cert = copyCertificate(for: identity) else { return .invalid }
        return certificateType(from: cert)
    }

    private static func certificateType(from cert: SecCertificate) -> CertificateType {
        guard let values = extensionValues(from: cert) else { return .invalid }
        if values[universalOID] != nil { return .universal }
        if values[developmentOID] != nil { return .development }
        if values[productionOID] != nil { return .production }
        return .invalid
    }

    // MARK: - Topics Extraction

    static func certificateTopics(for identity: SecIdentity) -> [String] {
        guard let cert = copyCertificate(for: identity) else { return [] }
        return certificateTopics(from: cert)
    }

    private static func certificateTopics(from cert: SecCertificate) -> [String] {
        let topics = universalTopics(from: cert)
        if !topics.isEmpty { return topics }
        if let uid = certificateUID(from: cert), !uid.isEmpty { return [uid] }
        return []
    }

    private static func universalTopics(from cert: SecCertificate) -> [String] {
        guard let values = extensionValues(from: cert),
              let topicEntry = values[universalOID] as? [String: Any],
              let topicArray = topicEntry["value"] as? [[String: Any]] else {
            return []
        }

        return topicArray.compactMap { item in
            guard let label = item["label"] as? String, label == "Data",
                  let value = item["value"] as? String else {
                return nil
            }
            return value
        }
    }

    private static func certificateUID(from cert: SecCertificate) -> String? {
        let uidOID = "0.9.2342.19200300.100.1.1" as CFString
        guard let values = SecCertificateCopyValues(cert, [uidOID] as CFArray, nil) as? [String: Any],
              let uidEntry = values["0.9.2342.19200300.100.1.1"] as? [String: Any],
              let uidValue = uidEntry["value"] as? String else {
            return nil
        }
        return uidValue
    }
}
