import Carbon
import Foundation

@MainActor
enum SelfTestRunner {
    static func runAll() -> Bool {
        var passed = 0
        var failed = 0

        func check(_ name: String, _ condition: Bool) {
            if condition {
                passed += 1
                print("  [PASS] \(name)")
            } else {
                failed += 1
                fputs("  [FAIL] \(name)\n", stderr)
            }
        }

        print("Running Autoshift self-tests...")

        // 1. Short badge heuristics
        check("badge ABC", InputSourceInfo.computeShortBadge(
            id: "com.apple.keylayout.ABC", name: "ABC", isASCII: true, languages: ["en"]
        ) == "ABC")
        check("badge Pinyin", InputSourceInfo.computeShortBadge(
            id: "com.apple.inputmethod.SCIM.ITABC", name: "简体拼音", isASCII: false, languages: ["zh-Hans"]
        ) == "拼")
        check("badge Squirrel", InputSourceInfo.computeShortBadge(
            id: "im.rime.inputmethod.Squirrel.Hans", name: "鼠须管", isASCII: false, languages: ["zh-Hans"]
        ) == "鼠")

        // 2. Shortcut formatting
        check("shortcut Ctrl+Opt+1", ShortcutFormatting.format(
            keyCode: UInt32(kVK_ANSI_1), carbonModifiers: UInt32(controlKey | optionKey)
        ) == "⌃⌥1")
        check("shortcut Shift+Cmd+E", ShortcutFormatting.format(
            keyCode: UInt32(kVK_ANSI_E), carbonModifiers: UInt32(cmdKey | shiftKey)
        ) == "⇧⌘E")

        // 3. ConfigStore round-trip, export/import, and legacy JSON compatibility
        do {
            let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("autoshift-test-\(UUID().uuidString)", isDirectory: true)
            try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: tempDir) }

            let store = ConfigStore(customURL: tempDir.appendingPathComponent("config.json"))
            var cfg = AppConfig()
            cfg.defaultInputSourceID = "com.apple.keylayout.ABC"
            cfg.floatingIndicatorStyle = .topCapsule
            cfg.language = AppLanguage.systemDefault == .english ? .simplifiedChinese : .english
            cfg.appRules = [
                AppRule(
                    bundleIdentifier: "com.apple.Terminal",
                    appName: "Terminal",
                    appPath: "/System/Applications/Utilities/Terminal.app",
                    inputSourceID: "com.apple.keylayout.ABC"
                )
            ]
            cfg.shortcutRules = [
                ShortcutRule(
                    inputSourceID: "com.apple.keylayout.ABC",
                    keyCode: UInt32(kVK_ANSI_1),
                    carbonModifiers: UInt32(controlKey | optionKey)
                )
            ]
            store.save(cfg)
            let loaded = store.load()
            check("ConfigStore save/load round-trip", loaded == cfg)

            var latest = cfg
            for index in 0..<12 {
                latest.defaultInputSourceID = "queued-\(index)"
                store.saveAsync(latest)
            }
            latest.defaultInputSourceID = "final"
            latest.floatingIndicatorStyle = .menuBar
            store.save(latest)
            check("ConfigStore final save follows queued writes", store.load() == latest)

            let exportURL = tempDir.appendingPathComponent("export.json")
            try store.exportRules(from: cfg, to: exportURL, appVersion: "1.0.0")
            let imported = try store.importRules(from: exportURL)
            check("ConfigStore export/import round-trip",
                  imported.defaultInputSourceID == cfg.defaultInputSourceID &&
                  imported.appRules == cfg.appRules &&
                  imported.shortcutRules == cfg.shortcutRules)

