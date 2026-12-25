import Carbon
import Foundation

// MARK: - App Rule

struct AppRule: Identifiable, Codable, Hashable, Sendable {
    var id: UUID = UUID()
    var bundleIdentifier: String
    var appName: String
    var appPath: String?
    var inputSourceID: String
    var enabled: Bool = true

    init(
        id: UUID = UUID(),
        bundleIdentifier: String,
        appName: String,
        appPath: String? = nil,
        inputSourceID: String,
        enabled: Bool = true
    ) {
        self.id = id
        self.bundleIdentifier = bundleIdentifier
        self.appName = appName
        self.appPath = appPath
        self.inputSourceID = inputSourceID
        self.enabled = enabled
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        bundleIdentifier = try c.decode(String.self, forKey: .bundleIdentifier)
        appName = try c.decode(String.self, forKey: .appName)
        appPath = try c.decodeIfPresent(String.self, forKey: .appPath)
        inputSourceID = try c.decodeIfPresent(String.self, forKey: .inputSourceID) ?? ""
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
    }

    /// Spotlight opens as an overlay and never becomes the frontmost app, so a rule for it cannot fire.
    /// Earlier versions added one by default; it is dropped when a config or export is read.
    var isUnsupported: Bool { bundleIdentifier == "com.apple.Spotlight" }

    func displayName(in language: AppLanguage) -> String {
        switch (bundleIdentifier, appName) {
        case ("com.apple.finder", "Finder"), ("com.apple.finder", "访达"):
            return language.text("apps.finder")
        default:
            return appName
        }
    }
}

// MARK: - Shortcut Rule

struct ShortcutRule: Identifiable, Codable, Hashable, Sendable {
    var id: UUID = UUID()
    var inputSourceID: String
    var keyCode: UInt32
    /// Carbon modifier flags (cmdKey, optionKey, controlKey, shiftKey)
    var carbonModifiers: UInt32
    var enabled: Bool = true

    var displayString: String {
        ShortcutFormatting.format(keyCode: keyCode, carbonModifiers: carbonModifiers)
    }
}

enum ShortcutFormatting {
    static func format(keyCode: UInt32, carbonModifiers: UInt32) -> String {
        var result = ""
        if (carbonModifiers & UInt32(controlKey)) != 0 { result += "⌃" }
        if (carbonModifiers & UInt32(optionKey)) != 0 { result += "⌥" }
        if (carbonModifiers & UInt32(shiftKey)) != 0 { result += "⇧" }
        if (carbonModifiers & UInt32(cmdKey)) != 0 { result += "⌘" }
        result += keyName(for: keyCode)
        return result
    }

    static func keyName(for keyCode: UInt32) -> String {
        switch Int(keyCode) {
        case kVK_ANSI_A: return "A"
        case kVK_ANSI_B: return "B"
        case kVK_ANSI_C: return "C"
        case kVK_ANSI_D: return "D"
        case kVK_ANSI_E: return "E"
        case kVK_ANSI_F: return "F"
        case kVK_ANSI_G: return "G"
        case kVK_ANSI_H: return "H"
        case kVK_ANSI_I: return "I"
        case kVK_ANSI_J: return "J"
        case kVK_ANSI_K: return "K"
        case kVK_ANSI_L: return "L"
        case kVK_ANSI_M: return "M"
        case kVK_ANSI_N: return "N"
        case kVK_ANSI_O: return "O"
        case kVK_ANSI_P: return "P"
        case kVK_ANSI_Q: return "Q"
        case kVK_ANSI_R: return "R"
        case kVK_ANSI_S: return "S"
        case kVK_ANSI_T: return "T"
        case kVK_ANSI_U: return "U"
        case kVK_ANSI_V: return "V"
        case kVK_ANSI_W: return "W"
        case kVK_ANSI_X: return "X"
        case kVK_ANSI_Y: return "Y"
        case kVK_ANSI_Z: return "Z"
        case kVK_ANSI_0: return "0"
        case kVK_ANSI_1: return "1"
        case kVK_ANSI_2: return "2"
        case kVK_ANSI_3: return "3"
        case kVK_ANSI_4: return "4"
        case kVK_ANSI_5: return "5"
        case kVK_ANSI_6: return "6"
        case kVK_ANSI_7: return "7"
        case kVK_ANSI_8: return "8"
        case kVK_ANSI_9: return "9"
        case kVK_Space: return "Space"
        case kVK_Return: return "↩"
        case kVK_Tab: return "⇥"
        case kVK_Escape: return "⎋"
        case kVK_Delete: return "⌫"
        case kVK_ForwardDelete: return "⌦"
        case kVK_ANSI_Minus: return "-"
        case kVK_ANSI_Equal: return "="
        case kVK_ANSI_LeftBracket: return "["
        case kVK_ANSI_RightBracket: return "]"
        case kVK_ANSI_Backslash: return "\\"
        case kVK_ANSI_Semicolon: return ";"
        case kVK_ANSI_Quote: return "'"
        case kVK_ANSI_Comma: return ","
        case kVK_ANSI_Period: return "."
        case kVK_ANSI_Slash: return "/"
        case kVK_ANSI_Grave: return "`"
        case kVK_LeftArrow: return "←"
        case kVK_RightArrow: return "→"
        case kVK_UpArrow: return "↑"
        case kVK_DownArrow: return "↓"
        case kVK_F1: return "F1"
        case kVK_F2: return "F2"
        case kVK_F3: return "F3"
        case kVK_F4: return "F4"
        case kVK_F5: return "F5"
        case kVK_F6: return "F6"
        case kVK_F7: return "F7"
        case kVK_F8: return "F8"
        case kVK_F9: return "F9"
        case kVK_F10: return "F10"
        case kVK_F11: return "F11"
        case kVK_F12: return "F12"
        default: return "Key(\(keyCode))"
        }
    }
}

