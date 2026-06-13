import SwiftUI
import AppKit

struct PayloadEditorView: NSViewRepresentable {
    @Binding var text: String

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSTextView.scrollableTextView()
        guard let textView = scrollView.documentView as? NSTextView else { return scrollView }

        textView.font = .monospacedSystemFont(ofSize: 13, weight: .regular)
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isRichText = false
        textView.allowsUndo = true
        textView.usesFindBar = true

        textView.textContainerInset = NSSize(width: 8, height: 8)
        textView.backgroundColor = .textBackgroundColor

        textView.delegate = context.coordinator
        textView.string = text
        context.coordinator.applyHighlighting(to: textView)

        return scrollView
    }

    func updateNSView(_ nsView: NSScrollView, context: Context) {
        guard let textView = nsView.documentView as? NSTextView else { return }
        if textView.string != text {
            let previousLocation = textView.selectedRange().location
            textView.string = text
            context.coordinator.applyHighlighting(to: textView)
            let newLength = (textView.string as NSString).length
            let clamped = min(previousLocation, newLength)
            textView.setSelectedRange(NSRange(location: clamped, length: 0))
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text)
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var text: Binding<String>
        private var isUpdating = false

        init(text: Binding<String>) {
            self.text = text
        }

        func textDidChange(_ notification: Notification) {
            guard !isUpdating, let textView = notification.object as? NSTextView else { return }
            text.wrappedValue = textView.string
            applyHighlighting(to: textView)
        }

        func applyHighlighting(to textView: NSTextView) {
            guard !isUpdating, let storage = textView.textStorage else { return }
            isUpdating = true
            defer { isUpdating = false }
            let source = storage.string
            let fullRange = NSRange(location: 0, length: storage.length)

            let defaultColor = NSColor.textColor
            let defaultFont = NSFont.monospacedSystemFont(ofSize: 13, weight: .regular)

            storage.beginEditing()
            storage.addAttribute(.foregroundColor, value: defaultColor, range: fullRange)
            storage.addAttribute(.font, value: defaultFont, range: fullRange)

            JSONHighlighter.highlight(source: source) { range, kind in
                let color: NSColor = switch kind {
                case .key: .systemBlue
                case .string: .systemOrange
                case .number: .systemPurple
                case .keyword: .systemTeal
                }
                storage.addAttribute(.foregroundColor, value: color, range: range)
            }

            storage.endEditing()
        }
    }
}

// MARK: - JSON Syntax Highlighter

enum JSONTokenKind {
    case key, string, number, keyword
}

enum JSONHighlighter {

    private static let stringRegex = makeRegex("\"(?:[^\"\\\\]|\\\\.)*\"")
    private static let numberRegex = makeRegex("(?<=[:,\\[\\s])-?(?:0|[1-9]\\d*)(?:\\.\\d+)?(?:[eE][+-]?\\d+)?")
    private static let keywordRegex = makeRegex("\\b(true|false|null)\\b")

    private static func makeRegex(_ pattern: String) -> NSRegularExpression {
        guard let regex = try? NSRegularExpression(pattern: pattern) else {
            fatalError("Invalid regex pattern: \(pattern)")
        }
        return regex
    }

    static func highlight(source: String, apply: (NSRange, JSONTokenKind) -> Void) {
        let nsSource = source as NSString
        let length = nsSource.length
        guard length > 0 else { return }

        let fullRange = NSRange(location: 0, length: length)

        for match in stringRegex.matches(in: source, range: fullRange) {
            let range = match.range
            let afterEnd = range.location + range.length
            var isKey = false
            if afterEnd < length {
                var idx = afterEnd
                while idx < length {
                    let ch = nsSource.character(at: idx)
                    if ch == 0x20 || ch == 0x09 || ch == 0x0A || ch == 0x0D {
                        idx += 1
                        continue
                    }
                    isKey = (ch == 0x3A) // ':'
                    break
                }
            }
            apply(range, isKey ? .key : .string)
        }

        for match in numberRegex.matches(in: source, range: fullRange) {
            apply(match.range, .number)
        }

        for match in keywordRegex.matches(in: source, range: fullRange) {
            apply(match.range, .keyword)
        }
    }
}
