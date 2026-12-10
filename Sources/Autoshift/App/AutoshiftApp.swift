import AppKit
import Foundation

@main
@MainActor
final class AutoshiftMain {
    private static let appDelegate = AppDelegate()

    static func main() {
        if CommandLine.arguments.contains("--self-test") {
            let ok = SelfTestRunner.runAll()
            exit(ok ? 0 : 1)
        }
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.delegate = appDelegate
        app.run()
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private static let reopenNotificationName = Notification.Name("com.autoshift.app.reopenPreferences")

    private var coordinator: AppCoordinator?
    private var statusBarController: StatusBarController?
    private var floatingIndicatorController: FloatingIndicatorController?
    private var preferencesWindowController: PreferencesWindowController?
    private var reopenObserver: NSObjectProtocol?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Single-instance check: if another Autoshift is already running, ask it to show preferences and exit.
        if let bundleID = Bundle.main.bundleIdentifier {
            let others = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
                .filter { $0.processIdentifier != ProcessInfo.processInfo.processIdentifier }
            if !others.isEmpty {
                DistributedNotificationCenter.default().post(
                    name: Self.reopenNotificationName,
                    object: nil
                )
                NSApp.terminate(nil)
                return
            }
        }

        setupMainMenu()

        let coordinator = AppCoordinator()
        self.coordinator = coordinator

        let statusBar = StatusBarController(coordinator: coordinator)
        self.statusBarController = statusBar

        let floating = FloatingIndicatorController(coordinator: coordinator, statusBar: statusBar)
        self.floatingIndicatorController = floating

        let prefs = PreferencesWindowController(coordinator: coordinator) {
            floating.previewNow()
        }
        self.preferencesWindowController = prefs

        coordinator.onOpenPreferences = { [weak prefs] in
            prefs?.showWindow()
        }

        coordinator.onStatusBarConfigChanged = { [weak statusBar] in
            statusBar?.updateVisibilityAndAppearance()
        }

        coordinator.onShowFloatingIndicator = { [weak floating] info in
            floating?.show(for: info)
        }

        coordinator.onHideFloatingIndicator = { [weak floating] in
            floating?.hide()
        }

        // Listen for second-launch reopen signal (essential when menu bar icon is hidden)
        reopenObserver = DistributedNotificationCenter.default().addObserver(
            forName: Self.reopenNotificationName,
            object: nil,
            queue: .main
        ) { [weak prefs] _ in
            Task { @MainActor in
                prefs?.showWindow()
            }
        }

        // Open Preferences on first launch or when explicitly requested via --show-window.
        let forceShowWindow = CommandLine.arguments.contains("--show-window")
        let hasConfiguredAnyRule = !coordinator.config.defaultInputSourceID.isEmpty
            || coordinator.config.appRules.contains(where: { !$0.inputSourceID.isEmpty })
            || !coordinator.config.shortcutRules.isEmpty
        if forceShowWindow || !hasConfiguredAnyRule {
            prefs.showWindow()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        preferencesWindowController?.showWindow()
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let reopenObserver {
            DistributedNotificationCenter.default().removeObserver(reopenObserver)
        }
        if let coordinator {
            coordinator.configStore.save(coordinator.config)
        }
    }

    private func setupMainMenu() {
        let mainMenu = NSMenu()

        // App menu
        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu(title: "Autoshift")
        appMenu.addItem(withTitle: "隐藏 Autoshift", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "退出 Autoshift", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)

        // Edit menu (enables ⌘C / ⌘V / ⌘X / ⌘A inside URL & name TextFields)
        let editMenuItem = NSMenuItem()
        let editMenu = NSMenu(title: "编辑")
        editMenu.addItem(withTitle: "撤销", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: "重做", action: Selector(("redo:")), keyEquivalent: "Z")
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "剪切", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "拷贝", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "粘贴", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "全选", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editMenuItem.submenu = editMenu
        mainMenu.addItem(editMenuItem)

        // Window menu (enables ⌘W to close preferences and hide Dock icon)
        let windowMenuItem = NSMenuItem()
        let windowMenu = NSMenu(title: "窗口")
        windowMenu.addItem(withTitle: "关闭", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        windowMenu.addItem(withTitle: "最小化", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        windowMenuItem.submenu = windowMenu
        mainMenu.addItem(windowMenuItem)

        NSApp.mainMenu = mainMenu
    }
}
