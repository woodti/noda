import AppKit
import SwiftUI

/// Drop-in, zero-dependency bridge for any WoodUI macOS app to:
/// 1. Hand off "Check for Updates" directly to WoodUI Tools (`woodui-tools://update?tool=<id>`).
/// 2. Naturally guide users who haven't installed WoodUI Tools yet to `https://woodui.com/tools`.
/// 3. Cross-launch companion WoodUI apps (e.g., Noda -> SnapCut / SnapMask).
///
/// Copy this single file into `Sources/<YourApp>/` and use:
/// - `WoodUIToolsBridge.openUpdate(appId: "noda")`
/// - `WoodUIToolsPromoCard(appId: "noda")` inside Settings / About
/// - `WoodUIToolsMenuCommands(appId: "noda")` inside `.commands { ... }`
public enum WoodUIToolsBridge {
    public static let toolsBundleId = "com.woodui.tools"
    public static let webDownloadBase = "https://woodui.com/tools"

    /// Returns `true` when WoodUI Tools (`com.woodui.tools`) is installed on this Mac.
    public static var isInstalled: Bool {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: toolsBundleId) != nil
    }

    /// Opens the update flow for `appId` in WoodUI Tools, or falls back to `woodui.com/tools`.
    public static func openUpdate(appId: String) {
        if isInstalled, let url = URL(string: "woodui-tools://update?tool=\(encoded(appId))") {
            NSWorkspace.shared.open(url)
        } else {
            openWebDownload(from: appId)
        }
    }

    /// Opens a companion tool (e.g. `snapcut`, `noda`) if installed, otherwise opens it in WoodUI Tools / web.
    public static func openCompanionTool(toolId: String, bundleId: String? = nil, from currentAppId: String) {
        if let bundleId,
           let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId) {
            let config = NSWorkspace.OpenConfiguration()
            config.activates = true
            NSWorkspace.shared.openApplication(at: appURL, configuration: config)
            return
        }
        if isInstalled, let url = URL(string: "woodui-tools://open?tool=\(encoded(toolId))&from=\(encoded(currentAppId))") {
            NSWorkspace.shared.open(url)
        } else {
            openWebDownload(from: currentAppId)
        }
    }

    /// Opens the full WoodUI catalog in WoodUI Tools, or `woodui.com/tools` on the web.
    public static func openDiscover(from appId: String) {
        if isInstalled, let url = URL(string: "woodui-tools://discover?from=\(encoded(appId))") {
            NSWorkspace.shared.open(url)
        } else {
            openWebDownload(from: appId)
        }
    }

    public static func openWebDownload(from appId: String) {
        let raw = "\(webDownloadBase)?from=\(encoded(appId))"
        if let url = URL(string: raw) {
            NSWorkspace.shared.open(url)
        }
    }

    private static func encoded(_ value: String) -> String {
        value.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? value
    }
}

/// Restrained, Apple-native promo / update card for Settings or About windows.
public struct WoodUIToolsPromoCard: View {
    public let appId: String
    public let appName: String

    @State private var installed = WoodUIToolsBridge.isInstalled

    public init(appId: String, appName: String) {
        self.appId = appId
        self.appName = appName
    }

    public var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "square.grid.2x2.fill")
                .font(.title2)
                .foregroundStyle(Color.accentColor)
                .frame(width: 36, height: 36)
                .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 9, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(installed ? "已连接 WoodUI Tools" : "使用 WoodUI Tools 统一管理更新")
                    .font(.subheadline.weight(.medium))
                Text(
                    installed
                        ? "支持一键更新 \(appName)、历史版本回滚与管理全部 WoodUI 应用"
                        : "免费获取自动更新提醒、1 秒版本回滚，并发现更多 WoodUI 原生应用"
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            Button(installed ? "检查更新" : "免费获取") {
                installed = WoodUIToolsBridge.isInstalled
                if installed {
                    WoodUIToolsBridge.openUpdate(appId: appId)
                } else {
                    WoodUIToolsBridge.openWebDownload(from: appId)
                }
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
                )
        )
        .onAppear {
            installed = WoodUIToolsBridge.isInstalled
        }
    }
}

/// Drop-in menu bar commands for any WoodUI app's main `App` scene.
public struct WoodUIToolsMenuCommands: Commands {
    public let appId: String

    public init(appId: String) {
        self.appId = appId
    }

    public var body: some Commands {
        CommandGroup(after: .appInfo) {
            Button("检查更新…") {
                WoodUIToolsBridge.openUpdate(appId: appId)
            }
            Button("更多 WoodUI 原生应用…") {
                WoodUIToolsBridge.openDiscover(from: appId)
            }
        }
    }
}
