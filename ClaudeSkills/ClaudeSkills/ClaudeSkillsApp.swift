import SwiftUI
import ServiceManagement

@main
struct ClaudeSkillsApp: App {
    @StateObject private var skillsManager = SkillsManager()
    @StateObject private var translationManager = TranslationManager()
    @StateObject private var quickLookController = QuickLookPanelController()
    @AppStorage("launchAtLogin") private var launchAtLogin = false

    init() {
        registerLaunchAtLoginIfFirstRun()
    }

    var body: some Scene {
        MenuBarExtra {
            SkillListView()
                .environmentObject(skillsManager)
                .environmentObject(translationManager)
                .environmentObject(quickLookController)
        } label: {
            Image(systemName: "wand.and.rays")
                .symbolRenderingMode(.hierarchical)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView(launchAtLogin: $launchAtLogin)
                .environmentObject(skillsManager)
        }
    }

    // MARK: - Launch at Login

    private func registerLaunchAtLoginIfFirstRun() {
        let hasRunBefore = UserDefaults.standard.bool(forKey: "hasRunBefore")
        guard !hasRunBefore else { return }
        UserDefaults.standard.set(true, forKey: "hasRunBefore")

        // Register on first launch
        if #available(macOS 13.0, *) {
            do {
                try SMAppService.mainApp.register()
                UserDefaults.standard.set(true, forKey: "launchAtLogin")
            } catch {
                // Not fatal — user can enable later
            }
        }
    }
}

// MARK: - Settings View

struct SettingsView: View {
    @Binding var launchAtLogin: Bool
    @EnvironmentObject var skillsManager: SkillsManager

    var body: some View {
        Form {
            Section("General") {
                Toggle("Launch at Login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, newValue in
                        updateLaunchAtLogin(enabled: newValue)
                    }
            }
            Section("Directories") {
                LabeledContent("Skills") {
                    Text("~/.claude/skills/")
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundColor(.secondary)
                }
                LabeledContent("Commands") {
                    Text("~/.claude/commands/")
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundColor(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 340, height: 200)
        .preferredColorScheme(.dark)
    }

    private func updateLaunchAtLogin(enabled: Bool) {
        if #available(macOS 13.0, *) {
            do {
                if enabled {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
            } catch {
                // Revert toggle on failure
                launchAtLogin = !enabled
            }
        }
    }
}
