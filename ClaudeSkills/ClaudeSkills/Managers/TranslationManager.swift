import Foundation
import Translation

@MainActor
final class TranslationManager: ObservableObject {
    @Published var isTranslating: Bool = false

    /// Cache keyed by "\(filePath.path)_\(modifiedDate.timeIntervalSince1970)"
    private var cache: [String: String] = [:]

    private static var cacheURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("ClaudeSkills", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("translations.json")
    }

    init() {
        cache = Self.loadFromDisk()
    }

    func cacheKey(for skill: Skill) -> String {
        "\(skill.filePath.path)_\(skill.modifiedDate.timeIntervalSince1970)"
    }

    func cachedTranslation(for skill: Skill) -> String? {
        cache[cacheKey(for: skill)]
    }

    func store(translation: String, for skill: Skill) {
        cache[cacheKey(for: skill)] = translation
        saveToDisk()
    }

    // MARK: - Persistence

    private static func loadFromDisk() -> [String: String] {
        guard let data = try? Data(contentsOf: cacheURL),
              let decoded = try? JSONDecoder().decode([String: String].self, from: data)
        else { return [:] }
        return decoded
    }

    private func saveToDisk() {
        guard let data = try? JSONEncoder().encode(cache) else { return }
        try? data.write(to: Self.cacheURL, options: .atomic)
    }
}
