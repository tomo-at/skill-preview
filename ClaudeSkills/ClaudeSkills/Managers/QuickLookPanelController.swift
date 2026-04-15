import AppKit
import SwiftUI

@MainActor
final class QuickLookPanelController: ObservableObject {
    @Published var currentSkillId: UUID?
    private var panel: NSPanel?
    private var keyMonitor: Any?
    private var globalMouseMonitor: Any?

    // MARK: - Public

    func toggle(skill: Skill, translationManager: TranslationManager, anchorWindow: NSWindow?) {
        if currentSkillId == skill.id, panel?.isVisible == true {
            close()
            return
        }
        show(skill: skill, translationManager: translationManager, anchorWindow: anchorWindow)
    }

    func update(skill: Skill, translationManager: TranslationManager, anchorWindow: NSWindow?) {
        guard panel?.isVisible == true else { return }
        show(skill: skill, translationManager: translationManager, anchorWindow: anchorWindow)
    }

    func close() {
        panel?.orderOut(nil)
        currentSkillId = nil
        removeKeyMonitor()
        removeGlobalMouseMonitor()
    }

    var isVisible: Bool {
        panel?.isVisible ?? false
    }

    // MARK: - Key Monitor (Escape closes panel when it has focus)

    private func installKeyMonitorIfNeeded() {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            // Only intercept Escape, and only when our panel is the key window.
            // This avoids stealing keystrokes from the menu bar window or other UI.
            if event.keyCode == 53, self.panel?.isKeyWindow == true {
                Task { @MainActor in self.close() }
                return nil
            }
            return event
        }
    }

    private func removeKeyMonitor() {
        if let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
        }
        keyMonitor = nil
    }

    // MARK: - Global Mouse Monitor (close panel when user clicks outside the app)

    private func installGlobalMouseMonitorIfNeeded() {
        guard globalMouseMonitor == nil else { return }
        // Global monitors only fire for events in OTHER applications — clicks
        // inside our menu bar window or the QuickLook panel itself do NOT
        // trigger this, so text selection/copy inside the panel still works.
        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in self.close() }
        }
    }

    private func removeGlobalMouseMonitor() {
        if let monitor = globalMouseMonitor {
            NSEvent.removeMonitor(monitor)
        }
        globalMouseMonitor = nil
    }

    // MARK: - Private

    private func show(skill: Skill, translationManager: TranslationManager, anchorWindow: NSWindow?) {
        let panelWidth: CGFloat = 500
        let rect = panelRect(panelWidth: panelWidth, anchorWindow: anchorWindow)

        let content = QuickLookView(
            skill: skill,
            translationManager: translationManager,
            onClose: { [weak self] in self?.close() }
        )
        .preferredColorScheme(.dark)

        if let existing = panel {
            existing.contentView = NSHostingView(rootView: content)
            existing.setFrame(rect, display: true, animate: existing.isVisible)
            existing.orderFront(nil)
        } else {
            let p = NSPanel(
                contentRect: rect,
                styleMask: [.titled, .nonactivatingPanel, .fullSizeContentView],
                backing: .buffered,
                defer: false
            )
            p.isMovableByWindowBackground = true
            p.titlebarAppearsTransparent = true
            p.titleVisibility = .hidden
            p.backgroundColor = .clear
            p.isOpaque = false
            p.level = .popUpMenu
            p.hasShadow = true
            p.hidesOnDeactivate = false
            p.appearance = NSAppearance(named: .darkAqua)
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            p.contentView = NSHostingView(rootView: content)
            p.orderFrontRegardless()
            panel = p
        }

        currentSkillId = skill.id
        installKeyMonitorIfNeeded()
        installGlobalMouseMonitorIfNeeded()
    }

    private func panelRect(panelWidth: CGFloat, anchorWindow: NSWindow?) -> NSRect {
        guard let anchor = anchorWindow?.frame else {
            let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
            return NSRect(
                x: screen.midX - panelWidth / 2,
                y: screen.midY - 400,
                width: panelWidth,
                height: 800
            )
        }

        let screen = anchorWindow?.screen?.visibleFrame ?? NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let gap: CGFloat = 6
        let panelHeight = min(anchor.height * 2, screen.height)

        // Align top edge with anchor window, extend downward
        let topY = anchor.maxY
        let originY = max(topY - panelHeight, screen.minY)

        return NSRect(
            x: anchor.minX - panelWidth - gap,
            y: originY,
            width: panelWidth,
            height: panelHeight
        )
    }
}
