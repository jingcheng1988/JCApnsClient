import Foundation
import os.log

struct Preset: Codable, Identifiable, Equatable {
    let id: UUID
    var name: String
    var config: PushConfiguration
    var certificateDisplayInfo: CertificateDisplayInfo?
    var createdAt: Date

    init(name: String, config: PushConfiguration, certificateDisplayInfo: CertificateDisplayInfo? = nil) {
        self.id = UUID()
        self.name = name
        self.config = config
        self.certificateDisplayInfo = certificateDisplayInfo
        self.createdAt = Date()
    }
}

enum PresetStore {

    private static let logger = Logger(subsystem: "com.jc.apns-client", category: "PresetStore")

    private static var fileURL: URL? {
        guard let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        let dir = appSupport.appendingPathComponent("JCApnsClient", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("presets.json")
    }

    static func load() -> [Preset] {
        guard let url = fileURL, let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([Preset].self, from: data)) ?? []
    }

    static func save(_ presets: [Preset]) {
        guard let url = fileURL else { return }
        do {
            let data = try JSONEncoder().encode(presets)
            try data.write(to: url, options: .atomic)
            try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        } catch {
            logger.error("保存失败: \(error.localizedDescription)")
        }
    }
}
