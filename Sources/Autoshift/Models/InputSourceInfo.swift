import Foundation

struct InputSourceInfo: Identifiable, Hashable, Sendable {
    let id: String
    let bundleID: String?
    let localizedName: String
    let shortBadge: String
    let isASCII: Bool
    let languages: [String]
    let iconURL: URL?

    var isThirdPartyInputMethod: Bool {
        if let bundleID, !bundleID.isEmpty, !bundleID.hasPrefix("com.apple.") {
            return true
        }
        return !id.hasPrefix("com.apple.")
    }

    static func computeShortBadge(id: String, name: String, isASCII: Bool, languages: [String]) -> String {
        let lowerID = id.lowercased()
        let lowerName = name.lowercased()

        if lowerID.contains("pinyin") || lowerID.contains("scim.itabc") || lowerName.contains("拼音") || lowerName.contains("pinyin") {
            return "拼"
        }
        if lowerID.contains("wubi") || lowerName.contains("五笔") {
            return "五"
        }
        if lowerID.contains("shuangpin") || lowerName.contains("双拼") {
            return "双"
        }
        if lowerID.contains("squirrel") || lowerID.contains("rime") || lowerName.contains("鼠须管") {
            return "鼠"
        }
        if lowerID.contains("wetype") || lowerID.contains("wechat") || lowerName.contains("微信") {
            return "微"
        }
        if lowerID.contains("sogou") || lowerName.contains("搜狗") {
            return "搜"
        }
        if lowerID.contains("baidu") || lowerName.contains("百度") {
            return "百"
        }
        if lowerID.contains("zhuyin") || lowerName.contains("注音") {
            return "注"
        }
        if lowerID.contains("cangjie") || lowerName.contains("仓颉") || lowerName.contains("倉頡") {
            return "仓"
        }
        if isASCII && (lowerID.hasSuffix(".abc") || lowerName == "abc") {
            return "ABC"
        }
        if isASCII && (lowerID.hasSuffix(".us") || lowerID.contains("keylayout.us")) {
            return "EN"
        }
        if languages.contains(where: { $0.hasPrefix("zh") }) {
            return "中"
        }
        if languages.contains(where: { $0.hasPrefix("ja") }) {
            return "あ"
        }
        if languages.contains(where: { $0.hasPrefix("ko") }) {
            return "한"
        }
        if isASCII {
            let cleaned = name.trimmingCharacters(in: .whitespacesAndNewlines)
            if cleaned.count <= 3, !cleaned.isEmpty {
                return cleaned.uppercased()
            }
            return "EN"
        }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if let first = trimmed.first {
            return String(first).uppercased()
        }
        return "IM"
    }
}
