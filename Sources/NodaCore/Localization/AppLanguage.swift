import Foundation
import Observation
import os

/// Supported application languages for Noda (plus `.system` auto-detection).
public enum AppLanguage: String, CaseIterable, Codable, Sendable, Identifiable {
    case system = "system"
    case zhHans = "zh-Hans"
    case zhHant = "zh-Hant"
    case en = "en"
    case ja = "ja"
    case ko = "ko"
    case es = "es"
    case de = "de"
    case fr = "fr"

    public var id: String { rawValue }

    /// Concrete display languages (excluding `.system`).
    public static let concreteLanguages: [AppLanguage] = [
        .zhHans, .zhHant, .en, .ja, .ko, .es, .de, .fr,
    ]

    /// Native autonym so users can always recognize their own language regardless of current UI language.
    public var nativeDisplayName: String {
        switch self {
        case .system: return L10n.t("跟随系统")
        case .zhHans: return "简体中文"
        case .zhHant: return "繁體中文"
        case .en: return "English"
        case .ja: return "日本語"
        case .ko: return "한국어"
        case .es: return "Español"
        case .de: return "Deutsch"
        case .fr: return "Français"
        }
    }

    public var isChinese: Bool {
        self == .zhHans || self == .zhHant
    }

    /// Resolves macOS preferred language identifiers to the best supported concrete `AppLanguage`.
    /// Defaults to `.en` for global languages outside the explicit list.
    public static func resolveSystemLanguage(preferred: [String] = Locale.preferredLanguages) -> AppLanguage {
        for raw in preferred {
            let lower = raw.lowercased()
            if lower.hasPrefix("zh-hant") || lower.hasPrefix("zh-tw") || lower.hasPrefix("zh-hk") || lower.hasPrefix("zh-mo") {
                return .zhHant
            }
            if lower.hasPrefix("zh") {
                return .zhHans
            }
            if lower.hasPrefix("en") { return .en }
            if lower.hasPrefix("ja") { return .ja }
            if lower.hasPrefix("ko") { return .ko }
            if lower.hasPrefix("es") { return .es }
            if lower.hasPrefix("de") { return .de }
            if lower.hasPrefix("fr") { return .fr }
        }
        return .en
    }
}

/// Observable runtime language manager — switching language in Settings re-renders the entire UI immediately.
@Observable
@MainActor
public final class LocalizationManager {
    public static let shared = LocalizationManager()

    private static let defaultsKey = "noda.appLanguage"

    public var selectedLanguage: AppLanguage {
        didSet {
            UserDefaults.standard.set(selectedLanguage.rawValue, forKey: Self.defaultsKey)
            let resolved = Self.resolve(selectedLanguage)
            resolvedLanguage = resolved
            L10n.setCurrentLanguage(resolved)
            syncAppleLanguagesOverride(selectedLanguage)
            revision &+= 1
        }
    }

    public private(set) var resolvedLanguage: AppLanguage
    public private(set) var revision: Int = 0

    public init() {
        // Optional env override (`NODA_LANG=en` / `ja` / `de` ...) useful for testing and screenshots.
        if let envLang = ProcessInfo.processInfo.environment["NODA_LANG"],
           let parsed = AppLanguage(rawValue: envLang),
           parsed != .system {
            self.selectedLanguage = parsed
            self.resolvedLanguage = parsed
            L10n.setCurrentLanguage(parsed)
            return
        }

        let stored = UserDefaults.standard.string(forKey: Self.defaultsKey).flatMap(AppLanguage.init(rawValue:)) ?? .system
        self.selectedLanguage = stored
        let resolved = Self.resolve(stored)
        self.resolvedLanguage = resolved
        L10n.setCurrentLanguage(resolved)
    }

    public static func resolve(_ selection: AppLanguage) -> AppLanguage {
        selection == .system ? AppLanguage.resolveSystemLanguage() : selection
    }

    private func syncAppleLanguagesOverride(_ selection: AppLanguage) {
        if selection == .system {
            UserDefaults.standard.removeObject(forKey: "AppleLanguages")
        } else {
            UserDefaults.standard.set([selection.rawValue], forKey: "AppleLanguages")
        }
    }

    public var userGuideURL: URL {
        resolvedLanguage.isChinese
            ? URL(string: "https://woodui.com/noda/docs/")!
            : URL(string: "https://woodui.com/noda/en/docs/")!
    }

    public var websiteURL: URL {
        resolvedLanguage.isChinese
            ? URL(string: "https://woodui.com/noda/")!
            : URL(string: "https://woodui.com/noda/en/")!
    }

    public var templatesURL: URL {
        resolvedLanguage.isChinese
            ? URL(string: "https://woodui.com/noda/templates/")!
            : URL(string: "https://woodui.com/noda/en/templates/")!
    }
}

/// Thread-safe, zero-dependency localization lookup with `active -> en -> zh-Hans` fallback chain.
public enum L10n {
    private static let lock = OSAllocatedUnfairLock<AppLanguage>(
        initialState: {
            if let envLang = ProcessInfo.processInfo.environment["NODA_LANG"],
               let parsed = AppLanguage(rawValue: envLang),
               parsed != .system {
                return parsed
            }
            let stored = UserDefaults.standard.string(forKey: "noda.appLanguage").flatMap(AppLanguage.init(rawValue:)) ?? .system
            return stored == .system ? AppLanguage.resolveSystemLanguage() : stored
        }()
    )

    public static var currentLanguage: AppLanguage {
        lock.withLock { $0 }
    }

    public static func setCurrentLanguage(_ language: AppLanguage) {
        let concrete = language == .system ? AppLanguage.resolveSystemLanguage() : language
        lock.withLock { $0 = concrete }
    }

    /// Translates a Simplified Chinese source string into the active language.
    public static func t(_ zh: String) -> String {
        t(zh, language: currentLanguage)
    }

    /// Translates a Simplified Chinese source string into an explicit concrete language.
    public static func t(_ zh: String, language: AppLanguage) -> String {
        let concrete = language == .system ? AppLanguage.resolveSystemLanguage() : language
        if concrete == .zhHans { return zh }
        if let hit = table(for: concrete)[zh], !hit.isEmpty {
            return hit
        }
        if concrete != .en, let enHit = TranslationsEN.strings[zh], !enHit.isEmpty {
            return enHit
        }
        return zh
    }

    /// Translates a Simplified Chinese format string (using `%@` / `%d` / `%.2f`) and formats arguments safely.
    public static func f(_ zhFormat: String, _ args: CVarArg...) -> String {
        let fmt = t(zhFormat)
        return String(format: fmt, locale: Locale(identifier: currentLanguage.rawValue), arguments: args)
    }

    public static func table(for language: AppLanguage) -> [String: String] {
        switch language {
        case .zhHans, .system: return [:]
        case .zhHant: return TranslationsZhHant.strings
        case .en: return TranslationsEN.strings
        case .ja: return TranslationsJA.strings
        case .ko: return TranslationsKO.strings
        case .es: return TranslationsES.strings
        case .de: return TranslationsDE.strings
        case .fr: return TranslationsFR.strings
        }
    }
}
