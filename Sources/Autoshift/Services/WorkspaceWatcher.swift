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
    private(set) var currentApp: ActiveAppSnapshot?

    init() {
        currentApp = Self.frontmostAppSnapshot()
        start()
    }

    deinit {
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

        let unhideObs = center.addObserver(
            forName: NSWorkspace.didUnhideApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            Task { @MainActor in
                self?.handleActivatedApplication(app)
            }
        }
        observers.append(unhideObs)

        let deactivateObs = center.addObserver(
            forName: NSWorkspace.didDeactivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.refreshFrontmostApp(notify: true)
            }
        }
        observers.append(deactivateObs)

        let spaceObs = center.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.refreshFrontmostApp(notify: true)
            }
        }
        observers.append(spaceObs)
    }

    private func handleActivatedApplication(_ app: NSRunningApplication?) {
        let targetApp = app ?? NSWorkspace.shared.frontmostApplication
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
