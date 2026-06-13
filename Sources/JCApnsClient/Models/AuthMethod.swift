import Foundation

enum AuthMode: String, CaseIterable, Identifiable, Codable {
    case certificate
    case jwt

    var id: String { rawValue }

    var label: String {
        switch self {
        case .certificate: "证书"
        case .jwt: "JWT (.p8)"
        }
    }

    init(from decoder: Decoder) throws {
        let value = try decoder.singleValueContainer().decode(String.self)
        switch value {
        case "certificate", "证书": self = .certificate
        case "jwt", "JWT (.p8)": self = .jwt
        default: self = .certificate
        }
    }
}

struct JWTConfig: Equatable, Codable {
    var keyID = ""
    var teamID = ""
    var p8FilePath = ""

    var isValid: Bool {
        !keyID.isEmpty && !teamID.isEmpty && !p8FilePath.isEmpty
    }
}
