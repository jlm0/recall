import SwiftData
import SwiftUI

@main
struct RecallApp: App {
    private let container: ModelContainer
    @State private var store: PromptStore

    init() {
        let inMemory = UserDefaults.standard.bool(forKey: "UseInMemoryStore")
        let configuration = ModelConfiguration(isStoredInMemoryOnly: inMemory)
        do {
            container = try ModelContainer(for: Prompt.self, configurations: configuration)
        } catch {
            fatalError("Recall could not open its prompt library: \(error)")
        }
        let store = PromptStore(context: container.mainContext)
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "SeedSampleData") {
            SampleData.insert(into: container.mainContext)
        }
        #endif
        _store = State(initialValue: store)
    }

    var body: some Scene {
        Window("Recall", id: "main") {
            ContentView()
                .environment(store)
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
                    store.saveNow()
                }
        }
        .modelContainer(container)
        .defaultSize(width: 980, height: 640)
        .windowResizability(.contentMinSize)
        .commands {
            PromptCommands(store: store)
        }
    }
}
