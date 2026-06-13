import Foundation
import os.log

enum UserSettings {

    private static let logger = Logger(subsystem: "com.jc.apns-client", category: "UserSettings")
    private static let configKey = "pushConfig"
    private static let certDisplayInfoKey = "certDisplayInfo"

    static func save(config: PushConfiguration, certificateDisplayInfo: CertificateDisplayInfo?) {
        let defaults = UserDefaults.standard

        if let info = certificateDisplayInfo,
           let data = try? JSONEncoder().encode(info) {
            defaults.set(data, forKey: certDisplayInfoKey)
        } else {
            defaults.removeObject(forKey: certDisplayInfoKey)
        }

        let sanitized = config
        do {
            let data = try JSONEncoder().encode(sanitized)
            defaults.set(data, forKey: configKey)
        } catch {
            logger.error("配置编码失败: \(error.localizedDescription)")
        }
    }

    static var lastCertificateDisplayInfo: CertificateDisplayInfo? {
        guard let data = UserDefaults.standard.data(forKey: certDisplayInfoKey) else { return nil }
        return try? JSONDecoder().decode(CertificateDisplayInfo.self, from: data)
    }

    static func restoreConfig() -> PushConfiguration? {
        guard let data = UserDefaults.standard.data(forKey: configKey) else { return nil }
        return try? JSONDecoder().decode(PushConfiguration.self, from: data)
    }

}
