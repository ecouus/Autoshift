import AppKit
import Foundation

@MainActor
final class AppCoordinator: ObservableObject {
    @Published var config: AppConfig {
        didSet {
            if config.language != oldValue.language {
                onLanguageChanged?(config.language)
            }
            if config.floatingIndicatorStyle != oldValue.floatingIndicatorStyle {
                onHideFloatingIndicator?()
            }
            let appRulesChanged = config.appRules != oldValue.appRules
            if appRulesChanged {
                rebuildAppRuleLookup()
            }
            if appRulesChanged
                || config.isPaused != oldValue.isPaused
                || config.defaultInputSourceID != oldValue.defaultInputSourceID
                || config.shortcutRules != oldValue.shortcutRules {
                inputSourceManager.cancelPendingSwitch()
            }
        }
    }
    @Published var perDocumentInputSourceEnabled: Bool = false

    /// Not @Published: avoids triggering SwiftUI view diffs on every foreground app switch.
    private(set) var activeApp: ActiveAppSnapshot?
    private var appRuleLookup: [String: String] = [:]

    let configStore: ConfigStore
    let inputSourceManager: InputSourceManager
    let workspaceWatcher: WorkspaceWatcher
    let hotKeyManager: HotKeyManager

    var onOpenPreferences: (() -> Void)?
    var onLanguageChanged: ((AppLanguage) -> Void)?
    var onStatusBarConfigChanged: (() -> Void)?
    var onShowFloatingIndicator: ((InputSourceInfo) -> Void)?
    var onHideFloatingIndicator: (() -> Void)?
    var onRecordRegisteredShortcut: ((ShortcutRule) -> Bool)?
    private var language: AppLanguage { config.language }

