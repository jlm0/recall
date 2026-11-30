#if DEBUG
import SwiftData
import SwiftUI

enum DebugOptions {
    static var colorScheme: ColorScheme? {
        switch UserDefaults.standard.string(forKey: "ForceAppearance") {
        case "dark": .dark
        case "light": .light
        default: nil
        }
    }
}

enum SampleData {
    static func insert(into context: ModelContext) {
        let existing = (try? context.fetchCount(FetchDescriptor<Prompt>())) ?? 0
        guard existing == 0 else { return }
        let samples: [(String, String, Bool, TimeInterval)] = [
            ("Code review", "Review the following diff as a senior engineer. Point out correctness bugs first, then readability issues. Be specific and cite line numbers. Skip praise.", true, -600),
            ("Summarize a thread", "Summarize this conversation in five bullet points. Lead with decisions made, then open questions, then owners for each next step.", true, -7200),
            ("Rewrite plainly", "Rewrite the text below in plain English. Keep every fact. Use short sentences and active voice. Do not add anything new.", false, -1800),
            ("Commit message", "Write a conventional commit message for this diff. One subject line under 60 characters, then a short body that explains why.", false, -90000),
            ("Explain like a teammate", "Explain how this code works to a new teammate who knows the language but not the codebase. Start with the entry point.\n\nThen walk through the main data flow, one step at a time. Name each file you mention. For every step, say what goes in, what comes out, and why the step exists.\n\nCall out anything surprising: hidden side effects, global state, implicit ordering, or code that looks dead but is not.\n\nFinish with three things a new teammate should not change without asking, and one good first task.\n\nKeep it under 600 words. Use plain language. Prefer short paragraphs over bullet lists, except for the final section.", false, -260000),
        ]
        for (title, text, favorite, offset) in samples {
            let date = Date.now.addingTimeInterval(offset)
            context.insert(Prompt(title: title, text: text, isFavorite: favorite, createdAt: date, updatedAt: date))
        }
        try? context.save()
    }
}
#endif
