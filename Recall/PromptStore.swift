import AppKit
import SwiftData
import SwiftUI

@Observable
final class PromptStore {
    let context: ModelContext

    var selection: UUID? {
        didSet {
            guard oldValue != selection else { return }
            discardIfBlank(oldValue)
        }
    }
    var searchText = ""
    var isSearchFocused = false
    var isEditorFocused = false

    var isEditingText: Bool { isSearchFocused || isEditorFocused }

    private(set) var copyCount = 0
    private(set) var lastCopiedID: UUID?
    private(set) var isShowingCopied = false
    private(set) var titleFocusRequest = 0
    private(set) var searchFocusRequest = 0
    var pendingTitleFocus: UUID?

    @ObservationIgnored weak var undoManager: UndoManager?
    @ObservationIgnored private var saveTask: Task<Void, Never>?
    @ObservationIgnored private var copiedTask: Task<Void, Never>?

    @ObservationIgnored private var terminationObserver: NSObjectProtocol?

    init(context: ModelContext) {
        self.context = context
        terminationObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.saveNow() }
        }
    }

    var selectedPrompt: Prompt? { prompt(with: selection) }

    func prompt(with id: UUID?) -> Prompt? {
        guard let id else { return nil }
        var descriptor = FetchDescriptor<Prompt>(predicate: #Predicate { $0.uuid == id })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    func arrangedPrompts() -> ArrangedPrompts {
        let all = (try? context.fetch(FetchDescriptor<Prompt>())) ?? []
        return ArrangedPrompts(all, matching: searchText)
    }

    func createPrompt() {
        searchText = ""
        if let current = selectedPrompt, current.isBlank {
            pendingTitleFocus = current.uuid
            titleFocusRequest += 1
            return
        }
        let prompt = Prompt()
        withAnimation(.snappy) {
            context.insert(prompt)
        }
        saveNow()
        pendingTitleFocus = prompt.uuid
        selection = prompt.uuid
        titleFocusRequest += 1
    }

    func copy(_ prompt: Prompt) {
        guard prompt.canCopy else { return }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(prompt.text, forType: .string)
        acknowledgeCopy(of: prompt)
    }

    func copySelected() {
        if let prompt = selectedPrompt { copy(prompt) }
    }

    func acknowledgeCopy(of prompt: Prompt) {
        copyCount += 1
        lastCopiedID = prompt.uuid
        isShowingCopied = true
        AccessibilityNotification.Announcement(String(localized: "Copied")).post()
        copiedTask?.cancel()
        copiedTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled else { return }
            self?.isShowingCopied = false
        }
    }

    func didJustCopy(_ prompt: Prompt) -> Bool {
        isShowingCopied && lastCopiedID == prompt.uuid
    }

    func toggleFavorite(_ prompt: Prompt) {
        withAnimation(.snappy) {
            prompt.isFavorite.toggle()
        }
        saveNow()
    }

    func toggleFavoriteSelected() {
        if let prompt = selectedPrompt { toggleFavorite(prompt) }
    }

    func delete(_ prompt: Prompt) {
        let snapshot = PromptSnapshot(prompt)
        let wasSelected = selection == prompt.uuid
        let next = wasSelected ? neighbor(of: prompt) : nil
        withAnimation(.snappy) {
            context.delete(prompt)
        }
        saveNow()
        if wasSelected { selection = next?.uuid }
        undoManager?.registerUndo(withTarget: self) { store in
            MainActor.assumeIsolated { store.restore(snapshot) }
        }
        undoManager?.setActionName(String(localized: "Delete Prompt"))
    }

    func deleteSelected() {
        if let prompt = selectedPrompt { delete(prompt) }
    }

    func requestSearchFocus() {
        searchFocusRequest += 1
    }

    func recordEdit(_ prompt: Prompt) {
        prompt.updatedAt = .now
        scheduleSave()
    }

    func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    func saveNow() {
        saveTask?.cancel()
        guard context.hasChanges else { return }
        try? context.save()
    }

    func selectFirstIfNeeded() {
        guard selectedPrompt == nil else { return }
        selection = arrangedPrompts().all.first?.uuid
    }

    private func restore(_ snapshot: PromptSnapshot) {
        let prompt = snapshot.makePrompt()
        withAnimation(.snappy) {
            context.insert(prompt)
        }
        saveNow()
        searchText = ""
        selection = prompt.uuid
        undoManager?.registerUndo(withTarget: self) { store in
            MainActor.assumeIsolated {
                if let restored = store.prompt(with: snapshot.uuid) { store.delete(restored) }
            }
        }
        undoManager?.setActionName(String(localized: "Delete Prompt"))
    }

    private func neighbor(of prompt: Prompt) -> Prompt? {
        let visible = arrangedPrompts().all
        guard let index = visible.firstIndex(where: { $0.uuid == prompt.uuid }) else {
            return visible.first { $0.uuid != prompt.uuid }
        }
        if index + 1 < visible.count { return visible[index + 1] }
        return index > 0 ? visible[index - 1] : nil
    }

    private func discardIfBlank(_ id: UUID?) {
        guard let prompt = prompt(with: id), prompt.isBlank else { return }
        withAnimation(.snappy) {
            context.delete(prompt)
        }
        saveNow()
    }
}
