import SwiftUI
import WebKit
import Translation

// MARK: - WKWebView Bridge

struct MarkdownWebView: NSViewRepresentable {
    let html: String

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.setValue(false, forKey: "drawsBackground")
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        webView.loadHTMLString(html, baseURL: nil)
    }
}

// MARK: - Quick Look Panel

struct QuickLookView: View {
    let skill: Skill
    @ObservedObject var translationManager: TranslationManager
    let onClose: () -> Void

    @State private var showJapanese = true
    @State private var translatedContent: String?
    @State private var isTranslating = false
    @State private var translationConfig: TranslationSession.Configuration?

    private var displayContent: String {
        if showJapanese, let translated = translatedContent {
            return translated
        }
        return skill.rawContent
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
                .background(Color(hex: "#2a2a2a"))
            MarkdownWebView(html: MarkdownToHTML.convert(displayContent))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .ignoresSafeArea(.container, edges: .top)
        .background(.ultraThinMaterial)
        .preferredColorScheme(.dark)
        .onAppear {
            loadTranslationIfNeeded()
        }
        .onChange(of: skill.id) { _, _ in
            // Reset when skill changes
            translatedContent = nil
            translationConfig = nil
            isTranslating = false
            loadTranslationIfNeeded()
        }
        .translationTask(translationConfig) { session in
            await performTranslation(session: session)
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(skill.displayName)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)
                Text(skill.slashCommand)
                    .font(.system(size: 12, weight: .regular, design: .monospaced))
                    .foregroundColor(Color(hex: "#E8651A"))
            }

            Spacer()

            // EN/JP toggle
            Button {
                toggleLanguage()
            } label: {
                HStack(spacing: 4) {
                    if isTranslating {
                        ProgressView()
                            .controlSize(.mini)
                            .scaleEffect(0.7)
                    }
                    Text(showJapanese ? "JP" : "EN")
                        .font(.system(size: 11, weight: .semibold))
                }
                .foregroundColor(showJapanese ? Color(hex: "#E8651A") : Color(hex: "#888888"))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 5)
                        .fill(showJapanese ? Color(hex: "#E8651A").opacity(0.15) : Color(hex: "#2a2a2a"))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 5)
                        .stroke(showJapanese ? Color(hex: "#E8651A").opacity(0.4) : Color(hex: "#3a3a3a"), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)

            // Close button
            Button {
                onClose()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(Color(hex: "#888888"))
                    .frame(width: 22, height: 22)
                    .background(Color(hex: "#2a2a2a"))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(Color(hex: "#111111").opacity(0.6))
    }

    // MARK: - Translation Logic

    private func loadTranslationIfNeeded() {
        if let cached = translationManager.cachedTranslation(for: skill) {
            translatedContent = cached
        } else if showJapanese {
            triggerTranslation()
        }
    }

    private func toggleLanguage() {
        showJapanese.toggle()
        if showJapanese && translatedContent == nil && !isTranslating {
            triggerTranslation()
        }
    }

    private func triggerTranslation() {
        guard #available(macOS 14.0, *) else { return }
        guard translationConfig == nil else { return }
        isTranslating = true
        translationConfig = TranslationSession.Configuration(
            source: Locale.Language(identifier: "en"),
            target: Locale.Language(identifier: "ja")
        )
    }

    private func performTranslation(session: TranslationSession) async {
        defer {
            Task { @MainActor in
                isTranslating = false
                translationConfig = nil
            }
        }

        do {
            let lines = skill.rawContent.components(separatedBy: "\n")
            var requests: [TranslationSession.Request] = []
            var lineIndices: [Int] = []

            for (index, line) in lines.enumerated() {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if !trimmed.isEmpty && !trimmed.hasPrefix("```") {
                    requests.append(TranslationSession.Request(sourceText: line, clientIdentifier: "\(index)"))
                    lineIndices.append(index)
                }
            }

            guard !requests.isEmpty else { return }

            var translatedLines = lines
            let responses = try await session.translations(from: requests)
            for response in responses {
                if let idStr = response.clientIdentifier,
                   let idx = Int(idStr),
                   idx < translatedLines.count {
                    translatedLines[idx] = response.targetText
                }
            }

            let result = translatedLines.joined(separator: "\n")

            await MainActor.run {
                translatedContent = result
                translationManager.store(translation: result, for: skill)
            }
        } catch {
            await MainActor.run {
                translatedContent = skill.rawContent
            }
        }
    }
}