// MARK: - Root Config

enum FloatingIndicatorStyle: String, Codable, Sendable {
    case screenCorner
    case topCapsule
    case menuBar
}

struct AppConfig: Codable, Hashable, Sendable {
    static let defaultSwitchDelayMs: Int = 80

    var schemaVersion: Int = 3
    var isPaused: Bool = false
    /// Empty string means do not switch apps without explicit rules.
    var defaultInputSourceID: String = ""
    var showFloatingIndicator: Bool = true
    var floatingIndicatorStyle: FloatingIndicatorStyle = .screenCorner
    var hideMenuBarIcon: Bool = false
    var launchAtLogin: Bool = false
    var language: AppLanguage = .systemDefault

    var appRules: [AppRule] = []
    var shortcutRules: [ShortcutRule] = []

    init() {}

    private enum CodingKeys: String, CodingKey {
        case schemaVersion
        case isPaused
        case defaultInputSourceID
        case showFloatingIndicator
        case floatingIndicatorStyle
        case floating // legacy key compatibility
        case hideMenuBarIcon
        case launchAtLogin
        case language
        case appRules
        case shortcutRules
    }

    private struct LegacyFloating: Decodable {
        var enabled: Bool?
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try c.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 3
        isPaused = try c.decodeIfPresent(Bool.self, forKey: .isPaused) ?? false
        defaultInputSourceID = try c.decodeIfPresent(String.self, forKey: .defaultInputSourceID) ?? ""
        if let explicit = try c.decodeIfPresent(Bool.self, forKey: .showFloatingIndicator) {
            showFloatingIndicator = explicit
        } else if let legacy = try c.decodeIfPresent(LegacyFloating.self, forKey: .floating), let enabled = legacy.enabled {
            showFloatingIndicator = enabled
        } else {
            showFloatingIndicator = true
        }
        let savedStyle = try c.decodeIfPresent(String.self, forKey: .floatingIndicatorStyle)
        floatingIndicatorStyle = savedStyle.flatMap(FloatingIndicatorStyle.init(rawValue:)) ?? .screenCorner
        hideMenuBarIcon = try c.decodeIfPresent(Bool.self, forKey: .hideMenuBarIcon) ?? false
        launchAtLogin = try c.decodeIfPresent(Bool.self, forKey: .launchAtLogin) ?? false
        let savedLanguage = try c.decodeIfPresent(String.self, forKey: .language)
        language = savedLanguage.flatMap(AppLanguage.init(rawValue:)) ?? .systemDefault
        appRules = try c.decodeIfPresent([AppRule].self, forKey: .appRules) ?? []
        appRules.removeAll(where: \.isUnsupported)
        shortcutRules = try c.decodeIfPresent([ShortcutRule].self, forKey: .shortcutRules) ?? []
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(schemaVersion, forKey: .schemaVersion)
        try c.encode(isPaused, forKey: .isPaused)
        try c.encode(defaultInputSourceID, forKey: .defaultInputSourceID)
        try c.encode(showFloatingIndicator, forKey: .showFloatingIndicator)
        try c.encode(floatingIndicatorStyle, forKey: .floatingIndicatorStyle)
        try c.encode(hideMenuBarIcon, forKey: .hideMenuBarIcon)
        try c.encode(launchAtLogin, forKey: .launchAtLogin)
        try c.encode(language, forKey: .language)
        try c.encode(appRules, forKey: .appRules)
        try c.encode(shortcutRules, forKey: .shortcutRules)
    }
}

// MARK: - Export Bundle

struct RulesExportPackage: Codable, Sendable {
    var exportedAt: Date
    var appVersion: String
    var defaultInputSourceID: String
    var appRules: [AppRule]
    var shortcutRules: [ShortcutRule]

    init(
        exportedAt: Date,
        appVersion: String,
        defaultInputSourceID: String,
        appRules: [AppRule],
        shortcutRules: [ShortcutRule]
    ) {
        self.exportedAt = exportedAt
        self.appVersion = appVersion
        self.defaultInputSourceID = defaultInputSourceID
        self.appRules = appRules
        self.shortcutRules = shortcutRules
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        exportedAt = try c.decodeIfPresent(Date.self, forKey: .exportedAt) ?? Date()
        appVersion = try c.decodeIfPresent(String.self, forKey: .appVersion) ?? "1.0.0"
        defaultInputSourceID = try c.decodeIfPresent(String.self, forKey: .defaultInputSourceID) ?? ""
        // Exports always contain both lists. Requiring them rejects unrelated JSON files.
        appRules = try c.decode([AppRule].self, forKey: .appRules)
        appRules.removeAll(where: \.isUnsupported)
        shortcutRules = try c.decode([ShortcutRule].self, forKey: .shortcutRules)
    }
}
