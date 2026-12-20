import AppKit
import Foundation

struct ActiveAppSnapshot: Equatable, Sendable {
    let bundleIdentifier: String
    let appName: String
    let processIdentifier: pid_t
    let appPath: String?
}

@MainActor
final class WorkspaceWatcher {
    var onActiveAppChanged: ((ActiveAppSnapshot) -> Void)?

    private var observers: [NSObjectProtocol] = []
    private var pendingRefreshTask: Task<Void, Never>?
    private(set) var currentApp: ActiveAppSnapshot?

    init() {
        currentApp = Self.frontmostAppSnapshot()
        start()
    }

    deinit {
        pendingRefreshTask?.cancel()
        let center = NSWorkspace.shared.notificationCenter
        for observer in observers {
            center.removeObserver(observer)
        }
    }

    static func frontmostAppSnapshot() -> ActiveAppSnapshot? {
        guard let app = NSWorkspace.shared.frontmostApplication,
              let bundleID = app.bundleIdentifier else {
            return nil
        }
        return ActiveAppSnapshot(
            bundleIdentifier: bundleID,
            appName: app.localizedName ?? bundleID,
            processIdentifier: app.processIdentifier,
            appPath: app.bundleURL?.path
        )
    }

    func refreshFrontmostApp(notify: Bool = true) {
        guard let snapshot = Self.frontmostAppSnapshot() else { return }
        applySnapshot(snapshot, notify: notify)
    }

    private func start() {
        let center = NSWorkspace.shared.notificationCenter

        let activateObs = center.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            Task { @MainActor in
                self?.handleActivatedApplication(app)
            }
        }
        observers.append(activateObs)

        let refreshEvents: [NSNotification.Name] = [
            NSWorkspace.didUnhideApplicationNotification,
            NSWorkspace.didDeactivateApplicationNotification,
            NSWorkspace.activeSpaceDidChangeNotification
        ]
        for name in refreshEvents {
            let obs = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in
                    self?.scheduleFrontmostRefresh()
                }
            }
            observers.append(obs)
        }
    }

    private func scheduleFrontmostRefresh() {
        pendingRefreshTask?.cancel()
        pendingRefreshTask = Task { [weak self] in
            guard (try? await Task.sleep(for: .milliseconds(25))) != nil, let self else { return }
            self.pendingRefreshTask = nil
            self.refreshFrontmostApp(notify: true)
        }
    }

    private func handleActivatedApplication(_ app: NSRunningApplication?) {
        pendingRefreshTask?.cancel()
        pendingRefreshTask = nil

        let targetApp: NSRunningApplication?
        if let app, app.isActive {
            targetApp = app
        } else {
            targetApp = NSWorkspace.shared.frontmostApplication
        }
        guard let targetApp, let bundleID = targetApp.bundleIdentifier else { return }
        let snapshot = ActiveAppSnapshot(
            bundleIdentifier: bundleID,
            appName: targetApp.localizedName ?? bundleID,
            processIdentifier: targetApp.processIdentifier,
            appPath: targetApp.bundleURL?.path
        )
        applySnapshot(snapshot, notify: true)
    }

    /// Deduplicates rapid didDeactivate + didActivate pairs for the same frontmost app.
    private func applySnapshot(_ snapshot: ActiveAppSnapshot, notify: Bool) {
        let changed = (currentApp != snapshot)
        currentApp = snapshot
        if notify && changed {
            onActiveAppChanged?(snapshot)
        }
    }
}
