import AppKit
import Carbon
import SwiftUI
import UniformTypeIdentifiers

@MainActor
private enum AppIconCache {
    private static let cache = NSCache<NSString, NSImage>()

    static func icon(for bundleIdentifier: String, appPath: String?) -> NSImage {
        let key = bundleIdentifier as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }
        let image: NSImage
        if let appPath, FileManager.default.fileExists(atPath: appPath) {
            image = NSWorkspace.shared.icon(forFile: appPath)
        } else if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) {
            image = NSWorkspace.shared.icon(forFile: url.path)
        } else {
            image = NSWorkspace.shared.icon(for: .applicationBundle)
        }
        cache.setObject(image, forKey: key)
        return image
    }
}

struct AppIconView: View {
    let appPath: String?
    let bundleIdentifier: String
    var size: CGFloat = 22

    var body: some View {
        Image(nsImage: AppIconCache.icon(for: bundleIdentifier, appPath: appPath))
            .resizable()
            .interpolation(.high)
            .aspectRatio(contentMode: .fit)
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
    }
}

struct AppRulesView: View {
    @ObservedObject var coordinator: AppCoordinator
    @ObservedObject var inputSourceManager: InputSourceManager

    @State private var selectedRuleID: UUID?
    @State private var hoveredRuleID: UUID?
    @State private var isDropTargeted: Bool = false
    @State private var keyMonitor: Any?
    private var language: AppLanguage { coordinator.config.language }

    private var inheritedInputSourceLabel: String {
        let defaultID = coordinator.config.defaultInputSourceID
        guard !defaultID.isEmpty else { return language.text("rules.keepCurrent") }
        let name = inputSourceManager.info(for: defaultID)?.localizedName ?? language.text("rules.sourceUnavailable")
        return language.text("rules.followDefault", name)
    }

    var body: some View {
        VStack(spacing: 12) {
            // Main floating rounded table container
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    Text(language.text("common.icon"))
                        .frame(width: 66, alignment: .center)
                    TableHeaderDivider()
                    Text(language.text("rules.application"))
                        .frame(maxWidth: .infinity, alignment: .center)
                    TableHeaderDivider()
                    Text(language.text("common.inputSource"))
                        .frame(width: 196, alignment: .center)
                    TableHeaderDivider()
                    Spacer().frame(width: 16)
                }
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.primary.opacity(0.82))
                .frame(height: 30)

                Rectangle()
                    .fill(AppTheme.tableHeaderSeparator)
                    .frame(height: 0.75)

