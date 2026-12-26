import AppKit
import CoreImage
import NodaCore
import SwiftUI

struct SettingsView: View {
    @Bindable var store: BoardStore
    var updater: AppUpdater
    @State private var langManager = LocalizationManager.shared
    @State private var appearanceManager = AppearanceManager.shared
    @State private var isTestingAI = false
    @State private var aiTestMessage: String?
    @State private var aiTestSucceeded = false
    @State private var showDeepSeekKey = false

    @State private var isCheckingUpdate = false
    @State private var updateResult: UpdateCheckResult?
    @State private var copiedBrewCommand = false
    @State private var showTelegramQR = false

    var body: some View {
        let _ = langManager.revision
        TabView {
            generalTab
                .tabItem { Label(L10n.t("通用"), systemImage: "gearshape") }

            aiTab
                .tabItem { Label(L10n.t("AI 与提示词"), systemImage: "sparkles") }

            aboutTab
                .tabItem { Label(L10n.t("关于与反馈"), systemImage: "info.circle") }
        }
        .frame(width: 580, height: 470)
        .environment(\.locale, Locale(identifier: langManager.resolvedLanguage.rawValue))
    }

    private var generalTab: some View {
        Form {
            Section(L10n.t("外观与语言")) {
                Picker(L10n.t("窗口外观"), selection: $appearanceManager.selectedAppearance) {
                    ForEach(AppAppearance.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                Text(L10n.t("选择「跟随画布」时，悬浮工具栏会根据当前画布明暗自动切换浅色或深色，避免深色系统下浅色画布图标对比度过低。"))
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Picker(L10n.t("界面语言"), selection: Binding(
                    get: { langManager.selectedLanguage },
                    set: { langManager.selectedLanguage = $0 }
                )) {
                    ForEach(AppLanguage.allCases) { lang in
                        Text(lang.nativeDisplayName).tag(lang)
                    }
                }
            }

            Section(L10n.t("画布默认体验")) {
                Picker(L10n.t("当前画布画风"), selection: Binding(
                    get: { store.document.renderStyle },
                    set: { store.setRenderStyle($0) }
                )) {
                    Text(L10n.t("手绘风格")).tag(RenderStyle.sketchy)
                    Text(L10n.t("精准架构")).tag(RenderStyle.architectural)
                }

                Picker(L10n.t("画布背景主题"), selection: Binding(
                    get: { store.document.themePreset },
                    set: { store.setThemePreset($0) }
                )) {
                    ForEach(CanvasThemePreset.allCases.filter { $0 != .custom }) { preset in
                        Text(preset.chineseName).tag(preset)
                    }
                }

                Picker(L10n.t("底纹图案"), selection: Binding(
                    get: { store.document.background },
                    set: {
                        store.document.background = $0
                        store.bumpRevision()
                        store.saveCurrentBoard(silent: true)
                    }
                )) {
                    ForEach(CanvasBackground.allCases) { pat in
                        Text(pat.chineseName).tag(pat)
                    }
                }

                Toggle(L10n.t("显示画布小地图"), isOn: $store.showMinimap)
                Toggle(L10n.t("默认吸附网格"), isOn: Binding(
                    get: { store.document.snapToGrid },
                    set: { store.document.snapToGrid = $0 }
                ))
            }

            Section(L10n.t("本地存储（Local-First）")) {
                LabeledContent(L10n.t("画板目录")) {
                    HStack(spacing: 8) {
                        Text(store.workspace.rootURL.path)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Button(L10n.t("在 Finder 显示")) {
                            NSWorkspace.shared.open(store.workspace.rootURL)
                        }
                        .controlSize(.small)
                    }
                }

                LabeledContent(L10n.t("Skills 目录")) {
                    Button(L10n.t("打开 Skills 文件夹")) {
                        try? store.skillLibrary.ensureDirectory()
                        NSWorkspace.shared.open(store.skillLibrary.skillsDirectory)
                    }
                    .controlSize(.small)
                }
            }

            if updater.isAvailable {
                Section {
                    LabeledContent(L10n.t("当前版本")) {
                        HStack(spacing: 8) {
                            Text(updater.currentVersion).monospacedDigit()
                            CheckForUpdatesButton(updater: updater)
                        }
                    }
                    Toggle(L10n.t("自动检查更新"), isOn: updater.binding(\.automaticallyChecksForUpdates))
                    Toggle(L10n.t("自动下载并安装"), isOn: updater.binding(\.automaticallyDownloadsUpdates))
                        .disabled(!updater.automaticallyChecksForUpdates)
                } header: {
                    Text(L10n.t("软件更新"))
                } footer: {
                    Text(L10n.t("每天自动检查一次。自动下载的新版本会在退出诺达画板时安装。"))
                }
            }
        }
        .formStyle(.grouped)
    }

    private var aiTab: some View {
        Form {
            Section(L10n.t("模型引擎")) {
                Picker(L10n.t("AI 提供方"), selection: $store.aiSettings.provider) {
                    ForEach(AIProviderKind.allCases) { p in
                        Text(p.displayName).tag(p)
                    }
                }

                if store.aiSettings.provider == .deepseekFlash {
                    let keySource = AIDiagramService.deepSeekKeySource(settings: store.aiSettings)
                    LabeledContent(L10n.t("密钥来源")) {
                        Label(
                            keySource == .manual
                                ? L10n.t("已使用手动输入的 DeepSeek API Key（仅存本机）")
                                : (keySource == .environment
                                    ? L10n.t("已自动读取环境变量 / ~/.env 中的 DEEPSEEK_API")
                                    : L10n.t("未检测到环境变量 DEEPSEEK_API，可直接手动输入")),
                            systemImage: keySource == .missing ? "exclamationmark.triangle" : "checkmark.circle.fill"
                        )
                        .foregroundStyle(keySource == .missing ? .orange : .green)
                        .font(.caption)
                    }
                    TextField(L10n.t("模型名称"), text: $store.aiSettings.deepseekModel)
                    TextField("API Endpoint", text: $store.aiSettings.deepseekBaseURL)
                    LabeledContent("DeepSeek API Key") {
                        HStack(spacing: 6) {
                            Group {
                                if showDeepSeekKey {
                                    TextField(L10n.t("输入 sk-...（留空自动读取环境变量 / .env）"), text: $store.aiSettings.deepseekAPIKey)
                                } else {
                                    SecureField(L10n.t("输入 sk-...（留空自动读取环境变量 / .env）"), text: $store.aiSettings.deepseekAPIKey)
                                }
                            }
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 12, design: .monospaced))

                            Button {
                                showDeepSeekKey.toggle()
                            } label: {
                                Image(systemName: showDeepSeekKey ? "eye.slash" : "eye")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                            .help(showDeepSeekKey ? L10n.t("隐藏密钥") : L10n.t("显示密钥"))

                            if !store.aiSettings.deepseekAPIKey.isEmpty {
                                Button(L10n.t("清除")) {
                                    store.aiSettings.deepseekAPIKey = ""
                                    store.persistAISettings()
                                }
                                .controlSize(.small)
                            }
                        }
                    }
                    Text(L10n.t("优先使用手动输入的 Key，仅保存在本机；留空则自动读取 ~/.env 中的 DEEPSEEK_API。"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else if store.aiSettings.provider == .appleIntelligence {
                    LabeledContent(L10n.t("端侧模型状态")) {
                        Text(AIDiagramService.isAppleIntelligenceAvailable ? L10n.t("可用（完全本地离线）") : L10n.t("当前设备未启用"))
                            .foregroundStyle(AIDiagramService.isAppleIntelligenceAvailable ? .green : .secondary)
                    }
                } else {
                    TextField("API Endpoint", text: $store.aiSettings.customBaseURL)
                    TextField(L10n.t("模型名称"), text: $store.aiSettings.customModel)
                    SecureField("API Key", text: $store.aiSettings.customAPIKey)
                }

                Slider(value: $store.aiSettings.temperature, in: 0...1, step: 0.05) {
                    Text("Temperature (\(String(format: "%.2f", store.aiSettings.temperature)))")
                }

                HStack(spacing: 10) {
                    Button {
                        runAIConnectionTest()
                    } label: {
                        HStack(spacing: 6) {
                            if isTestingAI {
                                ProgressView().controlSize(.small)
                            } else {
                                Image(systemName: "bolt.horizontal.circle")
                            }
                            Text(isTestingAI ? L10n.t("正在测试连接…") : L10n.t("测试连接"))
                        }
                    }
                    .disabled(isTestingAI)

                    if let aiTestMessage {
                        Label(
                            aiTestMessage,
                            systemImage: aiTestSucceeded ? "checkmark.circle.fill" : "xmark.octagon.fill"
                        )
                        .font(.caption)
                        .foregroundStyle(aiTestSucceeded ? .green : .red)
                        .lineLimit(2)
                    }
                }
            }

            Section(L10n.t("基础 System Prompt")) {
                TextEditor(text: $store.aiSettings.customSystemPrompt)
                    .font(.system(size: 11.5, design: .monospaced))
                    .frame(height: 86)
                Button(L10n.t("恢复默认提示词")) {
                    store.aiSettings.customSystemPrompt = AISettings.defaultSystemPrompt
                    store.persistAISettings()
                }
                .controlSize(.small)
            }
        }
        .formStyle(.grouped)
        .onChange(of: store.aiSettings) { _, _ in
            store.persistAISettings()
        }
    }

    private var aboutTab: some View {
        VStack(spacing: 14) {
            Spacer()
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 64, height: 64)

            Text(L10n.t("诺达画板 (Noda)"))
                .font(.title3.weight(.semibold))

            Text(L10n.f("版本 %@ · 纯 Swift 原生 macOS 26+", UpdateChecker.currentBundleVersion()))
                .font(.caption)
                .foregroundStyle(.secondary)

            Text(L10n.t("本地优先、AI 原生、免费开源（MIT）。所有画板与资源仅存于本机，密钥仅在运行时读取 .env。"))
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)

            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    Button {
                        if updater.isAvailable {
                            updater.checkForUpdates()
                        } else {
                            runUpdateCheck()
                        }
                    } label: {
                        HStack(spacing: 6) {
                            if isCheckingUpdate {
                                ProgressView().controlSize(.small)
                            } else {
                                Image(systemName: "arrow.triangle.2.circlepath")
                            }
                            Text(isCheckingUpdate ? L10n.t("正在检查…") : L10n.t("检查更新"))
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(updater.isAvailable ? !updater.canCheck : isCheckingUpdate)

                    Button {
                        if let url = URL(string: "https://t.me/noda_mac") {
                            NSWorkspace.shared.open(url)
                        }
                    } label: {
                        Label(L10n.t("加入 Telegram 交流群"), systemImage: "paperplane")
                    }
                    .buttonStyle(.bordered)

                    Button {
                        showTelegramQR.toggle()
                    } label: {
                        Image(systemName: "qrcode")
                    }
                    .buttonStyle(.bordered)
                    .help(L10n.t("扫码加入 Telegram 交流群"))
                    .popover(isPresented: $showTelegramQR, arrowEdge: .bottom) {
                        telegramQRPopover
                    }
                }

                HStack(spacing: 10) {
                    Button(L10n.t("使用手册")) {
                        NSWorkspace.shared.open(langManager.userGuideURL)
                    }
                    .buttonStyle(.bordered)

                    Button(L10n.t("提交问题与反馈")) {
                        if let url = URL(string: "https://github.com/woodti/noda/issues") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    .buttonStyle(.bordered)

                    Button(L10n.t("开源仓库")) {
                        if let url = URL(string: "https://github.com/woodti/noda") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    .buttonStyle(.bordered)
                }
            }

            if let updateResult {
                updateResultBanner(updateResult)
            }

            WoodUIToolsPromoCard(appId: "noda", appName: L10n.t("诺达画板"))
                .frame(maxWidth: 460)
                .padding(.top, 4)

            Spacer()
        }
        .padding(24)
    }

    @ViewBuilder
    private func updateResultBanner(_ result: UpdateCheckResult) -> some View {
        switch result {
        case .upToDate(let current):
            Label(L10n.f("当前 v%@ 已是最新版本", current), systemImage: "checkmark.circle.fill")
                .font(.caption)
                .foregroundStyle(.green)

        case .updateAvailable(let latest, let releaseURL, _):
            VStack(spacing: 8) {
                Label(L10n.f("发现新版本 v%@", latest), systemImage: "sparkles")
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
                HStack(spacing: 8) {
                    Button(L10n.t("前往下载页")) {
                        NSWorkspace.shared.open(releaseURL)
                    }
                    .controlSize(.small)
                    .buttonStyle(.borderedProminent)

                    Button(copiedBrewCommand ? L10n.t("已复制命令") : L10n.t("复制 brew 升级命令")) {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(UpdateChecker.brewUpgradeCommand, forType: .string)
                        copiedBrewCommand = true
                    }
                    .controlSize(.small)
                    .buttonStyle(.bordered)
                }
            }
            .padding(10)
            .background(Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

        case .failed(let message):
            Label(message, systemImage: "exclamationmark.triangle.fill")
                .font(.caption)
                .foregroundStyle(.orange)
                .multilineTextAlignment(.center)
        }
    }

    private func runAIConnectionTest() {
        isTestingAI = true
        aiTestMessage = nil
        let snapshot = store.aiSettings
        Task { @MainActor in
            let res = await AIDiagramService.testConnection(settings: snapshot)
            isTestingAI = false
            switch res {
            case .success(let msg):
                aiTestSucceeded = true
                aiTestMessage = msg
            case .failure(let err):
                aiTestSucceeded = false
                aiTestMessage = err.localizedDescription
            }
        }
    }

    private var telegramQRPopover: some View {
        VStack(spacing: 8) {
            if let qrImage = generateQRCode(for: "https://t.me/noda_mac") {
                Image(nsImage: qrImage)
                    .interpolation(.none)
                    .resizable()
                    .frame(width: 148, height: 148)
                    .padding(8)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            Text(L10n.t("扫码加入 Telegram 交流群"))
                .font(.caption.weight(.semibold))
            Text("t.me/noda_mac")
                .font(.caption2.monospaced())
                .foregroundStyle(.secondary)
        }
        .padding(14)
    }

    private func generateQRCode(for string: String) -> NSImage? {
        guard let filter = CIFilter(name: "CIQRCodeGenerator"),
              let data = string.data(using: .utf8) else { return nil }
        filter.setValue(data, forKey: "inputMessage")
        filter.setValue("M", forKey: "inputCorrectionLevel")
        guard let output = filter.outputImage else { return nil }
        let scaled = output.transformed(by: CGAffineTransform(scaleX: 8, y: 8))
        let ctx = CIContext()
        guard let cg = ctx.createCGImage(scaled, from: scaled.extent) else { return nil }
        return NSImage(cgImage: cg, size: NSSize(width: 160, height: 160))
    }

    private func runUpdateCheck() {
        isCheckingUpdate = true
        copiedBrewCommand = false
        Task { @MainActor in
            updateResult = await UpdateChecker.checkLatestRelease()
            isCheckingUpdate = false
        }
    }
}
