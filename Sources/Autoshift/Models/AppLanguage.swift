import Foundation

enum AppLanguage: String, Codable, CaseIterable, Sendable {
    case simplifiedChinese = "zh-Hans"
    case english = "en"

    var displayName: String {
        switch self {
        case .simplifiedChinese: return "简体中文"
        case .english: return "English"
        }
    }

    static var systemDefault: Self {
        Locale.preferredLanguages.first?.lowercased().hasPrefix("zh") == true ? .simplifiedChinese : .english
    }

    private static let bundles: [Self: Bundle] = {
        let resources = Bundle.main.url(forResource: "Autoshift_Autoshift", withExtension: "bundle")
            .flatMap(Bundle.init(url:)) ?? .module
        return Dictionary(uniqueKeysWithValues: allCases.compactMap { language in
            resources.url(forResource: language.rawValue.lowercased(), withExtension: "lproj")
                .flatMap(Bundle.init(url:))
                .map { (language, $0) }
        })
    }()

    func text(_ key: String, _ arguments: CVarArg...) -> String {
        let format = Self.bundles[self]?.localizedString(forKey: key, value: nil, table: nil) ?? key
        guard !arguments.isEmpty else { return format }
        return String(format: format, locale: Locale(identifier: rawValue), arguments: arguments)
    }
}
