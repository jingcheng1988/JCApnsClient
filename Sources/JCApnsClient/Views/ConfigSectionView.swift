import SwiftUI

struct ConfigSectionView: View {
    @Bindable var vm: PushViewModel
    @State private var showTokenHelp = false
    @State private var showAdvanced = false

    var body: some View {
        Form {
            TextField(text: $vm.config.token) {
                HStack(spacing: 4) {
                    Text(vm.config.mode == .liveActivity ? "Push Token" : "Device Token")
                    Button(action: { showTokenHelp.toggle() }) {
                        Image(systemName: "questionmark.circle")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                    .popover(isPresented: $showTokenHelp, arrowEdge: .bottom) {
                        TokenHelpView(mode: vm.config.mode)
                    }
                }
            }
            .textFieldStyle(.roundedBorder)
            .font(.system(.body, design: .monospaced))

            if !vm.availableTopics.isEmpty {
                Picker("Topic", selection: $vm.config.topic) {
                    ForEach(vm.availableTopics, id: \.self) { topic in
                        Text(topic).tag(topic)
                    }
                }
            } else {
                TextField("Topic (Bundle ID)", text: $vm.config.topic)
                    .textFieldStyle(.roundedBorder)
            }

            if vm.config.mode == .liveActivity {
                LabeledContent("实际 Topic") {
                    Text(vm.effectiveTopicDisplay)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.secondary)
                }

                Picker("事件类型", selection: Binding(
                    get: { vm.config.liveActivityEvent },
                    set: { vm.switchLiveActivityEvent($0) }
                )) {
                    ForEach(LiveActivityEvent.allCases) { event in
                        Text(event.label).tag(event)
                    }
                }
            } else {
                Picker("Push Type", selection: $vm.config.pushType) {
                    ForEach(APNSPushType.allCases) { type in
                        Text(type.rawValue).tag(type)
                    }
                }
            }

            Picker("Priority", selection: $vm.config.priority) {
                ForEach(APNSPriority.allCases) { priority in
                    Text(priority.label).tag(priority)
                }
            }

            Picker("Environment", selection: $vm.config.environment) {
                ForEach(APNSEnvironment.allCases) { env in
                    Text(env.label).tag(env)
                }
            }
            .disabled(!vm.canSwitchEnvironment)

            TextField("Collapse ID", text: $vm.config.collapseID)
                .textFieldStyle(.roundedBorder)

            DisclosureGroup("高级选项", isExpanded: $showAdvanced) {
                HStack {
                    Text("apns-expiration")
                        .font(.system(.caption, design: .monospaced))
                        .lineLimit(1)
                        .fixedSize()
                    Spacer()
                    TextField("", text: Binding(
                        get: { vm.config.expiration.map { "\($0)" } ?? "" },
                        set: { text in
                            if text.isEmpty {
                                vm.config.expiration = nil
                            } else if let v = Int(text), v >= 0 {
                                vm.config.expiration = v
                            }
                        }
                    ), prompt: Text("秒 (0=立即)").font(.caption2).foregroundStyle(.quaternary))
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 200)
                }

                HStack {
                    Text("apns-id")
                        .font(.system(.caption, design: .monospaced))
                    Spacer()
                    TextField("", text: Binding(
                        get: { vm.config.apnsID ?? "" },
                        set: { vm.config.apnsID = $0.isEmpty ? nil : $0 }
                    ), prompt: Text("UUID (可选)").font(.caption2).foregroundStyle(.quaternary))
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 200)
                }

                HStack {
                    Text("interruption-level")
                        .font(.system(.caption, design: .monospaced))
                    Spacer()
                    Picker("", selection: Binding(
                        get: { vm.config.interruptionLevel },
                        set: { vm.config.interruptionLevel = $0 }
                    )) {
                        Text("不设置").tag(Optional<APNSInterruptionLevel>.none)
                        ForEach(APNSInterruptionLevel.allCases) { level in
                            Text(level.rawValue).tag(Optional(level))
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .frame(width: 200, alignment: .trailing)
                }

                HStack {
                    Text("thread-id")
                        .font(.system(.caption, design: .monospaced))
                    Spacer()
                    TextField("", text: $vm.config.threadID, prompt: Text("通知分组 ID").font(.caption2).foregroundStyle(.quaternary))
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 200)
                }

                HStack {
                    Text("relevance-score")
                        .font(.system(.caption, design: .monospaced))
                    Spacer()
                    TextField("", text: Binding(
                        get: {
                            guard let score = vm.config.relevanceScore else { return "" }
                            return String(format: "%g", score)
                        },
                        set: { text in
                            if text.isEmpty {
                                vm.config.relevanceScore = nil
                            } else if let v = Double(text) {
                                vm.config.relevanceScore = min(max(v, 0.0), 1.0)
                            }
                        }
                    ), prompt: Text("0.0 ~ 1.0").font(.caption2).foregroundStyle(.quaternary))
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 200)
                }
            }
        }
        .formStyle(.grouped)
    }
}
