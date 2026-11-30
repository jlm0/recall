import SwiftUI

struct EmptyLibraryView: View {
    @Environment(PromptStore.self) private var store

    var body: some View {
        VStack(spacing: 28) {
            VStack(spacing: 10) {
                Text("Write your first prompt")
                    .font(.system(size: 30, weight: .regular, design: .serif))
                Text("Keep the prompts you use again and again. Copy any of them in one keystroke.")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 340)
            }

            Button("New Prompt", systemImage: "square.and.pencil") {
                store.createPrompt()
            }
            .buttonStyle(.glassProminent)
            .controlSize(.extraLarge)

            HStack(spacing: 22) {
                KeyHint(keys: "⌘N", label: "New")
                KeyHint(keys: "⇧⌘C", label: "Copy")
            }
            .padding(.top, 6)
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .toolbar { NewPromptToolbarItem() }
    }
}

private struct KeyHint: View {
    let keys: String
    let label: LocalizedStringKey

    var body: some View {
        HStack(spacing: 7) {
            Text(verbatim: keys)
                .font(.callout.weight(.medium))
                .monospacedDigit()
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(.quaternary.opacity(0.6), in: .rect(cornerRadius: 5))
            Text(label)
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }
}
