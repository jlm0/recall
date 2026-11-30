import SwiftData
import SwiftUI

struct ContentView: View {
    @Environment(PromptStore.self) private var store
    @Environment(\.undoManager) private var undoManager
    @Query(sort: \Prompt.updatedAt, order: .reverse) private var prompts: [Prompt]
    @FocusState private var isSearchFocused: Bool
    @State private var columnVisibility = NavigationSplitViewVisibility.all

    var body: some View {
        @Bindable var store = store

        NavigationSplitView(columnVisibility: $columnVisibility) {
            PromptList(prompts: prompts)
                .navigationSplitViewColumnWidth(min: 220, ideal: 270, max: 380)
        } detail: {
            detail
        }
        .searchable(text: $store.searchText, placement: .sidebar, prompt: "Search")
        .searchFocused($isSearchFocused)
        .frame(minWidth: 720, minHeight: 440)
        .toolbar(removing: .title)
        .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        .onAppear {
            store.undoManager = undoManager
            store.selectFirstIfNeeded()
            columnVisibility = prompts.isEmpty ? .detailOnly : .all
        }
        .onChange(of: prompts.isEmpty) { _, isEmpty in
            withAnimation(.smooth) {
                columnVisibility = isEmpty ? .detailOnly : .all
            }
        }
        .onChange(of: undoManager) { _, manager in
            store.undoManager = manager
        }
        .onChange(of: store.searchFocusRequest) {
            guard !prompts.isEmpty else { return }
            guard columnVisibility == .detailOnly else {
                isSearchFocused = true
                return
            }
            withAnimation(.smooth) { columnVisibility = .all }
            Task {
                try? await Task.sleep(for: .milliseconds(300))
                isSearchFocused = true
            }
        }
        .onDisappear {
            store.saveNow()
        }
        .onChange(of: isSearchFocused) { _, focused in
            store.isSearchFocused = focused
        }
        .alert(
            isPresented: Binding { store.improveFailure != nil } set: { if !$0 { store.improveFailure = nil } },
            error: store.improveFailure
        ) { _ in
            Button("OK") { store.improveFailure = nil }
        } message: { failure in
            if let suggestion = failure.recoverySuggestion { Text(suggestion) }
        }
        #if DEBUG
        .preferredColorScheme(DebugOptions.colorScheme)
        #endif
    }

    @ViewBuilder
    private var detail: some View {
        if prompts.isEmpty {
            EmptyLibraryView()
        } else if let prompt = prompts.first(where: { $0.uuid == store.selection }) {
            PromptEditor(prompt: prompt)
                .id(prompt.uuid)
        } else {
            ContentUnavailableView("No Prompt Selected", systemImage: "text.quote")
                .foregroundStyle(.secondary)
                .toolbar { NewPromptToolbarItem() }
        }
    }
}

struct NewPromptToolbarItem: ToolbarContent {
    @Environment(PromptStore.self) private var store

    var body: some ToolbarContent {
        ToolbarItem(placement: .navigation) {
            Button("New Prompt", systemImage: "square.and.pencil") {
                store.createPrompt()
            }
            .help("New Prompt (⌘N)")
        }
    }
}
