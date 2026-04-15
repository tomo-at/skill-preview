import SwiftUI
import os.log

private let logger = Logger(subsystem: "com.claudeskills.app", category: "SkillList")

// MARK: - Window Accessor

private struct WindowAccessor: NSViewRepresentable {
    @Binding var window: NSWindow?

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            self.window = view.window
            view.window?.appearance = NSAppearance(named: .darkAqua)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            self.window = nsView.window
            nsView.window?.appearance = NSAppearance(named: .darkAqua)
        }
    }
}

// MARK: - Skill List

struct SkillListView: View {
    @EnvironmentObject var skillsManager: SkillsManager
    @EnvironmentObject var translationManager: TranslationManager
    @EnvironmentObject var quickLookController: QuickLookPanelController

    @State private var selectedIndex: Int = 0
    @State private var hostWindow: NSWindow?
    @State private var eventMonitor: Any?

    var body: some View {
        VStack(spacing: 0) {
            skillList
            footer
        }
        .frame(width: 360)
        .background(.ultraThinMaterial)
        .background(WindowAccessor(window: $hostWindow))
        .preferredColorScheme(.dark)
        .onAppear {
            installKeyMonitor()
            syncSelectionWithQuickLook()
        }
        .onChange(of: quickLookController.currentSkillId) { _, _ in
            syncSelectionWithQuickLook()
        }
        .onDisappear {
            removeKeyMonitor()
            // Note: do NOT close the QuickLook panel here. When the user clicks
            // inside the panel (to select/copy text), the menu bar window loses
            // focus and dismisses, which fires this onDisappear. Closing the
            // panel here would defeat the purpose of letting users copy content.
        }
    }

    // MARK: - Key Monitor

    private func installKeyMonitor() {
        guard eventMonitor == nil else { return }
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            switch event.keyCode {
            case 126: // Up
                DispatchQueue.main.async { moveSelection(by: -1) }
                return nil
            case 125: // Down
                DispatchQueue.main.async { moveSelection(by: 1) }
                return nil
            case 49: // Space
                DispatchQueue.main.async { toggleQuickLook() }
                return nil
            case 53: // Escape
                if quickLookController.isVisible {
                    DispatchQueue.main.async { quickLookController.close() }
                    return nil
                }
                return event
            default:
                return event
            }
        }
    }

    private func removeKeyMonitor() {
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
        }
        eventMonitor = nil
    }

    // MARK: - Skill List

private var skillList: some View {
        Group {
            if skillsManager.skills.isEmpty {
                emptyState
            } else {
                ScrollViewReader { proxy in
                    ScrollView(.vertical, showsIndicators: true) {
                        LazyVStack(spacing: 2) {
                            ForEach(Array(skillsManager.skills.enumerated()), id: \.element.id) { index, skill in
                                SkillRowView(
                                    skill: skill,
                                    isSelected: selectedIndex == index
                                )
                                .id(index)
                                .onTapGesture {
                                    selectedIndex = index
                                    if quickLookController.isVisible {
                                        quickLookController.update(
                                            skill: skill,
                                            translationManager: translationManager,
                                            anchorWindow: hostWindow
                                        )
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 4)
                        .padding(.vertical, 4)
                    }
                    .onChange(of: selectedIndex) { _, newValue in
                        withAnimation(.easeInOut(duration: 0.15)) {
                            proxy.scrollTo(newValue, anchor: .center)
                        }
                    }
                }
                .frame(maxHeight: 540)
            }
        }
    }

    // MARK: - Footer

    private var footer: some View {
        HStack {
            Spacer()
            Button {
                NSApplication.shared.terminate(nil)
            } label: {
                Text("Quit")
                    .font(.system(size: 11))
                    .foregroundColor(Color(hex: "#666666"))
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .onHover { hovered in
                if hovered {
                    NSCursor.pointingHand.push()
                } else {
                    NSCursor.pop()
                }
            }
        }
        .overlay(Rectangle().frame(height: 1).foregroundColor(Color.white.opacity(0.06)), alignment: .top)
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "tray")
                .font(.system(size: 28))
                .foregroundColor(Color(hex: "#444444"))
            Text("No skills found")
                .font(.system(size: 13))
                .foregroundColor(Color(hex: "#666666"))
            Text("Add .md files to ~/.claude/skills/")
                .font(.system(size: 11))
                .foregroundColor(Color(hex: "#444444"))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 36)
    }

    // MARK: - Keyboard Navigation

    private func moveSelection(by delta: Int) {
        guard !skillsManager.skills.isEmpty else { return }
        let newIndex = selectedIndex + delta
        guard newIndex >= 0 && newIndex < skillsManager.skills.count else { return }
        selectedIndex = newIndex

        if quickLookController.isVisible {
            let skill = skillsManager.skills[selectedIndex]
            quickLookController.update(
                skill: skill,
                translationManager: translationManager,
                anchorWindow: hostWindow
            )
        }
    }

    private func syncSelectionWithQuickLook() {
        guard quickLookController.isVisible,
              let currentId = quickLookController.currentSkillId,
              let index = skillsManager.skills.firstIndex(where: { $0.id == currentId })
        else { return }
        if selectedIndex != index {
            selectedIndex = index
        }
    }

    private func toggleQuickLook() {
        guard !skillsManager.skills.isEmpty else { return }
        let skill = skillsManager.skills[selectedIndex]
        quickLookController.toggle(
            skill: skill,
            translationManager: translationManager,
            anchorWindow: hostWindow
        )
    }
}
