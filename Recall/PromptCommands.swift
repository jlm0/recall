import SwiftUI

struct PromptCommands: Commands {
    let store: PromptStore

    var body: some Commands {
        let selected = store.selectedPrompt

        CommandGroup(replacing: .newItem) {
            Button("New Prompt") { store.createPrompt() }
                .keyboardShortcut("n")
        }

        CommandGroup(after: .textEditing) {
            Button("Search Prompts") { store.requestSearchFocus() }
                .keyboardShortcut("f")
        }

        CommandMenu("Prompt") {
            Button("Copy Prompt") { store.copySelected() }
                .keyboardShortcut("c", modifiers: [.command, .shift])
                .disabled(!(selected?.canCopy ?? false))

            Button("Improve with Claude") { store.improveSelected() }
                .keyboardShortcut("i", modifiers: [.command, .shift])
                .disabled(!(selected.map(store.canImprove) ?? false))

            Divider()

            Button(selected?.isFavorite == true ? "Remove from Favorites" : "Add to Favorites") {
                store.toggleFavoriteSelected()
            }
            .keyboardShortcut("d")
            .disabled(selected == nil)

            Button(store.isHistoryVisible ? "Hide Version History" : "Show Version History") {
                store.toggleHistory()
            }
            .keyboardShortcut("y")
            .disabled(selected == nil)

            Divider()

            Button("Delete Prompt") { store.deleteSelected() }
                .keyboardShortcut(store.isEditingText ? nil : KeyboardShortcut(.delete, modifiers: .command))
                .disabled(selected == nil)
        }
    }
}
