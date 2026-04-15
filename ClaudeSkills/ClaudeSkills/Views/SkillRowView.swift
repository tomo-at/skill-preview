import SwiftUI

struct SkillRowView: View {
    let skill: Skill
    let isSelected: Bool

    @State private var isHovered = false
    @State private var isButtonHovered = false
    @State private var isCopied = false
    @State private var copyTask: Task<Void, Never>?

    private var backgroundColor: Color {
        if isSelected {
            return Color(hex: "#E8651A").opacity(0.2)
        } else if isHovered {
            return Color.white.opacity(0.06)
        } else {
            return Color.clear
        }
    }

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(skill.slashCommand)
                    .font(.system(size: 13, weight: .medium, design: .monospaced))
                    .foregroundColor(.white)

                if !skill.purpose.isEmpty {
                    Text(skill.purpose)
                        .font(.system(size: 11))
                        .foregroundColor(Color(hex: "#888888"))
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }

            Spacer(minLength: 8)

            if isHovered {
                Button {
                    copySlashCommand()
                } label: {
                    Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(isCopied ? Color(hex: "#E8651A") : (isButtonHovered ? .white : Color(hex: "#BBBBBB")))
                        .frame(width: 24, height: 24)
                        .background(
                            RoundedRectangle(cornerRadius: 4)
                                .fill(Color.white.opacity(isButtonHovered ? 0.12 : 0))
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .onHover { hovered in
                    withAnimation(.easeInOut(duration: 0.12)) {
                        isButtonHovered = hovered
                    }
                }
                .transition(.opacity.animation(.easeInOut(duration: 0.12)))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(backgroundColor)
        .cornerRadius(6)
        .onHover { hovered in
            withAnimation(.easeInOut(duration: 0.12)) {
                isHovered = hovered
            }
        }
        .contentShape(Rectangle())
    }

    // MARK: - Copy

    private func copySlashCommand() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(skill.slashCommand, forType: .string)

        copyTask?.cancel()
        withAnimation { isCopied = true }
        copyTask = Task {
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                withAnimation { isCopied = false }
            }
        }
    }
}
