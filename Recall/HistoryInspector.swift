import SwiftUI

struct HistoryInspector: View {
    let prompt: Prompt
    @Environment(PromptStore.self) private var store

    var body: some View {
        @Bindable var store = store
        let versions = store.versions(of: prompt)
        let hasLiveChanges = store.hasUncheckpointedChanges(prompt)

        List(selection: $store.selectedVersionID) {
            Section {
                if hasLiveChanges {
                    CurrentRow()
                        .tag(nil as UUID?)
                }
                ForEach(Array(versions.enumerated()), id: \.element.uuid) { index, version in
                    VersionRow(
                        version: version,
                        isCurrent: index == 0 && !hasLiveChanges
                    )
                    .tag(Optional(version.uuid))
                    .contextMenu {
                        if index > 0 || hasLiveChanges {
                            Button("Restore This Version") { store.restore(version, of: prompt) }
                        }
                    }
                }
            } header: {
                Text("History")
            } footer: {
                if versions.isEmpty {
                    Text("Recall saves a version when you leave a prompt and each time Claude improves it.")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .listStyle(.sidebar)
        .scrollContentBackground(.hidden)
        .inspectorColumnWidth(min: 220, ideal: 250, max: 340)
    }
}

private struct CurrentRow: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Current")
                .font(.subheadline.weight(.semibold))
            Text("Latest edits")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 3)
    }
}

private struct VersionRow: View {
    let version: PromptVersion
    let isCurrent: Bool

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: version.origin.systemImage)
                .font(.caption)
                .foregroundStyle(version.origin == .improved ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                .frame(width: 14)
            VStack(alignment: .leading, spacing: 2) {
                Text(version.createdAt.historyLabel)
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                Text(isCurrent ? String(localized: "\(version.origin.label) · Current") : version.origin.label)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 3)
        .accessibilityElement(children: .combine)
    }
}

struct VersionDiffView: View {
    let prompt: Prompt
    let version: PromptVersion
    let horizontalInset: CGFloat
    @Environment(PromptStore.self) private var store

    var body: some View {
        let diff = TextDiff(from: version.text, to: prompt.text)
        let isLatest = store.versions(of: prompt).first?.uuid == version.uuid

        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(version.title.isEmpty ? String(localized: "Untitled") : version.title)
                        .font(.headline)
                        .foregroundStyle(.secondary)
                    Text(summary(diff))
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .monospacedDigit()
                        .lineLimit(1)
                }
                .layoutPriority(1)
                Spacer()
                if !(isLatest && version.matches(prompt)) {
                    Button("Restore") {
                        store.restore(version, of: prompt)
                    }
                    .buttonStyle(.glass)
                    .help("Make this the current version and remove every newer version")
                }
            }
            .padding(.horizontal, horizontalInset + 5)

            ScrollView {
                Text(attributed(diff))
                    .font(.system(size: 19, design: .serif))
                    .lineSpacing(7)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, horizontalInset + 5)
                    .padding(.bottom, 48)
            }
        }
    }

    private func summary(_ diff: TextDiff) -> String {
        let date = version.createdAt.historyLabel
        guard diff.hasChanges else {
            return String(localized: "\(date) · Same as current")
        }
        return String(localized: "\(date) → Current · +\(diff.insertedWords) −\(diff.removedWords) words")
    }

    private func attributed(_ diff: TextDiff) -> AttributedString {
        var result = AttributedString()
        for run in diff.runs {
            var piece = AttributedString(run.text)
            switch run.kind {
            case .unchanged:
                break
            case .inserted:
                piece.backgroundColor = Color.green.opacity(0.22)
            case .removed:
                piece.backgroundColor = Color.red.opacity(0.16)
                piece.strikethroughStyle = .single
                piece.foregroundColor = Color.secondary
            }
            result += piece
        }
        return result
    }
}

private extension Date {
    var historyLabel: String {
        let calendar = Calendar.current
        if calendar.isDateInToday(self) {
            return formatted(date: .omitted, time: .shortened)
        }
        if calendar.isDateInYesterday(self) {
            return String(localized: "Yesterday, \(formatted(date: .omitted, time: .shortened))")
        }
        return formatted(.dateTime.month(.abbreviated).day().hour().minute())
    }
}
