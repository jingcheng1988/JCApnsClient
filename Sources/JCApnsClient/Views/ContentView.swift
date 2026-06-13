import SwiftUI

private struct ViewHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

struct ContentView: View {
    @State private var vm = PushViewModel()
    @State private var modeSelectorHeight: CGFloat = 0

    var body: some View {
        HStack(spacing: 0) {
            leftPanel
                .frame(minWidth: 420, idealWidth: 480)

            Divider()
                .padding(.vertical, 8)

            rightPanel
                .frame(minWidth: 300, idealWidth: 360)
        }
        .frame(minWidth: 780, minHeight: 620)
        .alert("错误", isPresented: $vm.showError) {
            Button("确定") {}
        } message: {
            Text(vm.errorMessage)
        }
        .sheet(isPresented: $vm.showSavePreset) {
            savePresetSheet
        }
    }

    // MARK: - Left Panel

    private var leftPanel: some View {
        VStack(spacing: 0) {
            modeSelector
            Divider().padding(.horizontal)
            AuthSectionView(vm: vm)
            Divider().padding(.horizontal)
            ConfigSectionView(vm: vm)
            Divider().padding(.horizontal)
            payloadSection
                .frame(maxHeight: .infinity)
            Divider().padding(.horizontal)
            ActionBarView(vm: vm)
        }
    }

    // MARK: - Mode Selector

    private var modeSelector: some View {
        Picker("", selection: Binding(
            get: { vm.config.mode },
            set: { vm.switchMode($0) }
        )) {
            ForEach(PushMode.allCases) { mode in
                Text(mode.label).tag(mode)
            }
        }
        .pickerStyle(.segmented)
        .padding()
        .background(
            GeometryReader { geo in
                Color.clear.preference(key: ViewHeightKey.self, value: geo.size.height)
            }
        )
        .onPreferenceChange(ViewHeightKey.self) { modeSelectorHeight = $0 }
    }

    // MARK: - Payload

    private var payloadSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label("Payload", systemImage: "doc.text")
                    .font(.headline)

                Spacer()

                if vm.config.mode == .apns {
                    Menu {
                        ForEach(PayloadTemplateName.allCases) { template in
                            Button(template.rawValue) {
                                vm.applyTemplate(template)
                            }
                        }
                    } label: {
                        Label("模板", systemImage: "doc.on.clipboard")
                            .font(.caption)
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                }

                Text(vm.payloadSizeDisplay)
                    .font(.system(.caption2, design: .monospaced))
                    .foregroundStyle(vm.isPayloadOversize ? .red : .secondary)

                if vm.isPayloadInjected {
                    Text("+注入")
                        .font(.system(.caption2, design: .monospaced))
                        .foregroundStyle(.orange)
                        .help("高级选项中有字段将被注入到 aps 字典")
                }

                Circle()
                    .fill(vm.isPayloadValid ? .green : .red)
                    .frame(width: 8, height: 8)
                    .help(vm.isPayloadValid ? "JSON 格式正确" : "JSON 格式错误")

                Button("格式化", action: vm.formatPayload)
                    .buttonStyle(.borderless)
                    .font(.caption)
            }
            .padding(.horizontal)
            .padding(.top, 8)

            PayloadEditorView(text: $vm.config.payload)
                .padding(.horizontal, 8)
                .padding(.bottom, 8)
        }
    }

    // MARK: - Right Panel

    private var rightPanel: some View {
        ResponseView(
            results: vm.filteredResults,
            searchText: $vm.historySearchText,
            onClear: vm.clearResults,
            headerMinHeight: modeSelectorHeight
        )
    }

    // MARK: - Save Preset Sheet

    private var savePresetSheet: some View {
        VStack(spacing: 16) {
            Text("保存预设")
                .font(.headline)

            TextField("预设名称", text: $vm.presetName)
                .textFieldStyle(.roundedBorder)
                .frame(width: 260)

            HStack {
                Button("取消") {
                    vm.showSavePreset = false
                    vm.presetName = ""
                }
                .keyboardShortcut(.cancelAction)

                Button("保存") {
                    vm.savePreset()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(vm.presetName.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(24)
        .frame(minWidth: 320)
    }
}
