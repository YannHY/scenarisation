import Foundation

/// Centralisation de la langue active et de la résolution des chaînes traduites.
/// Le français est la langue source (les clés sont les chaînes françaises) ;
/// l’anglais provient de `Localizable.xcstrings` (compilé en `en.lproj/Localizable.strings`).
enum L10n {
    /// Surcharge réservée aux tests unitaires pour vérifier la version anglaise ou française
    /// indépendamment de la langue du système hôte.
    @TaskLocal static var languageOverride: String?

    /// Code de langue actif de l’application : `"en"` ou `"fr"`.
    /// Appelé des dizaines de fois par carte à chaque mise à jour de l’interface : la langue du
    /// système n’est lue qu’une fois (elle ne change qu’au relancement de l’app).
    static var language: String {
        if let override = languageOverride {
            return override.hasPrefix("en") ? "en" : "fr"
        }
        return systemLanguage
    }

    private static let systemLanguage: String = {
        if Bundle.main.bundleIdentifier?.hasPrefix("eu.scenarisation.") == true {
            let preferred = Bundle.main.preferredLocalizations.first
                ?? Bundle.module.preferredLocalizations.first
                ?? "fr"
            return preferred.hasPrefix("en") ? "en" : "fr"
        }
        if ProcessInfo.processInfo.arguments.contains("-AppleLanguages"),
           let first = (UserDefaults.standard.array(forKey: "AppleLanguages") as? [String])?.first {
            return first.hasPrefix("en") ? "en" : "fr"
        }
        return "fr"
    }()

    static var isEnglish: Bool { language == "en" }

    private static let frenchLocale = Locale(identifier: "fr_FR")
    private static let englishLocale = Locale(identifier: "en_US")
    static var locale: Locale { isEnglish ? englishLocale : frenchLocale }

    /// Bundle anglais compilé (`en.lproj`), recherché dans `Bundle.module` puis `Bundle.main`.
    private static let englishBundle: Bundle? = {
        if let path = Bundle.module.path(forResource: "en", ofType: "lproj"),
           let bundle = Bundle(path: path) {
            return bundle
        }
        if let path = Bundle.main.path(forResource: "en", ofType: "lproj"),
           let bundle = Bundle(path: path) {
            return bundle
        }
        return nil
    }()

    /// Résout une chaîne traduite depuis `Localizable`.
    static func tr(_ key: String) -> String {
        guard isEnglish, let bundle = englishBundle else { return key }
        return bundle.localizedString(forKey: key, value: key, table: nil)
    }

    /// Résout une chaîne traduite avec arguments `String(format:)`.
    static func fmt(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: tr(key), locale: locale, arguments: arguments)
    }

    /// Sélectionne directement la variante anglaise ou française pour les contenus
    /// qui fournissent déjà leurs deux langues (catalogues JSON, prompts système).
    static func pick(fr: String, en: String?) -> String {
        if isEnglish, let en, !en.isEmpty { return en }
        return fr
    }
}
