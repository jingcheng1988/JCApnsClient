import SwiftUI

struct ActionBarView: View {
    @Bindable var vm: PushViewModel

    var body: some View {
        HStack {
            presetMenu

            if vm.config.mode == .liveActivity {
                Text("apns-push-type: liveactivity")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button(action: vm.sendPush) {
                if vm.isSending {
                    ProgressView()
                        .controlSize(.small)
                        .padding(.trailing, 4)
                }
                Text(vm.isSending ? "发送中..." : "发送推送 ⌘↩")
            }
            .keyboardShortcut(.return, modifiers: .command)
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .frame(minWidth: 140)
            .disabled(!vm.canPush)
        }
        .padding()
    }

    private var presetMenu: some View {
        Menu {
            Button("保存当前配置...") {
                vm.showSavePreset = true
            }

            if !vm.presets.isEmpty {
                Divider()

                ForEach(vm.presets) { preset in
                    Button(preset.name) {
                        vm.loadPreset(preset)
                    }
                }

                Divider()

                Menu("删除预设") {
                    ForEach(vm.presets) { preset in
                        Button(preset.name, role: .destructive) {
                            vm.deletePreset(preset)
                        }
                    }
                }
            }
        } label: {
            Label("预设", systemImage: "star")
                .font(.caption)
        }
        .menuStyle(.borderlessButton)
        .frame(width: 65)
    }
}
