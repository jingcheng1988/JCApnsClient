import SwiftUI
import SecurityInterface
import UniformTypeIdentifiers

struct AuthSectionView: View {
    @Bindable var vm: PushViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("认证", systemImage: "lock.shield")
                    .font(.headline)
                Spacer()
                Picker("", selection: Binding(
                    get: { vm.config.authMode },
                    set: { vm.switchAuthMode($0) }
                )) {
                    ForEach(AuthMode.allCases) { mode in
                        Text(mode.label).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 180)
            }

            if vm.config.authMode == .certificate {
                certificateRow
            } else {
                jwtConfigRow
            }
        }
        .padding()
    }

    private var certificateRow: some View {
        HStack {
            Button(action: selectCertificate) {
                Label("选择证书", systemImage: "person.badge.key")
            }

            Spacer()

            Text(vm.certificateDisplayName)
                .foregroundStyle(vm.certificateInfo == nil ? .secondary : .primary)
                .lineLimit(1)

            if let type = vm.certificateInfo?.type, type != .invalid {
                certificateTypeBadge(type)
            }
        }
    }

    private var jwtConfigRow: some View {
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                TextField("Key ID", text: $vm.config.jwtConfig.keyID)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 140)
                TextField("Team ID", text: $vm.config.jwtConfig.teamID)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 140)
            }

            HStack {
                TextField("P8 文件路径", text: $vm.config.jwtConfig.p8FilePath)
                    .textFieldStyle(.roundedBorder)

                Button("选择") {
                    let panel = NSOpenPanel()
                    let p8Type = UTType(filenameExtension: "p8")
                        ?? UTType(tag: "p8", tagClass: .filenameExtension, conformingTo: nil)
                        ?? .data
                    panel.allowedContentTypes = [p8Type]
                    panel.canChooseDirectories = false
                    if panel.runModal() == .OK, let url = panel.url {
                        vm.config.jwtConfig.p8FilePath = url.path
                    }
                }

                Button("应用") {
                    vm.applyJWTConfig()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .disabled(!vm.config.jwtConfig.isValid)
            }
        }
        .font(.system(.body, design: .monospaced))
    }

    private func selectCertificate() {
        let identities = vm.loadAPNSIdentities()

        guard !identities.isEmpty else {
            vm.showErrorAlert("钥匙串中未找到 APNs 推送证书")
            return
        }

        let panel = SFChooseIdentityPanel()
        panel.setAlternateButtonTitle("Cancel")

        let nsIdentities = identities.map { $0 as Any }

        let returnCode = panel.runModal(
            forIdentities: nsIdentities,
            message: "选择用于推送通知的证书：\n(由 Apple 在 Provisioning Portal 中签发)"
        )

        // identity() 遵循 Get Rule，返回的引用无需调用方释放
        guard returnCode == NSApplication.ModalResponse.OK.rawValue,
              let identity = panel.identity()?.takeUnretainedValue() else { return }

        vm.applyCertificateByIdentity(identity)
    }

    private func certificateTypeBadge(_ type: CertificateType) -> some View {
        Text(type.rawValue)
            .font(.caption)
            .fontWeight(.medium)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background {
                switch type {
                case .development: Color.orange.opacity(0.2)
                case .production: Color.green.opacity(0.2)
                case .universal: Color.blue.opacity(0.2)
                case .invalid: Color.red.opacity(0.2)
                }
            }
            .clipShape(Capsule())
    }
}
