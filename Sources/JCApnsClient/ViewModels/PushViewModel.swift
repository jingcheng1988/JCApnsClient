import SwiftUI

@MainActor
@Observable
final class PushViewModel {
    var config = PushConfiguration()
    var certificateInfo: CertificateInfo?
    var pushResults: [PushResult] = []

    var isSending = false
    var showError = false
    var errorMessage = ""

    // Presets
    var presets: [Preset] = []
    var showSavePreset = false
    var presetName = ""

    // History search
    var historySearchText = ""

    private var pusher: APNSPusher?
    private var pushTask: Task<Void, Never>?

    // MARK: - Init

    init() {
        presets = PresetStore.load()
        restoreLastSession()
    }

    // MARK: - Computed

    var canPush: Bool {
        guard !config.token.isEmpty && !isSending else { return false }
        if config.authMode == .jwt {
            return pusher != nil
        } else {
            // Certificate mode: allow push attempt even before pusher is built;
            // sendPush will lazily load the identity (triggering keychain prompt only then)
            return certificateInfo != nil
        }
    }

    var certificateDisplayName: String {
        certificateInfo?.name ?? "未选择证书"
    }

    var availableTopics: [String] {
        certificateInfo?.topics ?? []
    }

    var canSwitchEnvironment: Bool {
        certificateInfo?.type.canSwitchEnvironment ?? true
    }

    var effectiveTopicDisplay: String {
        config.effectiveTopic.isEmpty ? "—" : config.effectiveTopic
    }

    var payloadSizeDisplay: String {
        let size = config.payloadSize
        let max = config.payloadMaxSize
        return "\(size) / \(max) bytes"
    }

    var isPayloadOversize: Bool {
        config.payloadSize > config.payloadMaxSize
    }

    var isPayloadInjected: Bool {
        config.interruptionLevel != nil || !config.threadID.isEmpty || config.relevanceScore != nil
    }

    var filteredResults: [PushResult] {
        guard !historySearchText.isEmpty else { return pushResults }
        let query = historySearchText.lowercased()
        return pushResults.filter { result in
            result.displayMessage.lowercased().contains(query)
            || (result.token?.lowercased().contains(query) ?? false)
            || (result.apnsID?.lowercased().contains(query) ?? false)
            || result.topic.lowercased().contains(query)
            || result.payloadPreview.lowercased().contains(query)
            || result.pushType.rawValue.lowercased().contains(query)
        }
    }

    // MARK: - Mode Switching

    func switchMode(_ mode: PushMode) {
        guard config.mode != mode else { return }
        config.mode = mode

        switch mode {
        case .apns:
            config.pushType = .alert
            config.payload = PayloadTemplate.defaultAPNS
        case .liveActivity:
            config.liveActivityEvent = .update
            config.payload = PayloadTemplate.liveActivity(event: .update)
        }

        saveSettings()
    }

    func switchLiveActivityEvent(_ event: LiveActivityEvent) {
        config.liveActivityEvent = event
        config.payload = PayloadTemplate.liveActivity(event: event)
        saveSettings()
    }

    func applyTemplate(_ template: PayloadTemplateName) {
        config.payload = PayloadTemplate.payload(for: template)
    }

    // MARK: - Auth Mode Switching

    func switchAuthMode(_ mode: AuthMode) {
        guard config.authMode != mode else { return }
        config.authMode = mode
        pusher?.invalidate()
        pusher = nil
        if mode == .jwt {
            certificateInfo = nil
        }
        saveSettings()
    }

    func applyJWTConfig(save: Bool = true) {
        guard config.jwtConfig.isValid else { return }

        do {
            let provider = try JWTProvider(
                keyID: config.jwtConfig.keyID,
                teamID: config.jwtConfig.teamID,
                p8FilePath: config.jwtConfig.p8FilePath
            )
            if let pusher {
                pusher.updateJWTProvider(provider)
            } else {
                pusher = APNSPusher(jwtProvider: provider)
            }
            if save { saveSettings() }
        } catch {
            showErrorAlert(error.localizedDescription)
        }
    }

    // MARK: - Certificate

    func loadAPNSIdentities() -> [SecIdentity] {
        CertificateManager.loadAPNSIdentities()
    }

    func applyCertificateByIdentity(_ identity: SecIdentity) {
        applyCertificate(identity)
        saveSettings()
    }

    // MARK: - Push

