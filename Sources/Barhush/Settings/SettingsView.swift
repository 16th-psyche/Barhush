import SwiftUI

enum HideDelay {
    static func name(_ seconds: Int) -> String {
        switch seconds {
        case 0: "Only when I click"
        case 60: "1 minute"
        default: "\(seconds) seconds"
        }
    }
}

struct SettingsView: View {
    @Bindable var preferences: Preferences
    let controller: HidingController
    let catalog: AppCatalog
    let login: LoginItem
    let updater: Updater
    let maxHeight: CGFloat

    @State private var showsAllApps = false
    @State private var isReopening = false
    @State private var contentHeight: CGFloat?
    private static let columns = 5

    /// A kept app whose icon macOS may be hiding anyway.
    private var doubtfulApp: MenuBarApp? {
        catalog.likely.first { $0.mayNeedReopening && preferences.keptApps.contains($0.id) }
    }

    /// Scrolls only on a screen too short for all of it.
    var body: some View {
        ScrollView {
            content.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(width: 520, height: contentHeight.map { min($0, maxHeight) })
        .frame(maxHeight: maxHeight)
        .background(.background)
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 22) {
            MenuBarPreview(apps: catalog.likely, systemItems: catalog.systemItems,
                           preferences: preferences, controller: controller)
            if let problem = controller.problem { ProblemBanner(text: problem) }
            keepSection
            behaviourSection
            footer
        }
        .padding(.horizontal, 24)
        .padding(.top, 14)
        .padding(.bottom, 18)
        .frame(width: 520)
    }

    // MARK: - Keep visible

    private var keepSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle("Always keep visible", "Click an icon to keep it out. The rest hides behind the arrow.")
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: Self.columns), spacing: 6) {
                    ForEach(catalog.systemItems) { item in
                        IconTile(name: item.name, isKept: !preferences.hiddenSystemItems.contains(item.id)) {
                            preferences.hiddenSystemItems.formSymmetricDifference([item.id])
                        } icon: {
                            Image(systemName: item.symbol)
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(.white)
                                .frame(width: 32, height: 32)
                                .background(Color(red: 0.27, green: 0.45, blue: 0.53).gradient,
                                            in: .rect(cornerRadius: 8, style: .continuous))
                        }
                    }
                    ForEach(catalog.likely) { tile($0) }
                    if showsAllApps { ForEach(catalog.others) { tile($0) } }
                }
                .padding(8)
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(height: gridHeight)
            .card()

            HStack(alignment: .firstTextBaseline) {
                if let app = doubtfulApp {
                    Text("\(app.name) still hiding? It was just updated, so macOS may not recognise it yet.")
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Button("Reopen it") { reopen(app) }
                        .controlSize(.small).fixedSize().disabled(isReopening)
                        .help("Quits \(app.name) and opens it again.")
                }
                Spacer(minLength: 12)
                if !catalog.others.isEmpty {
                    Button(showsAllApps ? "Show fewer" : "Show all running apps") { showsAllApps.toggle() }
                        .buttonStyle(.link).font(.system(size: 11))
                        .fixedSize()
                }
            }
            .padding(.horizontal, 4)
        }
    }

    private func tile(_ app: MenuBarApp) -> some View {
        IconTile(name: app.name, isKept: preferences.keptApps.contains(app.id)) {
            preferences.keptApps.formSymmetricDifference([app.id])
        } icon: {
            AppIcon(url: app.url, size: 38)
        }
    }

    private func reopen(_ app: MenuBarApp) {
        isReopening = true
        Task {
            await catalog.reopen(app)
            catalog.refresh(kept: preferences.keptApps)
            controller.refresh()
            isReopening = false
        }
    }

    private var gridHeight: CGFloat {
        let count = catalog.systemItems.count + catalog.likely.count + (showsAllApps ? catalog.others.count : 0)
        let rows = max(1, (count + Self.columns - 1) / Self.columns)
        return min(CGFloat(rows) * 84 + 10, 262)
    }

    // MARK: - Behaviour

    private var behaviourSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle("Behaviour")
            VStack(spacing: 0) {
                SettingRow("Hide again after") {
                    Picker("Hide again after", selection: $preferences.hideDelay) {
                        ForEach(Preferences.hideDelays, id: \.self) { Text(HideDelay.name($0)).tag($0) }
                    }
                    .labelsHidden().pickerStyle(.menu).fixedSize()
                }
                Divider().padding(.leading, 14)
                SettingRow("Arrow style") {
                    HStack(spacing: 4) {
                        ForEach(ChevronStyle.allCases) { style in
                            StyleSwatch(style: style, isSelected: preferences.chevronStyle == style) {
                                preferences.chevronStyle = style
                            }
                        }
                    }
                }
                Divider().padding(.leading, 14)
                SettingRow("Open at login", detail: login.needsApproval ? "Waiting for your OK in System Settings." : nil) {
                    if login.needsApproval {
                        Button("Open System Settings") { login.openSystemSettings() }.controlSize(.small)
                    }
                    Toggle("Open at login", isOn: Binding(get: { login.isOn }, set: { login.set($0) }))
                        .labelsHidden().toggleStyle(.switch).controlSize(.small)
                }
                Divider().padding(.leading, 14)
                SettingRow("Update automatically") {
                    Toggle("Update automatically", isOn: $preferences.updatesAutomatically)
                        .labelsHidden().toggleStyle(.switch).controlSize(.small)
                }
                Divider().padding(.leading, 14)
                updateRow
            }
            .card()
        }
    }

    private var updateRow: some View {
        SettingRow("Barhush \(Updater.ownVersion)", detail: updateStatus) {
            switch updater.state {
            case .checking, .installing:
                ProgressView().controlSize(.small)
            case .available:
                Button("Update and Restart") { Task { await updater.installUpdate() } }
                    .controlSize(.small).buttonStyle(.borderedProminent)
            case .failed:
                Button("Download Page") { NSWorkspace.shared.open(Updater.downloadPage) }.controlSize(.small)
                Button("Try Again") { Task { await updater.check() } }.controlSize(.small)
            case .idle, .upToDate:
                Button("Check for Updates") { Task { await updater.check() } }.controlSize(.small)
            }
        }
    }

    private var updateStatus: String {
        switch updater.state {
        case .checking: return "Checking…"
        case .installing: return "Updating. Barhush restarts in a moment."
        case .available(let release): return "Version \(release.version) is ready."
        case .failed(let reason): return reason
        case .upToDate: return "You have the latest version."
        case .idle:
            guard let last = preferences.lastUpdateCheck else { return "Not checked yet." }
            return "Last checked \(last.formatted(.relative(presentation: .named)))."
        }
    }

    private var footer: some View {
        HStack(spacing: 6) {
            Image(systemName: "hand.raised.fill").font(.system(size: 10))
            Text("No tracking. Only contacts GitHub for updates.")
            Spacer()
            Button("Quit Barhush") { NSApp.terminate(nil) }
                .help("All your icons come back when Barhush quits.")
        }
        .font(.system(size: 11))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 4)
    }
}

