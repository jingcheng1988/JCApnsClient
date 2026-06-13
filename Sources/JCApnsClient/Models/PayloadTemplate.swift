import Foundation

enum PayloadTemplateName: String, CaseIterable, Identifiable {
    case defaultAlert = "标准通知"
    case silent = "静默推送"
    case richMedia = "富媒体推送"
    case category = "分类操作"
    case clearBadge = "清除徽章"
    case customSound = "自定义声音"

    var id: String { rawValue }
}

enum PayloadTemplate {

    static var defaultAPNS: String {
        formatJSON([
            "aps": [
                "alert": "Hello from JCApnsClient",
                "sound": "default",
                "badge": 1
            ]
        ])
    }

    static var silent: String {
        formatJSON([
            "aps": [
                "content-available": 1
            ],
            "custom-key": "background-data"
        ])
    }

    static var richMedia: String {
        formatJSON([
            "aps": [
                "alert": [
                    "title": "富媒体通知",
                    "subtitle": "包含图片/视频",
                    "body": "请下拉查看详情"
                ],
                "mutable-content": 1,
                "sound": "default"
            ],
            "media-url": "https://example.com/image.jpg"
        ])
    }

    static var category: String {
        formatJSON([
            "aps": [
                "alert": [
                    "title": "新消息",
                    "body": "你收到一条新消息，是否回复？"
                ],
                "category": "MESSAGE_CATEGORY",
                "sound": "default"
            ]
        ])
    }

    static var clearBadge: String {
        formatJSON([
            "aps": [
                "badge": 0
            ]
        ])
    }

    static var customSound: String {
        formatJSON([
            "aps": [
                "alert": [
                    "title": "自定义声音",
                    "body": "使用自定义提示音"
                ],
                "sound": [
                    "critical": 0 as Int,
                    "name": "custom_sound.caf" as String,
                    "volume": 1.0 as Double
                ] as [String: Any]
            ]
        ])
    }

    static func payload(for template: PayloadTemplateName) -> String {
        switch template {
        case .defaultAlert: defaultAPNS
        case .silent: silent
        case .richMedia: richMedia
        case .category: category
        case .clearBadge: clearBadge
        case .customSound: customSound
        }
    }

    static func liveActivity(event: LiveActivityEvent) -> String {
        let timestamp = Int(Date().timeIntervalSince1970)

        switch event {
        case .start:
            return formatJSON([
                "aps": [
                    "timestamp": timestamp,
                    "event": "start",
                    "content-state": ["value": 0],
                    "alert": [
                        "title": "实时活动已启动",
                        "body": "正在追踪中..."
                    ],
                    "attributes-type": "YourAttributes",
                    "attributes": ["name": "示例"]
                ] as [String: Any]
            ])
        case .update:
            return formatJSON([
                "aps": [
                    "timestamp": timestamp,
                    "event": "update",
                    "content-state": ["value": 42],
                    "alert": [
                        "title": "活动已更新",
                        "body": "最新状态"
                    ]
                ] as [String: Any]
            ])
        case .end:
            return formatJSON([
                "aps": [
                    "timestamp": timestamp,
                    "event": "end",
                    "dismissal-date": timestamp + 3600,
                    "content-state": ["value": 100]
                ] as [String: Any]
            ])
        }
    }

    static func formatJSON(_ object: Any) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys]),
              let string = String(data: data, encoding: .utf8) else {
            assertionFailure("PayloadTemplate JSON 序列化失败")
            return "{}"
        }
        return string
    }
}
