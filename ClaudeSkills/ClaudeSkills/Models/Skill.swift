import Foundation

enum SkillSource: String, Equatable {
    case skill
    case command

    var label: String {
        switch self {
        case .skill: return "skill"
        case .command: return "command"
        }
    }
}

struct Skill: Identifiable, Equatable {
    let id: UUID
    let name: String           // filename without extension, e.g. "code-review"
    let displayName: String    // "Code Review"
    let slashCommand: String   // "/code-review"
    let source: SkillSource
    let purpose: String        // first paragraph of ## Purpose section
    let triggers: [String]     // bullet items from ## Trigger section
    let filePath: URL
    let modifiedDate: Date
    let rawContent: String

    static func == (lhs: Skill, rhs: Skill) -> Bool {
        lhs.id == rhs.id
    }
}

extension Skill {
    /// Convert a kebab-case or snake_case filename to Title Case display name.
    static func makeDisplayName(from filename: String) -> String {
        filename
            .replacingOccurrences(of: "-", with: " ")
            .replacingOccurrences(of: "_", with: " ")
            .split(separator: " ")
            .map { $0.prefix(1).uppercased() + $0.dropFirst().lowercased() }
            .joined(separator: " ")
    }
}
