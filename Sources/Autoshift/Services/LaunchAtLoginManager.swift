import Foundation
import ServiceManagement

enum LaunchAtLoginManager {
    private static let launchAgentLabel = "com.autoshift.app"

    private static var launchAgentURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/\(launchAgentLabel).plist")
    }

    static func isEnabled() -> Bool {
        if SMAppService.mainApp.status == .enabled {
            return true
        }
        return FileManager.default.fileExists(atPath: launchAgentURL.path)
    }

    @discardableResult
    static func setEnabled(_ enabled: Bool) -> Bool {
        if enabled {
            // Try native macOS 13+ SMAppService first when running from an .app bundle
            if Bundle.main.bundleURL.pathExtension == "app" {
                do {
                    try SMAppService.mainApp.register()
                    removeFallbackLaunchAgent()
                    return true
                } catch {
                    NSLog("[Autoshift] SMAppService register failed, falling back to LaunchAgent: \(error.localizedDescription)")
                }
            }
            return writeFallbackLaunchAgent()
        } else {
            var ok = true
            if SMAppService.mainApp.status == .enabled {
                do {
                    try SMAppService.mainApp.unregister()
                } catch {
                    NSLog("[Autoshift] SMAppService unregister failed: \(error.localizedDescription)")
                    ok = false
                }
            }
            removeFallbackLaunchAgent()
            return ok
        }
    }

    private static func writeFallbackLaunchAgent() -> Bool {
        let executablePath = Bundle.main.executablePath ?? ProcessInfo.processInfo.arguments.first ?? ""
        guard !executablePath.isEmpty else { return false }

        let plist: [String: Any] = [
            "Label": launchAgentLabel,
            "ProgramArguments": [executablePath],
            "RunAtLoad": true,
            "KeepAlive": false
        ]

        do {
            let dir = launchAgentURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
            try data.write(to: launchAgentURL, options: [.atomic])
            return true
        } catch {
            NSLog("[Autoshift] Failed to write LaunchAgent plist: \(error.localizedDescription)")
            return false
        }
    }

    private static func removeFallbackLaunchAgent() {
        try? FileManager.default.removeItem(at: launchAgentURL)
    }
}
