import Foundation

/// Resolves the keys of `Localizable.xcstrings` in the language picked in Settings.
/// `String(localized:)` and `NSLocalizedString` ignore that choice and follow the language of macOS,
/// so every string the code composes goes through here instead.
enum AppLocalization {

    /// The locale of the language picked in Settings, the macOS one for System.
    static var currentLocale: Locale { PreferredLanguage.saved.locale ?? .current }

    /// The text of `key` in the language of `locale`; without a locale, in the language picked in Settings.
    /// Views pass `@Environment(\.locale)`, so that they are rebuilt when the language changes.
    static func string(_ key: String, locale: Locale? = nil) -> String {
        bundle(for: locale ?? currentLocale).localizedString(forKey: key, value: nil, table: nil)
    }

    /// The format of `key` filled with `args`; plural variations of the catalog apply.
    static func format(_ key: String, locale: Locale? = nil, _ args: CVarArg...) -> String {
        let locale = locale ?? currentLocale
        let format = bundle(for: locale).localizedString(forKey: key, value: nil, table: nil)
        return String(format: format, locale: locale, arguments: args)
    }

    /// The `.lproj` bundle of the locale's language, or the main bundle (which follows macOS)
    /// when the app does not ship that language.
    private static func bundle(for locale: Locale) -> Bundle {
        guard let code = locale.language.languageCode?.identifier,
              let path = Bundle.main.path(forResource: code, ofType: "lproj"),
              let bundle = Bundle(path: path) else {
            return .main
        }
        return bundle
    }
}
