import Testing
import Foundation
@testable import JCApnsClient

@Suite("PayloadTemplate", .serialized)
struct PayloadTemplateTests {

    private func parseJSON(_ string: String) -> [String: Any]? {
        guard let data = string.data(using: .utf8) else { return nil }
        return try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    }

    private func aps(_ string: String) -> [String: Any]? {
        parseJSON(string)?["aps"] as? [String: Any]
    }

    @Test("默认模板包含 alert/sound/badge")
    func defaultTemplate() {
        let payload = PayloadTemplate.defaultAPNS
        let a = aps(payload)
        #expect(a?["alert"] as? String == "Hello from JCApnsClient")
        #expect(a?["sound"] as? String == "default")
        #expect(a?["badge"] as? Int == 1)
    }

    @Test("静默推送模板包含 content-available")
    func silentTemplate() {
        let payload = PayloadTemplate.silent
        let a = aps(payload)
        #expect(a?["content-available"] as? Int == 1)
        #expect(a?["alert"] == nil)
    }

    @Test("静默推送模板包含自定义字段")
    func silentTemplateCustomKey() {
        let payload = PayloadTemplate.silent
        let root = parseJSON(payload)
        #expect(root?["custom-key"] as? String == "background-data")
    }

    @Test("富媒体模板包含 mutable-content")
    func richMediaTemplate() {
        let payload = PayloadTemplate.richMedia
        let a = aps(payload)
        #expect(a?["mutable-content"] as? Int == 1)
        let alert = a?["alert"] as? [String: Any]
        #expect(alert?["title"] as? String == "富媒体通知")
        #expect(alert?["subtitle"] as? String != nil)
        #expect(a?["sound"] as? String == "default")
    }

    @Test("富媒体模板包含 media-url")
    func richMediaURL() {
        let payload = PayloadTemplate.richMedia
        let root = parseJSON(payload)
        #expect(root?["media-url"] as? String != nil)
    }

    @Test("分类模板包含 category")
    func categoryTemplate() {
        let payload = PayloadTemplate.category
        let a = aps(payload)
        #expect(a?["category"] as? String == "MESSAGE_CATEGORY")
    }

    @Test("清除徽章模板 badge 为 0")
    func clearBadgeTemplate() {
        let payload = PayloadTemplate.clearBadge
        let a = aps(payload)
        #expect(a?["badge"] as? Int == 0)
    }

    @Test("自定义声音模板 sound 为对象")
    func customSoundTemplate() {
        let payload = PayloadTemplate.customSound
        let a = aps(payload)
        let sound = a?["sound"] as? [String: Any]
        #expect(sound?["name"] as? String == "custom_sound.caf")
        #expect(sound?["critical"] as? Int == 0)
        #expect(sound?["volume"] as? Double == 1.0)
    }

    @Test("所有模板均为合法 JSON")
    func allTemplatesValidJSON() {
        for template in PayloadTemplateName.allCases {
            let payload = PayloadTemplate.payload(for: template)
            #expect(parseJSON(payload) != nil, "模板 \(template.rawValue) 不是合法 JSON")
        }
    }

    @Test("LiveActivity 模板包含 timestamp 和 event")
    func liveActivityTemplates() {
        for event in LiveActivityEvent.allCases {
            let payload = PayloadTemplate.liveActivity(event: event)
            let a = aps(payload)
            #expect(a?["timestamp"] != nil)
            #expect(a?["event"] as? String == event.rawValue)
        }
    }

    @Test("LiveActivity end 事件包含 dismissal-date")
    func liveActivityEndDismissalDate() {
        let payload = PayloadTemplate.liveActivity(event: .end)
        let a = aps(payload)
        let timestamp = a?["timestamp"] as? Int
        let dismissal = a?["dismissal-date"] as? Int
        #expect(timestamp != nil)
        #expect(dismissal != nil)
        if let t = timestamp, let d = dismissal {
            #expect(d > t)
        }
    }

    @Test("LiveActivity start 事件包含 attributes")
    func liveActivityStartAttributes() {
        let payload = PayloadTemplate.liveActivity(event: .start)
        let a = aps(payload)
        #expect(a?["attributes-type"] as? String == "YourAttributes")
        #expect(a?["attributes"] != nil)
        let alert = a?["alert"] as? [String: Any]
        #expect(alert?["title"] as? String != nil)
    }
}