// MARK: - Pieces

private struct SectionTitle: View {
    let title: String
    let detail: String?

    init(_ title: String, _ detail: String? = nil) {
        self.title = title
        self.detail = detail
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 14, weight: .semibold)).accessibilityAddTraits(.isHeader)
            if let detail { Text(detail).font(.system(size: 12)).foregroundStyle(.secondary) }
        }
        .padding(.horizontal, 4)
    }
}

private struct SettingRow<Control: View>: View {
    let title: String
    let detail: String?
    let control: Control

    init(_ title: String, detail: String? = nil, @ViewBuilder control: () -> Control) {
        self.title = title
        self.detail = detail
        self.control = control()
    }

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13))
                if let detail { Text(detail).font(.system(size: 11)).foregroundStyle(.secondary) }
            }
            Spacer()
            control
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 46)
    }
}

private struct StyleSwatch: View {
    let style: ChevronStyle
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: style.symbol(hidden: true))
                .font(.system(size: style.pointSize + 1, weight: .semibold))
                .foregroundStyle(isSelected ? Color.accentColor : .primary.opacity(0.7))
                .frame(width: 36, height: 26)
                .background(isSelected ? Color.accentColor.opacity(0.16) : .primary.opacity(0.05),
                            in: .rect(cornerRadius: 7, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(isSelected ? Color.accentColor.opacity(0.6) : .clear, lineWidth: 1.5)
                }
                .contentShape(.rect)
        }
        .buttonStyle(PressableStyle())
        .help(style.name)
        .accessibilityLabel(style.name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct ProblemBanner: View {
    let text: String

    var body: some View {
        Label(text, systemImage: "exclamationmark.triangle.fill")
            .font(.system(size: 12))
            .symbolRenderingMode(.multicolor)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(.orange.opacity(0.12), in: .rect(cornerRadius: 10, style: .continuous))
    }
}

private extension View {
    func card() -> some View {
        background(.primary.opacity(0.035), in: .rect(cornerRadius: 14, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.primary.opacity(0.08))
            }
            .clipShape(.rect(cornerRadius: 14, style: .continuous))
    }
}
