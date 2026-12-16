import SwiftUI

/// A small stand-in for the real menu bar that follows every choice as it's made.
struct MenuBarPreview: View {
    let apps: [MenuBarApp]
    let systemItems: [SystemItem]
    let preferences: Preferences
    let controller: HidingController

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private static let maxIcons = 9

    private var isHidden: Bool { controller.isHidden }

    private var visibleApps: [MenuBarApp] {
        let shown = apps.filter { !isHidden || (preferences.keptApps.contains($0.id) && $0.canStayVisible) }
        return Array(shown.prefix(Self.maxIcons))
    }

    private var visibleSystemItems: [SystemItem] {
        systemItems.filter { !isHidden || !preferences.hiddenSystemItems.contains($0.id) }
    }

    var body: some View {
        VStack(spacing: 0) {
            bar
            Spacer(minLength: 0)
            caption
            Spacer(minLength: 0)
        }
        .frame(height: 148)
        .background { Backdrop() }
        .clipShape(.rect(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.white.opacity(0.14))
        }
        .shadow(color: .black.opacity(0.22), radius: 14, y: 7)
        .environment(\.colorScheme, .dark)
        .animation(reduceMotion ? nil : .spring(duration: 0.42, bounce: 0.16), value: isHidden)
        .animation(reduceMotion ? nil : .spring(duration: 0.42, bounce: 0.16), value: preferences.keptApps)
        .animation(reduceMotion ? nil : .spring(duration: 0.42, bounce: 0.16), value: preferences.hiddenSystemItems)
    }

    private var bar: some View {
        HStack(spacing: 11) {
            Spacer(minLength: 0)
            Button(action: controller.toggle) {
                Image(systemName: preferences.chevronStyle.symbol(hidden: isHidden))
                    .font(.system(size: preferences.chevronStyle.pointSize + 1, weight: .semibold))
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: 22, height: 20)
                    .background(.white.opacity(0.18), in: .rect(cornerRadius: 6, style: .continuous))
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isHidden ? "Show hidden icons" : "Hide icons")

            ForEach(visibleApps) { app in
                AppIcon(url: app.url, size: 17).transition(Self.tuck)
            }
            ForEach(visibleSystemItems) { item in
                Image(systemName: item.symbol).font(.system(size: 12, weight: .medium)).transition(Self.tuck)
            }
            Image(systemName: "switch.2").font(.system(size: 12, weight: .medium))
            TimelineView(.everyMinute) { context in
                Text(context.date, format: .dateTime.hour(.defaultDigits(amPM: .omitted)).minute())
                    .font(.system(size: 12, weight: .medium)).monospacedDigit()
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 13)
        .frame(height: 32)
        .background(.black.opacity(0.3))
    }

    private var caption: some View {
        VStack(spacing: 4) {
            Text(isHidden ? "All tidy" : "Everything’s out")
                .font(.system(size: 21, weight: .semibold, design: .rounded))
                .contentTransition(.opacity)
            Text(detail)
                .font(.system(size: 12.5))
                .foregroundStyle(.white.opacity(0.78))
                .contentTransition(.opacity)
        }
        .foregroundStyle(.white)
        .accessibilityElement(children: .combine)
    }

    private var detail: String {
        if isHidden { return "Click the arrow in your menu bar to bring your icons back." }
        if controller.problem != nil { return "Your icons are staying visible." }
        return preferences.hideDelay == 0
            ? "Click the arrow again to hide them."
            : "They hide again after \(HideDelay.name(preferences.hideDelay).lowercased())."
    }

    private static let tuck = AnyTransition.scale(scale: 0.4, anchor: .leading).combined(with: .opacity)
}

/// Calm dusk colours, so the white menu bar glyphs always read.
private struct Backdrop: View {
    var body: some View {
        MeshGradient(width: 3, height: 3, points: [
            [0, 0], [0.5, 0], [1, 0],
            [0, 0.5], [0.58, 0.46], [1, 0.5],
            [0, 1], [0.5, 1], [1, 1],
        ], colors: [
            Color(red: 0.07, green: 0.15, blue: 0.25), Color(red: 0.09, green: 0.22, blue: 0.33), Color(red: 0.13, green: 0.30, blue: 0.40),
            Color(red: 0.10, green: 0.24, blue: 0.35), Color(red: 0.19, green: 0.39, blue: 0.46), Color(red: 0.38, green: 0.47, blue: 0.48),
            Color(red: 0.21, green: 0.34, blue: 0.43), Color(red: 0.55, green: 0.47, blue: 0.44), Color(red: 0.78, green: 0.53, blue: 0.40),
        ])
    }
}

struct AppIcon: View {
    let url: URL
    let size: CGFloat

    var body: some View {
        Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
            .resizable()
            .interpolation(.high)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