    func sendPush() {
        guard !isSending else { return }

        if config.authMode == .certificate && pusher == nil {
            guard let info = certificateInfo else {
                showErrorAlert("未选择推送证书，请先选择证书")
                return
            }
            guard let identity = CertificateManager.findIdentity(byName: info.name, type: info.type) else {
                showErrorAlert("未找到证书「\(info.name)」，请重新选择")
                return
            }
            pusher = APNSPusher(identity: identity)
        }

        guard let pusher else { return }

        isSending = true
        saveSettings()

        pushTask?.cancel()
        pushTask = Task {
            defer { isSending = false }
            do {
                let result = try await pusher.push(configuration: config)
                guard !Task.isCancelled else { return }
                pushResults.insert(result, at: 0)
                if pushResults.count > 200 {
                    pushResults.removeLast(pushResults.count - 200)
                }
            } catch is CancellationError {
                return
            } catch {
                guard !Task.isCancelled else { return }
                showErrorAlert(error.localizedDescription)
            }
        }
    }

    func clearResults() {
        pushResults.removeAll()
    }

    // MARK: - Payload

    func formatPayload() {
        guard let data = config.payload.data(using: .utf8) else { return }
        guard let json = try? JSONSerialization.jsonObject(with: data) else {
            showErrorAlert("Payload 不是有效的 JSON，无法格式化")
            return
        }
        guard let formatted = try? JSONSerialization.data(withJSONObject: json, options: [.prettyPrinted, .sortedKeys]),
              let string = String(data: formatted, encoding: .utf8) else {
            return
        }
        config.payload = string
    }

    var isPayloadValid: Bool {
        guard let data = config.payload.data(using: .utf8) else { return false }
        return (try? JSONSerialization.jsonObject(with: data)) != nil
    }

    // MARK: - Presets

    func savePreset() {
        guard !presetName.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        var sanitized = config
        sanitized.token = ""
        sanitized.jwtConfig = JWTConfig()
        let preset = Preset(
            name: presetName.trimmingCharacters(in: .whitespaces),
            config: sanitized,
            certificateDisplayInfo: certificateInfo?.displayInfo
        )
        presets.insert(preset, at: 0)
        if presets.count > 50 {
            presets = Array(presets.prefix(50))
        }
        PresetStore.save(presets)
        presetName = ""
        showSavePreset = false
    }

    func loadPreset(_ preset: Preset) {
        let currentToken = config.token
        let currentJWTConfig = config.jwtConfig

        config = preset.config
        config.token = currentToken
        config.jwtConfig = currentJWTConfig

        pusher?.invalidate()
        pusher = nil

        if config.authMode == .jwt && config.jwtConfig.isValid {
            applyJWTConfig(save: false)
        } else if config.authMode == .certificate {
            let displayInfo = preset.certificateDisplayInfo ?? UserSettings.lastCertificateDisplayInfo
            if let displayInfo,
               let identity = CertificateManager.findIdentity(byName: displayInfo.name, type: displayInfo.type) {
                applyCertificate(identity)
            } else {
                certificateInfo = nil
                showErrorAlert("未找到可用的推送证书，请重新选择")
            }
        }
        saveSettings()
    }

    func deletePreset(_ preset: Preset) {
        presets.removeAll { $0.id == preset.id }
        PresetStore.save(presets)
    }

    // MARK: - Private

    private func applyCertificate(_ identity: SecIdentity) {
        let info = CertificateManager.buildCertificateInfo(for: identity)
        certificateInfo = info

        if !info.type.canSwitchEnvironment {
            config.environment = info.type.suggestedEnvironment
        }

        if let firstTopic = info.topics.first,
           config.topic.isEmpty || !info.topics.contains(config.topic) {
            config.topic = firstTopic
        }

        if let pusher {
            pusher.updateIdentity(identity)
        } else {
            pusher = APNSPusher(identity: identity)
        }
    }

    private func saveSettings() {
        UserSettings.save(config: config, certificateDisplayInfo: certificateInfo?.displayInfo)
    }

    private func restoreLastSession() {
        guard let saved = UserSettings.restoreConfig() else { return }
        config = saved

        if let displayInfo = UserSettings.lastCertificateDisplayInfo {
            certificateInfo = displayInfo.asCertificateInfo()
            if !displayInfo.type.canSwitchEnvironment {
                config.environment = displayInfo.type.suggestedEnvironment
            }
        }

        if config.authMode == .jwt && config.jwtConfig.isValid {
            applyJWTConfig(save: false)
        }
    }

    func showErrorAlert(_ message: String) {
        errorMessage = message
        showError = true
    }
}
