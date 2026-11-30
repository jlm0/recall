import Foundation

struct TextDiff: Sendable {
    enum Kind: Sendable {
        case unchanged
        case inserted
        case removed
    }

    struct Run: Sendable {
        let kind: Kind
        let text: String
    }

    let runs: [Run]
    let insertedWords: Int
    let removedWords: Int
    var hasChanges: Bool { runs.contains { $0.kind != .unchanged } }

    init(from old: String, to new: String) {
        let oldTokens = Self.tokens(in: old)
        let newTokens = Self.tokens(in: new)
        let difference = newTokens.difference(from: oldTokens)

        var removed = Set<Int>()
        var inserted = Set<Int>()
        for change in difference {
            switch change {
            case .remove(let offset, _, _): removed.insert(offset)
            case .insert(let offset, _, _): inserted.insert(offset)
            }
        }

        var runs: [Run] = []
        func append(_ kind: Kind, _ token: Substring) {
            if let last = runs.last, last.kind == kind {
                runs[runs.count - 1] = Run(kind: kind, text: last.text + token)
            } else {
                runs.append(Run(kind: kind, text: String(token)))
            }
        }

        var i = 0
        var j = 0
        while i < oldTokens.count || j < newTokens.count {
            if i < oldTokens.count, removed.contains(i) {
                append(.removed, oldTokens[i])
                i += 1
            } else if j < newTokens.count, inserted.contains(j) {
                append(.inserted, newTokens[j])
                j += 1
            } else if j < newTokens.count {
                append(.unchanged, newTokens[j])
                i += 1
                j += 1
            } else {
                i += 1
            }
        }
        let grouped = Self.grouped(runs)
        insertedWords = Self.wordCount(of: .inserted, in: grouped)
        removedWords = Self.wordCount(of: .removed, in: grouped)
        self.runs = grouped
    }

    private static func grouped(_ runs: [Run]) -> [Run] {
        var result: [Run] = []
        var removed = ""
        var inserted = ""

        func flush() {
            if !removed.isEmpty { result.append(Run(kind: .removed, text: removed)) }
            if !inserted.isEmpty { result.append(Run(kind: .inserted, text: inserted)) }
            removed = ""
            inserted = ""
        }

        for (index, run) in runs.enumerated() {
            switch run.kind {
            case .removed:
                removed += run.text
            case .inserted:
                inserted += run.text
            case .unchanged:
                let insideChange = !(removed.isEmpty && inserted.isEmpty)
                    && index + 1 < runs.count
                    && runs[index + 1].kind != .unchanged
                if insideChange, isConnector(run.text) {
                    removed += run.text
                    inserted += run.text
                } else {
                    flush()
                    result.append(run)
                }
            }
        }
        flush()
        return result
    }

    private static func isConnector(_ text: String) -> Bool {
        let words = text.split { $0.isWhitespace || $0.isNewline }
        return words.isEmpty || (words.count == 1 && words[0].count <= 4)
    }

    private static func wordCount(of kind: Kind, in runs: [Run]) -> Int {
        runs.filter { $0.kind == kind }
            .reduce(0) { $0 + $1.text.split { $0.isWhitespace || $0.isNewline }.count }
    }

    private static func tokens(in text: String) -> [Substring] {
        var tokens: [Substring] = []
        var start = text.startIndex
        var index = text.startIndex
        while index < text.endIndex {
            let isSpace = text[index].isWhitespace
            var end = text.index(after: index)
            while end < text.endIndex, text[end].isWhitespace == isSpace {
                end = text.index(after: end)
            }
            tokens.append(text[start..<end])
            start = end
            index = end
        }
        return tokens
    }
}
