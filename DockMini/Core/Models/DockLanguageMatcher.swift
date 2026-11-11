import Foundation

enum DockLanguageMatcher {
    static let fallback = DockLanguage.englishUS

    static var systemMatch: DockLanguage {
        match(preferredLanguages: Locale.preferredLanguages)
    }

    /// Returns the first preferred system language Dock Mini supports, or the English (US) fallback.
    static func match(preferredLanguages: [String]) -> DockLanguage {
        for tag in preferredLanguages {
            if let language = match(languageTag: tag) {
                return language
            }
        }
        return fallback
    }

    /// Matching system language first, English (US) as the fallback, then the remaining languages in their defined order.
    static func pickerOrder(systemMatch: DockLanguage) -> [DockLanguage] {
        var ordered = [systemMatch]
        if !ordered.contains(fallback) {
            ordered.append(fallback)
        }
        ordered += DockLanguage.allCases.filter { !ordered.contains($0) }
        return ordered
    }

    static func match(languageTag: String) -> DockLanguage? {
        let components = languageTag.split(separator: "-").map(String.init)
        guard let code = components.first?.lowercased() else { return nil }
        switch code {
        case "zh":
            return chineseVariant(of: components)
        case "en":
            return .englishUS
        case "fr":
            return .french
        case "de":
            return .german
        case "es":
            return .spanish
        case "ja":
            return .japanese
        case "ko":
            return .korean
        default:
            return nil
        }
    }

    private static func chineseVariant(of components: [String]) -> DockLanguage {
        let scripts = components.dropFirst().map { $0.lowercased() }
        if scripts.contains("hans") {
            return .simplifiedChinese
        }
        if scripts.contains("hant") {
            return .traditionalChinese
        }
        let traditionalRegions: Set<String> = ["tw", "hk", "mo"]
        if components.dropFirst().contains(where: { traditionalRegions.contains($0.lowercased()) }) {
            return .traditionalChinese
        }
        return .simplifiedChinese
    }
}
