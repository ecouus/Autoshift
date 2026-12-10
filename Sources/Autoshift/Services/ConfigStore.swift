import Foundation

final class ConfigStore: @unchecked Sendable {
    let configURL: URL
    private let ioQueue = DispatchQueue(label: "com.autoshift.config.io", qos: .utility)

    init(customURL: URL? = nil) {
        if let customURL {
            self.configURL = customURL
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support")
            let dir = appSupport.appendingPathComponent("Autoshift", isDirectory: true)
            self.configURL = dir.appendingPathComponent("config.json")
        }
    }

    func load() -> AppConfig {
        guard FileManager.default.fileExists(atPath: configURL.path) else {
            return AppConfig()
        }
        do {
            let data = try Data(contentsOf: configURL)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            return try decoder.decode(AppConfig.self, from: data)
        } catch {
            NSLog("[Autoshift] Failed to load config: \(error.localizedDescription)")
            return AppConfig()
        }
    }

    func save(_ config: AppConfig) {
        ioQueue.sync {
            writeConfig(config)
        }
    }

    func saveAsync(_ config: AppConfig) {
        ioQueue.async { [self] in
            writeConfig(config)
        }
    }

    private func writeConfig(_ config: AppConfig) {
        do {
            let dir = configURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(config)
            try data.write(to: configURL, options: [.atomic])
        } catch {
            NSLog("[Autoshift] Failed to save config: \(error.localizedDescription)")
        }
    }

    func exportRules(from config: AppConfig, to url: URL, appVersion: String) throws {
        let dir = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let pkg = RulesExportPackage(
            exportedAt: Date(),
            appVersion: appVersion,
            defaultInputSourceID: config.defaultInputSourceID,
            appRules: config.appRules,
            shortcutRules: config.shortcutRules
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(pkg)
        try data.write(to: url, options: [.atomic])
    }

    func importRules(from url: URL) throws -> RulesExportPackage {
        let data = try Data(contentsOf: url)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(RulesExportPackage.self, from: data)
    }
}
