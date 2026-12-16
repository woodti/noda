import AppKit
import Foundation
import Observation

/// Controls the window & Liquid Glass HUD color scheme in Noda.
public enum AppAppearance: String, Codable, CaseIterable, Sendable, Identifiable {
    /// Automatically matches the active canvas brightness (light HUD on light canvas, dark HUD on dark canvas).
    case matchCanvas
    /// Always follows the macOS system appearance.
    case system
    /// Forces Light appearance across windows and toolbars.
    case light
    /// Forces Dark appearance across windows and toolbars.
    case dark

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .matchCanvas: return L10n.t("跟随画布")
        case .system: return L10n.t("跟随系统")
        case .light: return L10n.t("浅色")
        case .dark: return L10n.t("深色")
        }
    }

    /// Resolves whether floating HUD chrome should render in dark mode.
    public func resolvedHUDIsDark(canvasIsDark: Bool, systemIsDark: Bool) -> Bool {
        switch self {
        case .matchCanvas: return canvasIsDark
        case .system: return systemIsDark
        case .light: return false
        case .dark: return true
        }
    }

    /// Resolves the preferred window color scheme (`nil` means inherit macOS system appearance).
    /// When `.matchCanvas` is selected and the board uses `.adaptive`, returns `nil` so the board
    /// continues to track macOS light/dark transitions natively.
    public func resolvedWindowIsDark(for document: BoardDocument, systemIsDark: Bool) -> Bool? {
        switch self {
        case .system:
            return nil
        case .light:
            return false
        case .dark:
            return true
        case .matchCanvas:
            if document.themePreset == .adaptive {
                return nil
            }
            return document.resolvedBackgroundColor(systemDarkMode: systemIsDark).isDarkColor
        }
    }
}

@Observable
@MainActor
public final class AppearanceManager {
    public static let shared = AppearanceManager()
    private static let defaultsKey = "noda.appAppearance.v1"

    public var selectedAppearance: AppAppearance {
        didSet {
            UserDefaults.standard.set(selectedAppearance.rawValue, forKey: Self.defaultsKey)
            applyGlobalNSAppearance()
        }
    }

    private init() {
        if let raw = UserDefaults.standard.string(forKey: Self.defaultsKey),
           let parsed = AppAppearance(rawValue: raw) {
            self.selectedAppearance = parsed
        } else {
            self.selectedAppearance = .matchCanvas
        }
    }

    public func applyGlobalNSAppearance() {
        guard let app = NSApp else { return }
        switch selectedAppearance {
        case .matchCanvas, .system:
            app.appearance = nil
        case .light:
            app.appearance = NSAppearance(named: .aqua)
        case .dark:
            app.appearance = NSAppearance(named: .darkAqua)
        }
    }

    /// Queries the real macOS system dark-mode state, independent of any per-window override.
    public static var isSystemDarkMode: Bool {
        UserDefaults.standard.string(forKey: "AppleInterfaceStyle") == "Dark"
    }
}
