import AppKit
import SwiftData
import SwiftUI

@Observable
final class PromptStore {
    let context: ModelContext

    var selection: UUID? {
        didSet {
            guard oldValue != selection else { return }
            if let previous = prompt(with: oldValue) { checkpoint(previous) }
            discardIfBlank(oldValue)
            selectedVersionID = isHistoryVisible ? selectedPrompt.flatMap(defaultComparison(for:))?.uuid : nil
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

    var isHistoryVisible = false
    var selectedVersionID: UUID?
    private(set) var editorRevision = 0
    private(set) var improvingIDs: Set<UUID> = []
    var improveFailure: ClaudeRewriter.Failure?

    @ObservationIgnored weak var undoManager: UndoManager?
    @ObservationIgnored private var saveTask: Task<Void, Never>?
    @ObservationIgnored private var copiedTask: Task<Void, Never>?

    @ObservationIgnored private var improveTasks: [UUID: Task<Void, Never>] = [:]
    @ObservationIgnored private var observers: [NSObjectProtocol] = []

    init(context: ModelContext) {
        self.context = context
        for name in [NSApplication.willTerminateNotification, NSApplication.didResignActiveNotification] {
            observers.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.checkpointSelected() }
            })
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
        cancelImprove(prompt)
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
        for version in snapshot.versions {
            let restored = version.makeVersion()
            context.insert(restored)
            restored.prompt = prompt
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

    func versions(of prompt: Prompt) -> [PromptVersion] {
        (prompt.versions ?? []).sorted { $0.createdAt > $1.createdAt }
    }

    func version(with id: UUID?) -> PromptVersion? {
        guard let id else { return nil }
        var descriptor = FetchDescriptor<PromptVersion>(predicate: #Predicate { $0.uuid == id })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    func hasUncheckpointedChanges(_ prompt: Prompt) -> Bool {
        guard let latest = versions(of: prompt).first else { return !prompt.isBlank }
        return !latest.matches(prompt)
    }

    @discardableResult
    func checkpoint(_ prompt: Prompt, origin: VersionOrigin = .edited) -> PromptVersion? {
        guard !prompt.isBlank, hasUncheckpointedChanges(prompt) else { return nil }
        let previous = versions(of: prompt).first?.createdAt ?? .distantPast
        let createdAt = max(Date.now, previous.addingTimeInterval(0.001))
        let version = PromptVersion(title: prompt.title, text: prompt.text, createdAt: createdAt, origin: origin)
        context.insert(version)
        version.prompt = prompt
        saveNow()
        return version
    }

    func checkpointSelected() {
        if let prompt = selectedPrompt { checkpoint(prompt) }
        saveNow()
    }

    func toggleHistory() {
        withAnimation(.smooth) {
            isHistoryVisible.toggle()
        }
        if isHistoryVisible {
            checkpointSelected()
            selectedVersionID = selectedPrompt.flatMap(defaultComparison(for:))?.uuid
        } else {
            selectedVersionID = nil
        }
    }

    private func defaultComparison(for prompt: Prompt) -> PromptVersion? {
        let all = versions(of: prompt)
        return all.first { !$0.matches(prompt) } ?? all.first
    }

    func restore(_ version: PromptVersion, of prompt: Prompt) {
        guard !isImproving(prompt) else { return }
        let state = RestoreState(
            promptID: prompt.uuid,
            versionID: version.uuid,
            title: prompt.title,
            text: prompt.text,
            updatedAt: prompt.updatedAt,
            removed: versions(of: prompt).filter { $0.createdAt > version.createdAt }.map(VersionSnapshot.init)
        )
        for newer in versions(of: prompt) where newer.createdAt > version.createdAt {
            context.delete(newer)
        }
        prompt.title = version.title
        prompt.text = version.text
        prompt.updatedAt = .now
        selectedVersionID = nil
        editorRevision += 1
        saveNow()
        undoManager?.registerUndo(withTarget: self) { store in
            MainActor.assumeIsolated { store.undoRestore(state) }
        }
        undoManager?.setActionName(String(localized: "Restore Version"))
    }

    private func undoRestore(_ state: RestoreState) {
        guard let prompt = prompt(with: state.promptID) else { return }
        prompt.title = state.title
        prompt.text = state.text
        prompt.updatedAt = state.updatedAt
        for snapshot in state.removed {
            let version = snapshot.makeVersion()
            context.insert(version)
            version.prompt = prompt
        }
        selection = prompt.uuid
        selectedVersionID = isHistoryVisible ? state.versionID : nil
        editorRevision += 1
        saveNow()
        undoManager?.registerUndo(withTarget: self) { store in
            MainActor.assumeIsolated {
                guard let prompt = store.prompt(with: state.promptID),
                      let version = store.version(with: state.versionID)
                else { return }
                store.restore(version, of: prompt)
            }
        }
        undoManager?.setActionName(String(localized: "Restore Version"))
    }

    func isImproving(_ prompt: Prompt) -> Bool {
        improvingIDs.contains(prompt.uuid)
    }

    func canImprove(_ prompt: Prompt) -> Bool {
        prompt.canCopy && !isImproving(prompt)
    }

    func improveSelected() {
        if let prompt = selectedPrompt { improve(prompt) }
    }

    func improve(_ prompt: Prompt) {
        guard canImprove(prompt) else { return }
        checkpoint(prompt)
        let id = prompt.uuid
        let draft = prompt.text
        selectedVersionID = nil
        improvingIDs.insert(id)
        improveTasks[id] = Task { [weak self] in
            let outcome: Result<String, any Error>
            do {
                outcome = .success(try await ClaudeRewriter.improve(draft))
            } catch {
                outcome = .failure(error)
            }
            self?.finishImprove(id, outcome: outcome)
        }
    }

    func cancelImprove(_ prompt: Prompt) {
        improveTasks[prompt.uuid]?.cancel()
    }

    private func finishImprove(_ id: UUID, outcome: Result<String, any Error>) {
        improvingIDs.remove(id)
        let cancelled = improveTasks[id]?.isCancelled ?? true
        improveTasks[id] = nil
        guard !cancelled else { return }
        switch outcome {
        case .success(let improved):
            guard let prompt = prompt(with: id), improved != prompt.text else { return }
            let original = versions(of: prompt).first { $0.matches(prompt) }
            prompt.text = improved
            prompt.updatedAt = .now
            checkpoint(prompt, origin: .improved)
            editorRevision += 1
            if let originalID = original?.uuid {
                undoManager?.registerUndo(withTarget: self) { store in
                    MainActor.assumeIsolated {
                        guard let prompt = store.prompt(with: id), let original = store.version(with: originalID) else { return }
                        store.restore(original, of: prompt)
                    }
                }
                undoManager?.setActionName(String(localized: "Improve with Claude"))
            }
        case .failure(let error as ClaudeRewriter.Failure):
            improveFailure = error
        case .failure(is CancellationError):
            break
        case .failure(let error):
            improveFailure = .cli(error.localizedDescription)
        }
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


private struct RestoreState: Sendable {
    let promptID: UUID
    let versionID: UUID
    let title: String
    let text: String
    let updatedAt: Date
    let removed: [VersionSnapshot]
}
