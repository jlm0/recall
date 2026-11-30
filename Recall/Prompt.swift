import Foundation
import SwiftData

@Model
final class Prompt {
    var uuid: UUID = UUID()
    var title: String = ""
    var text: String = ""
    var isFavorite: Bool = false
    var createdAt: Date = Date.now
    var updatedAt: Date = Date.now
    @Relationship(deleteRule: .cascade, inverse: \PromptVersion.prompt)
    var versions: [PromptVersion]? = []

    init(
        uuid: UUID = UUID(),
        title: String = "",
        text: String = "",
        isFavorite: Bool = false,
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.uuid = uuid
        self.title = title
        self.text = text
        self.isFavorite = isFavorite
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

extension Prompt {
    var isBlank: Bool {
        title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var canCopy: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var rowTitle: String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? String(localized: "Untitled") : trimmed
    }

    var condensedText: String {
        let collapsed = text
            .split { $0.isWhitespace || $0.isNewline }
            .joined(separator: " ")
        return collapsed.isEmpty ? String(localized: "Empty prompt") : String(collapsed.prefix(240))
    }

    var estimatedTokens: Int {
        Int((Double(text.count) / 4).rounded(.up))
    }

    var displayTitle: String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        return firstLine ?? String(localized: "New Prompt")
    }

    var preview: String {
        let lines = text
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        let hasTitle = !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let body = hasTitle ? lines : Array(lines.dropFirst())
        return body.first ?? String(localized: "No additional text")
    }

    var wordCount: Int {
        text.split { $0.isWhitespace || $0.isNewline }.count
    }

    private var firstLine: String? {
        text
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first { !$0.isEmpty }
    }

    func matches(_ query: String) -> Bool {
        title.localizedStandardContains(query) || text.localizedStandardContains(query)
    }
}

struct PromptSnapshot: Sendable {
    let uuid: UUID
    let title: String
    let text: String
    let isFavorite: Bool
    let createdAt: Date
    let updatedAt: Date
    let versions: [VersionSnapshot]

    init(_ prompt: Prompt) {
        uuid = prompt.uuid
        title = prompt.title
        text = prompt.text
        isFavorite = prompt.isFavorite
        createdAt = prompt.createdAt
        updatedAt = prompt.updatedAt
        versions = (prompt.versions ?? []).map(VersionSnapshot.init)
    }

    func makePrompt() -> Prompt {
        Prompt(
            uuid: uuid,
            title: title,
            text: text,
            isFavorite: isFavorite,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }
}

struct ArrangedPrompts {
    let favorites: [Prompt]
    let others: [Prompt]

    var all: [Prompt] { favorites + others }
    var isEmpty: Bool { favorites.isEmpty && others.isEmpty }

    init(_ prompts: [Prompt], matching query: String) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let sorted = prompts
            .filter { trimmed.isEmpty || $0.matches(trimmed) }
            .sorted { $0.updatedAt > $1.updatedAt }
        favorites = sorted.filter(\.isFavorite)
        others = sorted.filter { !$0.isFavorite }
    }
}
