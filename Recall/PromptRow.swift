import SwiftUI

struct PromptRow: View {
    let prompt: Prompt
    @Environment(PromptStore.self) private var store
    @State private var isHovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 5) {
                if prompt.isFavorite {
                    Image(systemName: "star.fill")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.yellow)
                        .transition(.scale.combined(with: .opacity))
                }
                Text(prompt.rowTitle)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 6)
                trailingAccessory
            }
            .frame(height: 18)

            Text(prompt.condensedText)
                .font(.system(size: 13.5, design: .serif))
                .foregroundStyle(prompt.canCopy ? .primary : .tertiary)
                .lineLimit(2)
                .lineSpacing(1.5)
        }
        .padding(.vertical, 7)
        .padding(.horizontal, 2)
        .contentShape(.rect)
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.15)) { isHovering = hovering }
        }
        .contextMenu { menu }
        .swipeActions(edge: .trailing) {
            Button("Delete", systemImage: "trash", role: .destructive) {
                store.delete(prompt)
            }
        }
        .swipeActions(edge: .leading) {
            Button(prompt.isFavorite ? "Unfavorite" : "Favorite", systemImage: prompt.isFavorite ? "star.slash" : "star") {
                store.toggleFavorite(prompt)
            }
            .tint(.yellow)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAction(named: "Copy Prompt") { store.copy(prompt) }
    }

    private var justCopied: Bool { store.didJustCopy(prompt) }

    private var trailingAccessory: some View {
        let showsButton = (isHovering || justCopied) && prompt.canCopy
        return ZStack(alignment: .trailing) {
            Text(prompt.updatedAt.listLabel)
                .font(.caption)
                .foregroundStyle(.tertiary)
                .monospacedDigit()
                .opacity(showsButton ? 0 : 1)

            RowCopyButton(isCopied: justCopied, isSelected: store.selection == prompt.uuid) {
                store.copy(prompt)
            }
            .opacity(showsButton ? 1 : 0)
            .scaleEffect(showsButton ? 1 : 0.8)
            .allowsHitTesting(showsButton)
            .accessibilityHidden(true)
        }
    }

    @ViewBuilder
    private var menu: some View {
        Button("Copy Prompt", systemImage: "doc.on.doc") { store.copy(prompt) }
            .disabled(!prompt.canCopy)
        Button(prompt.isFavorite ? "Remove from Favorites" : "Add to Favorites",
               systemImage: prompt.isFavorite ? "star.slash" : "star") {
            store.toggleFavorite(prompt)
        }
        Divider()
        Button("Delete", systemImage: "trash", role: .destructive) { store.delete(prompt) }
    }
}

private struct RowCopyButton: View {
    let isCopied: Bool
    let isSelected: Bool
    let action: () -> Void
    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
                .font(.system(size: 11, weight: .semibold))
                .contentTransition(.symbolEffect(.replace))
                .foregroundStyle(iconStyle)
                .frame(width: 24, height: 20)
                .background(.primary.opacity(isHovering ? 0.1 : 0.0001), in: .capsule)
        }
        .buttonStyle(.plain)
        .help("Copy Prompt")
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.12)) { isHovering = hovering }
        }
        .animation(.spring(duration: 0.35, bounce: 0.3), value: isCopied)
    }

    private var iconStyle: AnyShapeStyle {
        if isSelected { return AnyShapeStyle(.primary) }
        return isCopied ? AnyShapeStyle(.green) : AnyShapeStyle(.secondary)
    }
}

extension Date {
    var listLabel: String {
        if Calendar.current.isDateInToday(self) {
            return formatted(date: .omitted, time: .shortened)
        }
        if Calendar.current.isDateInYesterday(self) {
            return String(localized: "Yesterday")
        }
        if let days = Calendar.current.dateComponents([.day], from: self, to: .now).day, days < 7 {
            return formatted(.dateTime.weekday(.abbreviated))
        }
        return formatted(.dateTime.month(.abbreviated).day())
    }
}
