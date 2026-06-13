import SwiftUI
import AppKit

struct ResponseView: View {
    let results: [PushResult]
    @Binding var searchText: String
    let onClear: () -> Void
    var headerMinHeight: CGFloat = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider().padding(.horizontal)

            if !results.isEmpty {
                searchBar
                Divider().padding(.horizontal)
            }

            if results.isEmpty {
                emptyState
            } else {
                resultsList
            }
        }
    }

    private var header: some View {
        HStack {
            Label("推送记录", systemImage: "list.bullet.clipboard")
                .font(.headline)
            Spacer()
            if !results.isEmpty {
                Button("清空", systemImage: "trash", action: onClear)
                    .buttonStyle(.borderless)
                    .font(.caption)
            }
        }
        .padding()
        .frame(minHeight: headerMinHeight)
    }

    private var searchBar: some View {
        HStack {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.tertiary)
            TextField("搜索记录...", text: $searchText)
                .textFieldStyle(.plain)
            if !searchText.isEmpty {
                Button(action: { searchText = "" }) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 6)
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Spacer()
            Image(systemName: "paperplane")
                .font(.system(size: 36))
                .foregroundStyle(.quaternary)
            Text("尚无推送记录")
                .foregroundStyle(.secondary)
                .font(.subheadline)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var resultsList: some View {
        ScrollViewReader { proxy in
            List {
                ForEach(results) { result in
                    resultRow(result)
                        .id(result.id)
                        .contextMenu {
                            Button("复制详情") {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(result.copyableDetail, forType: .string)
                            }
                            if let apnsID = result.apnsID {
                                Button("复制 apns-id") {
                                    NSPasteboard.general.clearContents()
                                    NSPasteboard.general.setString(apnsID, forType: .string)
                                }
                            }
                        }
                }
            }
            .listStyle(.inset)
            .onChange(of: results.first?.id) {
                if let id = results.first?.id {
                    proxy.scrollTo(id, anchor: .top)
                }
            }
        }
    }

    private func resultRow(_ result: PushResult) -> some View {
        HStack(spacing: 10) {
            Image(systemName: result.isSuccess ? "checkmark.circle.fill" : "xmark.circle.fill")
                .foregroundStyle(result.isSuccess ? .green : .red)
                .font(.title3)

            VStack(alignment: .leading, spacing: 3) {
                Text(result.displayMessage)
                    .font(.system(.body, design: .monospaced))
                    .lineLimit(2)

                HStack(spacing: 6) {
                    Text(result.timestamp, style: .time)
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    infoBadge(result.environment.label,
                              color: result.environment == .production ? .green : .orange)

                    infoBadge(result.pushType.rawValue, color: .indigo)

                    Text(result.durationDisplay)
                        .font(.system(.caption2, design: .monospaced))
                        .foregroundStyle(result.duration > 5 ? .red : .secondary)
                }

                if !result.topic.isEmpty {
                    Text(result.topic)
                        .font(.system(.caption2, design: .monospaced))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                }

                if !result.payloadPreview.isEmpty {
                    Text(result.payloadPreview)
                        .font(.system(.caption2, design: .monospaced))
                        .foregroundStyle(.quaternary)
                        .lineLimit(1)
                }

                if let token = result.token, !token.isEmpty {
                    Text(token)
                        .font(.system(.caption2, design: .monospaced))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .textSelection(.enabled)
                }
            }
        }
        .padding(.vertical, 5)
    }

    private func infoBadge(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.caption2)
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .background(color.opacity(0.15))
            .clipShape(Capsule())
    }

}
