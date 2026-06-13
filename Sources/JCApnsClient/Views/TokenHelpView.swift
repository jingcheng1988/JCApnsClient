import SwiftUI

struct TokenHelpView: View {
    let mode: PushMode

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: icon)
                .font(.headline)

            Text(description)
                .font(.callout)
                .foregroundStyle(.secondary)

            Divider()

            Text("获取方式")
                .font(.subheadline)
                .fontWeight(.medium)

            Text(codeSnippet)
                .font(.system(.caption, design: .monospaced))
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.quaternary)
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .textSelection(.enabled)

            if mode == .liveActivity {
                Divider()

                Label("注意", systemImage: "exclamationmark.triangle")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundStyle(.orange)

                Text("每个 Live Activity 实例有独立的 Push Token，活动结束后 Token 即失效。Token 也可能在活动生命周期中发生变化，需监听 pushTokenUpdates。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .frame(width: 380)
    }

    private var title: String {
        switch mode {
        case .apns: "Device Token"
        case .liveActivity: "Activity Push Token"
        }
    }

    private var icon: String {
        switch mode {
        case .apns: "iphone"
        case .liveActivity: "livephoto"
        }
    }

    private var description: String {
        switch mode {
        case .apns:
            "标识一台设备的推送地址，由系统在注册远程通知时返回。通常为 64 位十六进制字符串。"
        case .liveActivity:
            "标识一个 Live Activity 实例的推送地址，由 ActivityKit 在启动活动后返回。每个活动实例拥有独立的 Token。"
        }
    }

    private var codeSnippet: String {
        switch mode {
        case .apns:
            """
            // AppDelegate
            func application(
                _ application: UIApplication,
                didRegisterForRemoteNotificationsWithDeviceToken
                    deviceToken: Data
            ) {
                let token = deviceToken.map {
                    String(format: "%02.2hhx", $0)
                }.joined()
                print("Device Token: \\(token)")
            }
            """
        case .liveActivity:
            """
            // 启动 Live Activity 后获取 Push Token
            let activity = try Activity<MyAttributes>.request(
                attributes: attributes,
                content: initialContent,
                pushType: .token
            )

            // 监听 Token
            for await tokenData in activity.pushTokenUpdates {
                let token = tokenData.map {
                    String(format: "%02.2hhx", $0)
                }.joined()
                print("Activity Push Token: \\(token)")
            }
            """
        }
    }
}
