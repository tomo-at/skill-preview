import Foundation
import Combine

@MainActor
final class SkillsManager: ObservableObject {
    @Published var skills: [Skill] = []
    @Published var isLoading: Bool = false

    private let skillsDir: URL
    private let commandsDir: URL

    private var skillsDirSource: DispatchSourceFileSystemObject?
    private var commandsDirSource: DispatchSourceFileSystemObject?
    private var reloadTask: Task<Void, Never>?

    init() {
        let home = FileManager.default.homeDirectoryForCurrentUser
        skillsDir = home.appendingPathComponent(".claude/skills")
        commandsDir = home.appendingPathComponent(".claude/commands")

        Task { await self.loadSkills() }
        startWatching()
    }

    // MARK: - Public

    func reload() {
        Task { await self.loadSkills() }
    }

    // MARK: - Loading

    private func loadSkills() async {
        isLoading = true
        let loaded = await Task.detached(priority: .userInitiated) { [skillsDir, commandsDir] in
            Self.readSkills(from: skillsDir, commandsDir: commandsDir)
        }.value
        skills = loaded
        isLoading = false
    }

    nonisolated private static func readSkills(from skillsDir: URL, commandsDir: URL) -> [Skill] {
        let fm = FileManager.default
        var byName: [String: Skill] = [:]

        // Read skills first (higher priority)
        let skillFiles = (try? fm.contentsOfDirectory(at: skillsDir, includingPropertiesForKeys: [.contentModificationDateKey], options: .skipsHiddenFiles)) ?? []
        for url in skillFiles where url.pathExtension == "md" {
            if let skill = parseSkill(at: url, source: .skill) {
                byName[skill.name] = skill
            }
        }

        // Read commands — only add if not already covered by a skill file
        let commandFiles = (try? fm.contentsOfDirectory(at: commandsDir, includingPropertiesForKeys: [.contentModificationDateKey], options: .skipsHiddenFiles)) ?? []
        for url in commandFiles where url.pathExtension == "md" {
            let name = url.deletingPathExtension().lastPathComponent
            if byName[name] == nil {
                if let skill = parseSkill(at: url, source: .command) {
                    byName[name] = skill
                }
            }
        }

        return byName.values
            .sorted { $0.modifiedDate > $1.modifiedDate }
    }

    nonisolated private static func parseSkill(at url: URL, source: SkillSource) -> Skill? {
        guard let content = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        let modDate = (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? Date.distantPast
        let name = url.deletingPathExtension().lastPathComponent

        let purpose = extractPurpose(from: content)
        let triggers = extractTriggers(from: content)

        return Skill(
            id: UUID(),
            name: name,
            displayName: Skill.makeDisplayName(from: name),
            slashCommand: "/\(name)",
            source: source,
            purpose: purpose,
            triggers: triggers,
            filePath: url,
            modifiedDate: modDate,
            rawContent: content
        )
    }

    // MARK: - Markdown Parsing

    /// Extract the first paragraph after `## Purpose`
    nonisolated private static func extractPurpose(from content: String) -> String {
        let lines = content.components(separatedBy: "\n")
        var inPurpose = false
        var paragraphLines: [String] = []

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if trimmed.lowercased().hasPrefix("## purpose") {
                inPurpose = true
                continue
            }

            if inPurpose {
                // Stop at the next heading
                if trimmed.hasPrefix("#") {
                    break
                }
                // Skip blank lines at start
                if paragraphLines.isEmpty && trimmed.isEmpty {
                    continue
                }
                // Stop at first blank line after content started
                if !paragraphLines.isEmpty && trimmed.isEmpty {
                    break
                }
                paragraphLines.append(trimmed)
            }
        }

        return paragraphLines.joined(separator: " ")
    }

    /// Extract bullet items after `## Trigger` (or `## Triggers`)
    nonisolated private static func extractTriggers(from content: String) -> [String] {
        let lines = content.components(separatedBy: "\n")
        var inTrigger = false
        var items: [String] = []

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if trimmed.lowercased().hasPrefix("## trigger") {
                inTrigger = true
                continue
            }

            if inTrigger {
                if trimmed.hasPrefix("#") { break }
                if trimmed.isEmpty { continue }

                // Strip leading list markers: -, *, +, numbers
                var item = trimmed
                if item.hasPrefix("- ") { item = String(item.dropFirst(2)) }
                else if item.hasPrefix("* ") { item = String(item.dropFirst(2)) }
                else if item.hasPrefix("+ ") { item = String(item.dropFirst(2)) }
                else if let dotRange = item.range(of: #"^\d+\.\s"#, options: .regularExpression) {
                    item = String(item[dotRange.upperBound...])
                }

                // Strip surrounding quotes
                if (item.hasPrefix("\"") && item.hasSuffix("\"")) ||
                   (item.hasPrefix("'") && item.hasSuffix("'")) ||
                   (item.hasPrefix("\u{300C}") && item.hasSuffix("\u{300D}")) {
                    item = String(item.dropFirst().dropLast())
                }

                if !item.isEmpty {
                    items.append(item)
                }
            }
        }

        return items
    }

    // MARK: - File Watching

    private func startWatching() {
        skillsDirSource = makeWatcher(for: skillsDir)
        commandsDirSource = makeWatcher(for: commandsDir)
    }

    private func makeWatcher(for dir: URL) -> DispatchSourceFileSystemObject? {
        let fm = FileManager.default
        // Ensure directory exists; create if needed
        if !fm.fileExists(atPath: dir.path) {
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        }

        let fd = open(dir.path, O_EVTONLY)
        guard fd >= 0 else { return nil }

        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .rename, .delete, .extend],
            queue: .main
        )

        source.setEventHandler { [weak self] in
            self?.scheduleReload()
        }

        source.setCancelHandler {
            close(fd)
        }

        source.resume()
        return source
    }

    private func scheduleReload() {
        // Debounce: cancel any pending reload and wait 0.8s
        reloadTask?.cancel()
        reloadTask = Task {
            try? await Task.sleep(nanoseconds: 800_000_000)
            guard !Task.isCancelled else { return }
            await self.loadSkills()
        }
    }

    deinit {
        skillsDirSource?.cancel()
        commandsDirSource?.cancel()
        reloadTask?.cancel()
    }
}