                if coordinator.config.appRules.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: isDropTargeted ? "arrow.down.doc.fill" : "app.badge.checkmark")
                            .font(.system(size: 28))
                            .foregroundStyle(.secondary)
                        Text(language.text("rules.empty"))
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(coordinator.config.appRules) { rule in
                                appRuleRow(rule)
                            }
                        }
                        .padding(.vertical, 6)
                    }
                }
            }
            .floatingPanelSurface(cornerRadius: 13)
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .strokeBorder(
                        isDropTargeted ? AppTheme.systemBlue : Color.clear,
                        style: StrokeStyle(lineWidth: 2, dash: [6, 4])
                    )
            )
            .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
                handleDroppedApps(providers)
            }

            // Bottom bar OUTSIDE the table card
            HStack(spacing: 8) {
                TactileButton(onBackdrop: true, cornerRadius: 7) {
                    pickAppFromPanel()
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.primary)
                        .frame(width: 32, height: 26)
                }
                .help(language.text("rules.addApp"))

                TactileButton(onBackdrop: true, isDisabled: selectedRuleID == nil, cornerRadius: 7) {
                    deleteSelectedRule()
                } label: {
                    Image(systemName: "minus")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.primary)
                        .frame(width: 32, height: 26)
                }
                .help(language.text("rules.removeAppHelp"))

                Spacer()

                HStack(spacing: 10) {
                    Text(language.text("rules.globalDefault"))
                        .font(.system(size: 13))
                        .foregroundStyle(.primary)

                    CleanInputSourceDropdown(
                        inputSourceManager: inputSourceManager,
                        selection: Binding(
                            get: { coordinator.config.defaultInputSourceID },
                            set: { newValue in
                                coordinator.config.defaultInputSourceID = newValue
                                coordinator.saveConfig()
                            }
                        ),
                        emptyLabel: language.text("rules.keepCurrent"),
                        width: 158,
                        onBackdrop: true
                    )
                }
            }
            .padding(.top, 2)
        }
        .onAppear {
            installDeleteKeyMonitor()
        }
        .onDisappear {
            removeDeleteKeyMonitor()
        }
    }

    @ViewBuilder
    private func appRuleRow(_ rule: AppRule) -> some View {
        let isSelected = (selectedRuleID == rule.id)
        let isHovered = (hoveredRuleID == rule.id)

        HStack(spacing: 0) {
            AppIconView(appPath: rule.appPath, bundleIdentifier: rule.bundleIdentifier, size: 22)
                .frame(width: 66, alignment: .center)

            Text(rule.displayName(in: language))
                .font(.system(size: 13))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .padding(.leading, 12)
                .frame(maxWidth: .infinity, alignment: .leading)

            CleanInputSourceDropdown(
                inputSourceManager: inputSourceManager,
                selection: Binding(
                    get: { rule.enabled ? rule.inputSourceID : "" },
                    set: { newVal in
                        updateRule(rule.id) {
                            $0.inputSourceID = newVal
                            $0.enabled = true
                        }
                    }
                ),
                emptyLabel: inheritedInputSourceLabel,
                width: 162
            )
            .frame(width: 196, alignment: .center)

            Spacer().frame(width: 16)
        }
        .frame(height: 34)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(
                    isSelected
                        ? AppTheme.systemBlue.opacity(0.16)
                        : (isHovered ? Color.primary.opacity(0.045) : Color.clear)
                )
                .padding(.horizontal, 6)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            selectedRuleID = rule.id
        }
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.10)) {
                hoveredRuleID = hovering ? rule.id : (hoveredRuleID == rule.id ? nil : hoveredRuleID)
            }
        }
        .contextMenu {
            Button(language.text("rules.removeRule"), role: .destructive) {
                coordinator.deleteAppRule(rule.id)
                if selectedRuleID == rule.id { selectedRuleID = nil }
            }
        }
    }

    private func deleteSelectedRule() {
        guard let id = selectedRuleID else { return }
        let rules = coordinator.config.appRules
        let nextSelection: UUID?
        if let idx = rules.firstIndex(where: { $0.id == id }) {
            if idx + 1 < rules.count {
                nextSelection = rules[idx + 1].id
            } else if idx > 0 {
                nextSelection = rules[idx - 1].id
            } else {
                nextSelection = nil
            }
        } else {
            nextSelection = nil
        }

        coordinator.deleteAppRule(id)
        selectedRuleID = nextSelection
    }

    private func installDeleteKeyMonitor() {
        removeDeleteKeyMonitor()
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let code = Int(event.keyCode)
            guard code == kVK_Delete || code == kVK_ForwardDelete else {
                return event
            }
            guard selectedRuleID != nil,
                  event.modifierFlags.intersection([.command, .option, .control]).isEmpty,
                  !(NSApp.keyWindow?.firstResponder is NSTextView) else {
                return event
            }
            deleteSelectedRule()
            return nil
        }
    }

    private func removeDeleteKeyMonitor() {
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            self.keyMonitor = nil
        }
    }

    private func updateRule(_ id: UUID, mutate: (inout AppRule) -> Void) {
        guard let idx = coordinator.config.appRules.firstIndex(where: { $0.id == id }) else { return }
        mutate(&coordinator.config.appRules[idx])
        coordinator.saveConfig()
    }

    private func addAppURL(_ url: URL) {
        guard url.pathExtension.lowercased() == "app",
              let bundle = Bundle(url: url),
              let bundleID = bundle.bundleIdentifier else {
            return
        }
        let displayName = (bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
            ?? (bundle.object(forInfoDictionaryKey: "CFBundleName") as? String)
            ?? url.deletingPathExtension().lastPathComponent
        coordinator.addOrUpdateAppRule(
            bundleIdentifier: bundleID,
            appName: displayName,
            appPath: url.path,
            inputSourceID: ""
        )
    }

    private func handleDroppedApps(_ providers: [NSItemProvider]) -> Bool {
        var accepted = false
        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                accepted = true
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                    let url: URL?
                    if let data = item as? Data {
                        url = URL(dataRepresentation: data, relativeTo: nil)
                    } else {
                        url = item as? URL
                    }
                    guard let url else { return }
                    Task { @MainActor in
                        addAppURL(url)
                    }
                }
            }
        }
        return accepted
    }

    private func pickAppFromPanel() {
        let panel = NSOpenPanel()
        panel.title = language.text("rules.appPicker")
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowedContentTypes = [.applicationBundle]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false

        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            addAppURL(url)
        }
    }
}