            // Legacy JSON containing deprecated forceEnglishPunctuation & positionRules should decode cleanly
            let legacyJSON = """
            {
              "schemaVersion": 1,
              "defaultInputSourceID": "com.apple.keylayout.ABC",
              "positionRules": [],
              "floating": { "enabled": false },
              "appRules": [
                {
                  "bundleIdentifier": "com.mitchellh.ghostty",
                  "appName": "Ghostty",
                  "inputSourceID": "com.apple.keylayout.ABC",
                  "forceEnglishPunctuation": true
                }
              ],
              "shortcutRules": []
            }
            """.data(using: .utf8)!
            let legacyDecoded = try JSONDecoder().decode(AppConfig.self, from: legacyJSON)
            check("Legacy config with forceEnglishPunctuation decodes cleanly",
                  legacyDecoded.appRules.first?.bundleIdentifier == "com.mitchellh.ghostty")
            check("Legacy floating settings keep visibility and default to the screen corner",
                  !legacyDecoded.showFloatingIndicator && legacyDecoded.floatingIndicatorStyle == .screenCorner)
            check("Legacy configurations use the system language", legacyDecoded.language == .systemDefault)
            let unknownStyle = Data(#"{"floatingIndicatorStyle":"unknown"}"#.utf8)
            let unknownStyleConfig = try JSONDecoder().decode(AppConfig.self, from: unknownStyle)
            check("Unknown floating styles fall back to the screen corner", unknownStyleConfig.floatingIndicatorStyle == .screenCorner)

            // Corrupted config should be backed up before returning default config
            let corruptDir = tempDir.appendingPathComponent("corrupt", isDirectory: true)
            try FileManager.default.createDirectory(at: corruptDir, withIntermediateDirectories: true)
            let corruptURL = corruptDir.appendingPathComponent("config.json")
            try Data("{not valid json".utf8).write(to: corruptURL)
            let corruptStore = ConfigStore(customURL: corruptURL)
            let fallbackConfig = corruptStore.load()
            let corruptFiles = try FileManager.default.contentsOfDirectory(atPath: corruptDir.path)
            check("Corrupted config falls back safely and creates backup",
                  fallbackConfig.appRules.isEmpty && corruptFiles.contains(where: { $0.hasPrefix("config.corrupted-") }))

            // Importing an unrelated JSON file must fail instead of producing an empty rule set
            let unrelatedURL = tempDir.appendingPathComponent("package.json")
            try Data(#"{"name":"demo","version":"1.0"}"#.utf8).write(to: unrelatedURL)
            var rejected = false
            do { _ = try store.importRules(from: unrelatedURL) } catch ConfigStore.ImportError.notRulesFile { rejected = true }
            check("Unrelated JSON is rejected on import", rejected)

            let spotlightRules = #"[{"bundleIdentifier":"com.apple.Spotlight","appName":"聚焦"},{"bundleIdentifier":"com.apple.finder","appName":"访达"}]"#
            let spotlightJSON = Data(#"{"appRules":\#(spotlightRules),"shortcutRules":[]}"#.utf8)
            check("Spotlight rules are dropped from saved configs and exports",
                  try JSONDecoder().decode(AppConfig.self, from: spotlightJSON).appRules.map(\.bundleIdentifier) == ["com.apple.finder"]
                  && JSONDecoder().decode(RulesExportPackage.self, from: spotlightJSON).appRules.map(\.bundleIdentifier) == ["com.apple.finder"])

            // Coordinator behavior against a temporary config. Paused, so no global hotkey gets registered.
            var saved = AppConfig()
            saved.isPaused = true
            saved.defaultInputSourceID = "test.default"
            saved.appRules = [AppRule(bundleIdentifier: "test.app", appName: "Test", inputSourceID: "test.bound")]
            saved.shortcutRules = [
                ShortcutRule(inputSourceID: "test.removed", keyCode: UInt32(kVK_ANSI_1), carbonModifiers: UInt32(controlKey))
            ]
            let coordinatorStore = ConfigStore(customURL: tempDir.appendingPathComponent("coordinator/config.json"))
            check("First launch seeds app rules without Spotlight",
                  AppCoordinator(configStore: coordinatorStore).config.appRules.map(\.bundleIdentifier).first == "com.apple.finder"
                  && !coordinatorStore.load().appRules.contains(where: \.isUnsupported))
            coordinatorStore.save(saved)
            let coordinator = AppCoordinator(configStore: coordinatorStore)

            check("Paused rules resolve to no switch", coordinator.targetInputSourceID(for: "test.app") == nil)
            coordinator.config.isPaused = false
            check("App rules win over the default input source",
                  coordinator.targetInputSourceID(for: "test.app") == "test.bound"
                  && coordinator.targetInputSourceID(for: "test.other") == "test.default")
            coordinator.config.isPaused = true

            coordinator.addOrUpdateAppRule(bundleIdentifier: "test.app", appName: "Test", appPath: nil, inputSourceID: "")
            check("Adding a listed app again keeps its binding", coordinator.config.appRules.map(\.inputSourceID) == ["test.bound"])

            check("Shortcuts of removed input sources stay listed", coordinator.unavailableShortcutSourceIDs == ["test.removed"])
            coordinator.clearShortcut(for: "test.removed")
            check("Shortcuts of removed input sources can be cleared",
                  coordinator.unavailableShortcutSourceIDs.isEmpty && coordinator.config.shortcutRules.isEmpty)

            coordinator.deleteAppRule(coordinator.config.appRules[0].id)
            coordinatorStore.save(coordinator.config)
            check("An emptied app list stays empty after relaunch",
                  AppCoordinator(configStore: coordinatorStore).config.appRules.isEmpty)

            let manager = coordinator.inputSourceManager
            if let currentID = manager.currentSource?.id {
                check("Only delayed switches re-check a source that is already active",
                      manager.selectInputSource(id: currentID, delayMs: 80) && !manager.selectInputSource(id: currentID))
                manager.cancelPendingSwitch()
            }
        } catch {
            check("ConfigStore test threw error: \(error)", false)
        }

        check("Both language catalogs are available",
              AppLanguage.english.text("nav.general") == "General"
              && AppLanguage.simplifiedChinese.text("nav.general") == "通用设置")
        check("Localized messages interpolate their parameters",
              AppLanguage.english.text("transfer.importSuccess", "2", "3") == "Imported 2 app rules and 3 shortcut rules."
              && AppLanguage.simplifiedChinese.text("transfer.importSuccess", "2", "3") == "已导入 2 条应用规则、3 条快捷键规则。")

        let secondaryScreen = CGRect(x: -1920, y: 120, width: 1920, height: 1080)
        let visibleFrame = CGRect(x: -1870, y: 120, width: 1870, height: 1056)
        let panelSize = CGSize(width: 180, height: 70)
        check("Corner indicator stays inside a secondary screen's visible frame",
              FloatingIndicatorController.panelOrigin(style: .screenCorner, size: panelSize, screenFrame: secondaryScreen,
                                                      visibleFrame: visibleFrame, safeTopInset: 0) == CGPoint(x: -194, y: 1092))
        let cameraHousing = FloatingIndicatorController.cameraHousingFrame(
            screenFrame: secondaryScreen, topInset: 40,
            topLeftArea: CGRect(x: -1920, y: 1160, width: 880, height: 40),
            topRightArea: CGRect(x: -850, y: 1160, width: 850, height: 40)
        )
        check("Notch geometry uses the gap between the screen's top areas",
              cameraHousing == CGRect(x: -1040, y: 1160, width: 190, height: 40))
        check("Notch hint sits beside the camera housing and shares its vertical center",
              FloatingIndicatorController.panelOrigin(style: .topCapsule, size: CGSize(width: 60, height: 38),
                                                      screenFrame: secondaryScreen, visibleFrame: visibleFrame,
                                                      safeTopInset: 40, cameraHousing: cameraHousing) == CGPoint(x: -850, y: 1161))
        check("Top capsule stays centered below the menu bar without a notch",
              FloatingIndicatorController.cameraHousingFrame(screenFrame: secondaryScreen, topInset: 0,
                                                            topLeftArea: nil, topRightArea: nil) == nil
              && FloatingIndicatorController.panelOrigin(style: .topCapsule, size: panelSize, screenFrame: secondaryScreen,
                                                         visibleFrame: visibleFrame, safeTopInset: 0) == CGPoint(x: -1050, y: 1106))

        print("Self-test summary: \(passed) passed, \(failed) failed.")
        return failed == 0
    }
}
