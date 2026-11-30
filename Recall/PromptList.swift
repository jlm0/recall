import SwiftUI

struct PromptList: View {
    let prompts: [Prompt]
    @Environment(PromptStore.self) private var store

    var body: some View {
        @Bindable var store = store
        let arranged = ArrangedPrompts(prompts, matching: store.searchText)

        List(selection: $store.selection) {
            if !arranged.favorites.isEmpty {
                Section {
                    rows(arranged.favorites)
                }
            }
            if !arranged.others.isEmpty {
                Section {
                    rows(arranged.others)
                }
            }
        }
        .animation(.snappy, value: arranged.all.map(\.uuid))
        .overlay {
            if arranged.isEmpty && !prompts.isEmpty {
                ContentUnavailableView.search(text: store.searchText)
            }
        }
        .onCopyCommand {
            guard let prompt = store.selectedPrompt, prompt.canCopy else { return [] }
            store.acknowledgeCopy(of: prompt)
            return [NSItemProvider(object: prompt.text as NSString)]
        }
        .onDeleteCommand {
            store.deleteSelected()
        }
    }

    private func rows(_ prompts: [Prompt]) -> some View {
        ForEach(prompts, id: \.uuid) { prompt in
            PromptRow(prompt: prompt)
                .tag(prompt.uuid)
        }
    }
}
