import SwiftData
import SwiftUI

@main
struct RecallApp: App {
    private let container: ModelContainer
    @State private var store: PromptStore

    init() {
        let inMemory = UserDefaults.standard.bool(forKey: "UseInMemoryStore")
        let configuration = inMemory
            ? ModelConfiguration(isStoredInMemoryOnly: true)
            : ModelConfiguration(url: Self.storeURL)
        do {
            container = try ModelContainer(for: Prompt.self, PromptVersion.self, configurations: configuration)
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

    private static var storeURL: URL {
        let directory = URL.applicationSupportDirectory.appending(path: "Recall", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory.appending(path: "Recall.store")
    }

    var body: some Scene {
        Window("Recall", id: "main") {
            ContentView()
                .environment(store)
        }
        .modelContainer(container)
        .defaultSize(width: 980, height: 640)
        .windowResizability(.contentMinSize)
        .commands {
            PromptCommands(store: store)
        }
    }
}
