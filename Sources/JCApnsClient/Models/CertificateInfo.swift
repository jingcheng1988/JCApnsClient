import Foundation
import Security

enum CertificateType: String, Codable {
    case development = "Development"
    case production = "Production"
    case universal = "Universal"
    case invalid = "Invalid"

    var suggestedEnvironment: APNSEnvironment {
        switch self {
        case .development: .sandbox
        case .production: .production
        case .universal: .sandbox
        case .invalid: .sandbox
        }
    }

    var canSwitchEnvironment: Bool {
        self == .universal
    }
}

struct CertificateInfo {
    let identity: SecIdentity?
    let name: String
    let type: CertificateType
    let topics: [String]

    var displayInfo: CertificateDisplayInfo {
        CertificateDisplayInfo(name: name, type: type, topics: topics)
    }
}

struct CertificateDisplayInfo: Codable, Equatable {
    let name: String
    let type: CertificateType
    let topics: [String]

    func asCertificateInfo() -> CertificateInfo {
        CertificateInfo(identity: nil, name: name, type: type, topics: topics)
    }
}
