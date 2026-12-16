import SwiftUI

/// One icon the user can keep in the menu bar. Click to switch.
struct IconTile<Icon: View>: View {
    let name: String
    let isKept: Bool
    let action: () -> Void
    @ViewBuilder let icon: Icon

    @State private var isHovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            VStack(spacing: 7) {
                icon
                    .frame(width: 38, height: 38)
                    .saturation(isKept ? 1 : 0.35)
                    .opacity(isKept ? 1 : 0.62)
                    .overlay(alignment: .bottomTrailing) { badge.offset(x: 5, y: 4) }
                Text(name)
                    .font(.system(size: 11, weight: isKept ? .medium : .regular))
                    .foregroundStyle(isKept ? .primary : .secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .padding(.horizontal, 6)
            .padding(.top, 11)
            .padding(.bottom, 8)
            .frame(maxWidth: .infinity)
            .background(fill, in: .rect(cornerRadius: 12, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(isKept ? Color.accentColor.opacity(0.55) : .clear, lineWidth: 1.5)
            }
            .contentShape(.rect(cornerRadius: 12))
        }
        .buttonStyle(PressableStyle())
        .onHover { isHovered = $0 }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: isKept)
        .animation(.easeOut(duration: 0.12), value: isHovered)
        .help(help)
        .accessibilityLabel(name)
        .accessibilityValue(isKept ? "Stays visible" : "Hides")
        .accessibilityAddTraits(isKept ? .isSelected : [])
    }

    private var fill: Color {
        if isKept { return .accentColor.opacity(isHovered ? 0.18 : 0.12) }
        return .primary.opacity(isHovered ? 0.07 : 0)
    }

    @ViewBuilder private var badge: some View {
        if isKept {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 15, weight: .semibold)).symbolRenderingMode(.palette)
                .foregroundStyle(.white, Color.accentColor)
                .transition(.scale.combined(with: .opacity))
        }
    }

    private var help: String {
        isKept ? "\(name) stays in the menu bar. Click to hide it." : "\(name) hides. Click to keep it in the menu bar."
    }
}

struct PressableStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
            .animation(.spring(duration: 0.2), value: configuration.isPressed)
    }
}