    static var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.1.2"
    }

    init(configStore: ConfigStore = ConfigStore()) {
        self.configStore = configStore
        let saved = configStore.loadIfPresent()
        var loaded = saved ?? AppConfig()
        loaded.launchAtLogin = LaunchAtLoginManager.isEnabled()
        // Seed only when there is no usable saved config; an empty saved list is the user's choice.
        let shouldSeed = saved == nil
        if shouldSeed {
            loaded.appRules = Self.initialAppRules()
        }
        self.config = loaded

        self.inputSourceManager = InputSourceManager()
        self.workspaceWatcher = WorkspaceWatcher()
        self.hotKeyManager = HotKeyManager()

        self.activeApp = workspaceWatcher.currentApp
        self.perDocumentInputSourceEnabled = inputSourceManager.isPerDocumentInputSourceEnabled()

        rebuildAppRuleLookup()
        if shouldSeed {
            configStore.save(config)
        }

        wireCallbacks()
        applyRuntimeConfiguration()
    }

    // MARK: - Wiring

    private func wireCallbacks() {
        inputSourceManager.onInputSourceChanged = { [weak self] info in
            self?.onShowFloatingIndicator?(info)
        }

        workspaceWatcher.onActiveAppChanged = { [weak self] app in
            self?.handleActiveAppChanged(app)
        }

        hotKeyManager.onHotKeyTriggered = { [weak self] ruleID in
            self?.handleHotKeyTriggered(ruleID)
        }
    }

    private func applyRuntimeConfiguration() {
        hotKeyManager.updateHotKeys(config.isPaused ? [] : config.shortcutRules)
        onStatusBarConfigChanged?()
        if !config.showFloatingIndicator {
            onHideFloatingIndicator?()
        }
    }

    func boundInputSourceID(for bundleIdentifier: String) -> String? {
        appRuleLookup[bundleIdentifier]
    }

    private func rebuildAppRuleLookup() {
        var map: [String: String] = [:]
        map.reserveCapacity(config.appRules.count)
        for rule in config.appRules where rule.enabled && !rule.inputSourceID.isEmpty {
            if map[rule.bundleIdentifier] == nil {
                map[rule.bundleIdentifier] = rule.inputSourceID
            }
        }
        appRuleLookup = map
    }

    func saveConfig() {
        applyRuntimeConfiguration()
        configStore.saveAsync(config)
    }

    // MARK: - Active App & Rule Evaluation

    private func handleActiveAppChanged(_ app: ActiveAppSnapshot) {
        inputSourceManager.cancelPendingSwitch()
        activeApp = app
        applyRule(for: app)
    }

    /// Applies the rule for the app already in front, for moments without an activation event (launch, resume).
    func applyRuleForActiveApp() {
        guard let activeApp else { return }
        applyRule(for: activeApp)
    }

    private func applyRule(for app: ActiveAppSnapshot) {
        guard let targetID = targetInputSourceID(for: app.bundleIdentifier) else { return }
        performSwitch(to: targetID, delayMs: AppConfig.defaultSwitchDelayMs)
    }

    /// The explicit app rule wins, then the global default. Returns nil when no switch should happen.
    func targetInputSourceID(for bundleIdentifier: String) -> String? {
        guard !config.isPaused, bundleIdentifier != Bundle.main.bundleIdentifier else { return nil }
        if let ruleID = appRuleLookup[bundleIdentifier] { return ruleID }
        return config.defaultInputSourceID.isEmpty ? nil : config.defaultInputSourceID
    }

    private func handleHotKeyTriggered(_ ruleID: UUID) {
        guard !config.isPaused,
              let rule = config.shortcutRules.first(where: { $0.id == ruleID && $0.enabled }) else {
            return
        }
        if onRecordRegisteredShortcut?(rule) == true { return }
        performSwitch(to: rule.inputSourceID, delayMs: 0, showIndicatorEvenIfSame: true)
    }

    private func performSwitch(to inputSourceID: String, delayMs: Int, showIndicatorEvenIfSame: Bool = false) {
        guard !inputSourceID.isEmpty else { return }

        let started = inputSourceManager.selectInputSource(id: inputSourceID, delayMs: delayMs)

        if !started && showIndicatorEvenIfSame, let info = inputSourceManager.currentSource {
            onShowFloatingIndicator?(info)
        }
    }

    // MARK: - User Actions

    func togglePaused() {
        config.isPaused.toggle()
        saveConfig()
        applyRuleForActiveApp()
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        let success = LaunchAtLoginManager.setEnabled(enabled)
        config.launchAtLogin = success ? enabled : LaunchAtLoginManager.isEnabled()
        saveConfig()
    }

    /// An empty `inputSourceID` only adds the app; it never clears the binding of an app already listed.
    func addOrUpdateAppRule(bundleIdentifier: String, appName: String, appPath: String?, inputSourceID: String) {
        if let idx = config.appRules.firstIndex(where: { $0.bundleIdentifier == bundleIdentifier }) {
            guard !inputSourceID.isEmpty else { return }
            config.appRules[idx].inputSourceID = inputSourceID
            config.appRules[idx].enabled = true
        } else {
            let rule = AppRule(
                bundleIdentifier: bundleIdentifier,
                appName: appName,
                appPath: appPath,
                inputSourceID: inputSourceID
            )
            config.appRules.insert(rule, at: 0)
        }
        saveConfig()
    }

    func quickBindCurrentApp(to inputSourceID: String) {
        guard let app = activeApp ?? WorkspaceWatcher.frontmostAppSnapshot(),
              app.bundleIdentifier != Bundle.main.bundleIdentifier else {
            return
        }
        addOrUpdateAppRule(
            bundleIdentifier: app.bundleIdentifier,
            appName: app.appName,
            appPath: app.appPath,
            inputSourceID: inputSourceID
        )
        performSwitch(to: inputSourceID, delayMs: 0)
    }

    func deleteAppRule(_ id: UUID) {
        config.appRules.removeAll { $0.id == id }
        saveConfig()
    }

    func shortcutRule(for inputSourceID: String) -> ShortcutRule? {
        config.shortcutRules.first(where: { $0.inputSourceID == inputSourceID && $0.enabled })
    }

    /// Sources that still own a shortcut but are no longer installed or enabled in macOS.
    var unavailableShortcutSourceIDs: [String] {
        let available = Set(inputSourceManager.availableSources.map(\.id))
        var seen = Set<String>()
        return config.shortcutRules
            .filter { $0.enabled && !available.contains($0.inputSourceID) }
            .map(\.inputSourceID)
            .filter { seen.insert($0).inserted }
    }

    enum ShortcutAssignment {
        case saved
        case conflict([ShortcutRule])
        case unavailable
    }

    func setShortcut(_ rule: ShortcutRule, replacing confirmed: [ShortcutRule] = []) -> ShortcutAssignment {
        let matchesKey = { (other: ShortcutRule) in
            other.keyCode == rule.keyCode && other.carbonModifiers == rule.carbonModifiers
        }
        let conflicts = config.shortcutRules.filter { $0.inputSourceID != rule.inputSourceID && matchesKey($0) }
        if !conflicts.isEmpty && conflicts != confirmed { return .conflict(conflicts) }
        guard hotKeyManager.prepareHotKey(rule, isPaused: config.isPaused) else { return .unavailable }

        config.shortcutRules = config.shortcutRules.filter {
            $0.inputSourceID != rule.inputSourceID && !matchesKey($0)
        } + [rule]
        saveConfig()
        return .saved
    }

    func clearShortcut(for inputSourceID: String) {
        config.shortcutRules.removeAll { $0.inputSourceID == inputSourceID }
        saveConfig()
    }

    func exportRulesWithPanel() -> String? {
        let panel = NSSavePanel()
        panel.title = language.text("transfer.exportTitle")
        panel.nameFieldStringValue = "autoshift-rules.json"
        panel.allowedContentTypes = [.json]
        panel.canCreateDirectories = true

        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        do {
            try configStore.exportRules(from: config, to: url, appVersion: Self.appVersion)
            return language.text("transfer.exportSuccess", url.lastPathComponent)
        } catch {
            return language.text("transfer.exportFailure", error.localizedDescription)
        }
    }

    func importRulesWithPanel() -> String? {
        let panel = NSOpenPanel()
        panel.title = language.text("transfer.importTitle")
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false

        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        do {
            let pkg = try configStore.importRules(from: url)
            guard confirmImport(pkg) else { return nil }
            config.defaultInputSourceID = pkg.defaultInputSourceID
            config.appRules = pkg.appRules
            config.shortcutRules = pkg.shortcutRules
            saveConfig()
            return language.text("transfer.importSuccess", String(pkg.appRules.count), String(pkg.shortcutRules.count))
        } catch ConfigStore.ImportError.notRulesFile {
            return language.text("transfer.importFailure", language.text("transfer.notRulesFile"))
        } catch {
            return language.text("transfer.importFailure", error.localizedDescription)
        }
    }

    private func confirmImport(_ pkg: RulesExportPackage) -> Bool {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = language.text("transfer.confirmTitle")
        alert.informativeText = language.text(
            "transfer.confirmMessage",
            String(pkg.appRules.count),
            String(pkg.shortcutRules.count)
        )
        alert.addButton(withTitle: language.text("transfer.confirmReplace"))
        alert.addButton(withTitle: language.text("common.cancel"))
        return alert.runModal() == .alertFirstButtonReturn
    }

    private static func initialAppRules() -> [AppRule] {
        let selfID = Bundle.main.bundleIdentifier ?? ""
        var seeded: [AppRule] = []
        var seen = Set<String>()

        let builtinPresets: [(String, String, String)] = [
            ("com.apple.finder", "访达", "/System/Library/CoreServices/Finder.app")
        ]
        for (bid, name, path) in builtinPresets {
            seen.insert(bid)
            seeded.append(AppRule(bundleIdentifier: bid, appName: name, appPath: path, inputSourceID: ""))
        }

        let running = NSWorkspace.shared.runningApplications
            .filter { app in
                app.activationPolicy == .regular &&
                app.bundleIdentifier != nil &&
                app.bundleIdentifier != selfID
            }
            .sorted { ($0.localizedName ?? "") < ($1.localizedName ?? "") }

        for app in running {
            guard let bid = app.bundleIdentifier, !seen.contains(bid) else { continue }
            seen.insert(bid)
            seeded.append(
                AppRule(
                    bundleIdentifier: bid,
                    appName: app.localizedName ?? bid,
                    appPath: app.bundleURL?.path,
                    inputSourceID: ""
                )
            )
        }

        return seeded
    }

    func resetAllConfig() {
        var reset = AppConfig()
        reset.launchAtLogin = config.launchAtLogin
        reset.language = config.language
        reset.appRules = Self.initialAppRules()
        config = reset
        saveConfig()
    }

    func refreshPreferencesData() {
        refreshSystemStatus()
        inputSourceManager.refreshAvailableSources()
        inputSourceManager.refreshCurrentSource(notify: false)
    }

    func refreshSystemStatus() {
        let isEnabled = inputSourceManager.isPerDocumentInputSourceEnabled()
        if perDocumentInputSourceEnabled != isEnabled {
            perDocumentInputSourceEnabled = isEnabled
        }
    }
}
