import Foundation
import SwiftData

@Model
final class PromptVersion {
    var uuid: UUID = UUID()
    var title: String = ""
    var text: String = ""
    var createdAt: Date = Date.now
    var originRaw: String = VersionOrigin.edited.rawValue
    var prompt: Prompt?

    init(
        uuid: UUID = UUID(),
        title: String,
        text: String,
        createdAt: Date = .now,
        origin: VersionOrigin
    ) {
        self.uuid = uuid
        self.title = title
        self.text = text
        self.createdAt = createdAt
        self.originRaw = origin.rawValue
    }

    var origin: VersionOrigin {
        VersionOrigin(rawValue: originRaw) ?? .edited
    }

    func matches(_ prompt: Prompt) -> Bool {
        title == prompt.title && text == prompt.text
    }
}

enum VersionOrigin: String, Sendable {
    case edited
    case improved

    var label: String {
        switch self {
        case .edited: String(localized: "Edited")
        case .improved: String(localized: "Improved with Claude")
        }
    }

    var systemImage: String {
        switch self {
        case .edited: "pencil"
        case .improved: "sparkles"
        }
    }
}

struct VersionSnapshot: Sendable {
    let uuid: UUID
    let title: String
    let text: String
    let createdAt: Date
    let origin: VersionOrigin

    init(_ version: PromptVersion) {
        uuid = version.uuid
        title = version.title
        text = version.text
        createdAt = version.createdAt
        origin = version.origin
    }

    func makeVersion() -> PromptVersion {
        PromptVersion(uuid: uuid, title: title, text: text, createdAt: createdAt, origin: origin)
    }
}
