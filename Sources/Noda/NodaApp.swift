import AppKit
import CoreSpotlight
import NodaCore
import SwiftUI

final class NodaAppDelegate: NSObject, NSApplicationDelegate {
    @MainActor var pendingOpenURLs: [URL] = []
    @MainActor var onOpenURLs: (([URL]) -> Void)?
    @MainActor var onWillTerminate: (() -> Void)?

    func applicationDidFinishLaunching(_ notification: Notification) {
        MainActor.assumeIsolated {
            AppearanceManager.shared.applyGlobalNSAppearance()
        }
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func application(_ sender: NSApplication, open urls: [URL]) {
        Task { @MainActor in
            if let handler = onOpenURLs {
                handler(urls)
            } else {
                pendingOpenURLs.append(contentsOf: urls)
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        MainActor.assumeIsolated {
            NotificationCenter.default.post(name: Notification.Name("NodaCommitPendingEdits"), object: nil)
            onWillTerminate?()
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

@main
struct NodaApp: App {
    @NSApplicationDelegateAdaptor(NodaAppDelegate.self) private var appDelegate
    @Environment(\.openWindow) private var openWindow
    @State private var store = BoardStore()
    @State private var updater = AppUpdater()
    @State private var langManager = LocalizationManager.shared
    @State private var primaryWindowID = UUID()

    private var isEditingTextField: Bool {
        NSApp.keyWindow?.firstResponder is NSTextView || NSApp.keyWindow?.firstResponder is NSText
    }

    var body: some Scene {
        let _ = langManager.revision
        Window(L10n.t("诺达画板"), id: "main") {
            ContentView(store: store, windowID: primaryWindowID, isPrimaryWindow: true)
                .id(langManager.resolvedLanguage)
                .environment(\.locale, Locale(identifier: langManager.resolvedLanguage.rawValue))
                .onAppear {
                    appDelegate.onOpenURLs = { urls in
                        openSupportedFiles(urls, newWindow: false)
                    }
                    appDelegate.onWillTerminate = {
                        BoardWindowCoordinator.shared.saveAllBoards()
                    }
                    if !appDelegate.pendingOpenURLs.isEmpty {
                        let urls = appDelegate.pendingOpenURLs
                        appDelegate.pendingOpenURLs.removeAll()
                        openSupportedFiles(urls, newWindow: false)
                    }
                }
                .onOpenURL { url in
                    openSupportedFiles([url], newWindow: false)
                }
                .onReceive(
                    DistributedNotificationCenter.default()
                        .publisher(for: NodaNotification.boardDidChange)
                        .receive(on: RunLoop.main)
                ) { notification in
                    guard let path = notification.object as? String, !path.isEmpty else { return }
                    let url = URL(fileURLWithPath: path)
                    BoardWindowCoordinator.shared.handleExternalChange(at: url)
                }
                .onReceive(
                    DistributedNotificationCenter.default()
                        .publisher(for: NodaNotification.openBoard)
                        .receive(on: RunLoop.main)
                ) { notification in
                    guard let path = notification.object as? String, !path.isEmpty else { return }
                    let newWindow = (notification.userInfo?["newWindow"] as? Bool) ?? false
                    let url = URL(fileURLWithPath: path)
                    openSupportedFiles([url], newWindow: newWindow)
                }
                .onContinueUserActivity(CSSearchableItemActionType) { activity in
                    if let url = SpotlightIndexer.boardURL(from: activity) {
                        openSupportedFiles([url], newWindow: false)
                    }
                }
        }
        .handlesExternalEvents(matching: ["*"])
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1380, height: 860)
        .commands {
            CommandGroup(after: .appInfo) {
                if updater.isAvailable {
                    CheckForUpdatesButton(updater: updater)
                } else {
                    Button(L10n.t("检查更新…")) {
                        if WoodUIToolsBridge.isInstalled {
                            WoodUIToolsBridge.openUpdate(appId: "noda")
                        } else {
                            checkForUpdatesInteractively()
                        }
                    }
                }
                Button(L10n.t("更多 WoodUI 原生应用…")) {
                    WoodUIToolsBridge.openDiscover(from: "noda")
                }
            }

            CommandGroup(replacing: .newItem) {
                Button(L10n.t("画廊与文件夹总览")) {
                    store.isGalleryVisible.toggle()
                }
                .keyboardShortcut("o", modifiers: [.command, .shift])

                Divider()

                Button(L10n.t("新建画板")) {
                    store.createNewBoard(title: L10n.f("画板 %d", store.boards.count + 1))
                }
                .keyboardShortcut("n", modifiers: .command)

                Button(L10n.t("新建分页")) {
                    store.addPage()
                }
                .keyboardShortcut("t", modifiers: .command)

                Button(L10n.t("打开 / 导入 .excalidraw…")) {
                    FileIOHelper.openBoard(into: store)
                }
                .keyboardShortcut("o", modifiers: .command)

                Divider()

                Button(L10n.t("保存")) {
                    store.saveCurrentBoard()
                }
                .keyboardShortcut("s", modifiers: .command)

                Button(L10n.t("另存为 .noda…")) {
                    FileIOHelper.saveAs(store: store)
                }
                .keyboardShortcut("s", modifiers: [.command, .shift])

                Divider()

                Menu(L10n.t("导出")) {
                    Button(L10n.t("高清 PNG (2×)…")) {
                        FileIOHelper.exportPNG(document: store.document, store: store)
                    }
                    Button(L10n.t("复制 2× PNG 到剪贴板")) {
                        store.copyCanvasAsPNG()
                    }
                    .keyboardShortcut("c", modifiers: [.command, .shift])

                    Button(L10n.t("矢量 SVG…")) {
                        FileIOHelper.exportSVG(document: store.document, store: store)
                    }
                    Button(L10n.t("Excalidraw (.excalidraw)…")) {
                        FileIOHelper.exportExcalidraw(document: store.document, store: store)
                    }
                }
            }

            CommandGroup(replacing: .undoRedo) {
                Button(store.undoActionName.map { L10n.f("撤销 %@", $0) } ?? L10n.t("撤销")) {
                    if isEditingTextField {
                        NSApp.sendAction(Selector(("undo:")), to: nil, from: nil)
                    } else {
                        store.undo()
                    }
                }
                .keyboardShortcut("z", modifiers: .command)
                .disabled(!isEditingTextField && !store.canUndo)

                Button(store.redoActionName.map { L10n.f("重做 %@", $0) } ?? L10n.t("重做")) {
                    if isEditingTextField {
                        NSApp.sendAction(Selector(("redo:")), to: nil, from: nil)
                    } else {
                        store.redo()
                    }
                }
                .keyboardShortcut("z", modifiers: [.command, .shift])
                .disabled(!isEditingTextField && !store.canRedo)
            }

            CommandGroup(replacing: .pasteboard) {
                Button(L10n.t("剪切")) {
                    if isEditingTextField {
                        NSApp.sendAction(#selector(NSText.cut(_:)), to: nil, from: nil)
                    } else {
                        store.copySelectedElements()
                        store.deleteSelectedElements()
                    }
                }
                .keyboardShortcut("x", modifiers: .command)

                Button(L10n.t("复制")) {
                    if isEditingTextField {
                        NSApp.sendAction(#selector(NSText.copy(_:)), to: nil, from: nil)
                    } else {
                        store.copySelectedElements()
                    }
                }
                .keyboardShortcut("c", modifiers: .command)

                Button(L10n.t("粘贴")) {
                    if isEditingTextField {
                        NSApp.sendAction(#selector(NSText.paste(_:)), to: nil, from: nil)
                    } else {
                        store.pasteFromClipboard()
                    }
                }
                .keyboardShortcut("v", modifiers: .command)

                Button(L10n.t("拷贝副本")) {
                    guard !isEditingTextField else { return }
                    store.duplicateSelectedElements()
                }
                .keyboardShortcut("d", modifiers: .command)
                .disabled(isEditingTextField || store.selectedIDs.isEmpty)

                Button(L10n.t("全选")) {
                    if isEditingTextField {
                        NSApp.sendAction(#selector(NSText.selectAll(_:)), to: nil, from: nil)
                    } else {
                        store.selectAll()
                    }
                }
                .keyboardShortcut("a", modifiers: .command)

                Divider()

                Button(L10n.t("组合元素")) {
                    guard !isEditingTextField else { return }
                    store.groupSelectedElements()
                }
                .keyboardShortcut("g", modifiers: .command)
                .disabled(isEditingTextField || store.selectedIDs.count < 2)

                Button(L10n.t("取消组合")) {
                    guard !isEditingTextField else { return }
                    store.ungroupSelectedElements()
                }
                .keyboardShortcut("g", modifiers: [.command, .shift])
                .disabled(isEditingTextField || store.selectedIDs.isEmpty)

                Button(L10n.t("锁定 / 解锁选中元素")) {
                    guard !isEditingTextField else { return }
                    store.toggleLockSelectedElements()
                }
                .keyboardShortcut("l", modifiers: .command)
                .disabled(isEditingTextField || store.selectedIDs.isEmpty)

                Divider()

                Button(L10n.t("搜索画板与节点")) {
                    if store.isGalleryVisible {
                        store.galleryFocusSearchToken &+= 1
                    } else {
                        withAnimation(.snappy) {
                            store.isSearchVisible = true
                        }
                    }
                }
                .keyboardShortcut("f", modifiers: .command)

                Button(L10n.t("命令面板")) {
                    store.isCommandPaletteVisible.toggle()
                }
                .keyboardShortcut("k", modifiers: .command)
            }

            CommandMenu(L10n.t("画布")) {
                Button(L10n.t("插入文本框")) {
                    store.insertTextBox()
                }
                Button(L10n.t("插入思维导图")) {
                    _ = store.insertMindMap()
                }
                Button(L10n.t("插入数据表格")) {
                    _ = store.insertTable()
                }
                Divider()
                Button(L10n.t("文字加粗")) {
                    store.toggleSelectedBold()
                }
                .keyboardShortcut("b", modifiers: .command)

                Button(L10n.t("增大字号")) {
                    store.adjustSelectedFontSize(by: 2)
                }
                .keyboardShortcut("=", modifiers: [.command, .shift])

                Button(L10n.t("减小字号")) {
                    store.adjustSelectedFontSize(by: -2)
                }
                .keyboardShortcut("-", modifiers: [.command, .shift])

                Divider()
                Button(L10n.t("切换手绘风格 (Sketchy)")) {
                    store.setRenderStyle(.sketchy)
                }
                Button(L10n.t("切换精准架构风 (Architectural)")) {
                    store.setRenderStyle(.architectural)
                }
                Divider()
                Menu(L10n.t("画布背景主题")) {
                    ForEach(CanvasThemePreset.allCases.filter { $0 != .custom }) { preset in
                        Button(preset.chineseName) {
                            store.setThemePreset(preset)
                        }
                    }
                }
                Menu(L10n.t("底纹图案")) {
                    ForEach(CanvasBackground.allCases) { bg in
                        Button(bg.chineseName) {
                            store.document.background = bg
                            store.bumpRevision()
                            store.saveCurrentBoard(silent: true)
                        }
                    }
                }
                Button(L10n.t("一键整齐自动排版")) {
                    store.autoLayoutCurrentPage()
                }
                .keyboardShortcut("l", modifiers: [.command, .shift])

                Divider()
                Button(L10n.t("放大")) { store.zoom(by: 1.2) }
                    .keyboardShortcut("=", modifiers: .command)
                Button(L10n.t("缩小")) { store.zoom(by: 0.82) }
                    .keyboardShortcut("-", modifiers: .command)
                Button(L10n.t("重置缩放 (100%)")) { store.resetZoom() }
                    .keyboardShortcut("0", modifiers: .command)
                Button(L10n.t("适配全部内容")) { store.zoomToFit() }
                    .keyboardShortcut("1", modifiers: .command)

                Divider()
                Button((BoardWindowCoordinator.shared.activeStore ?? store).isPresentationMode ? L10n.t("退出展示模式") : L10n.t("展示模式")) {
                    withAnimation(.snappy(duration: 0.24)) {
                        (BoardWindowCoordinator.shared.activeStore ?? store).togglePresentationMode()
                    }
                }
                .keyboardShortcut("\\", modifiers: .command)
            }

            CommandMenu("AI & Skills") {
                Button(L10n.t("AI & Skills 架构工作室…")) {
                    store.isAISheetVisible = true
                }
                .keyboardShortcut("a", modifiers: [.command, .shift])

                Button(L10n.t("Mermaid 双向工作室…")) {
                    store.isMermaidSheetVisible = true
                }
                .keyboardShortcut("m", modifiers: [.command, .shift])

                Divider()

                Button(L10n.t("AI 总结当前画布为便签")) {
                    store.aiExplainBoardToStickyNote()
                }

                Button(L10n.t("AI 拆解选中节点")) {
                    store.aiExpandSelectedNode()
                }

                Divider()

                Button(L10n.t("复制画布 AI 语义图谱 JSON")) {
                    store.copySemanticJSONSnapshot()
                }
            }

            CommandGroup(replacing: .help) {
                Button(L10n.t("诺达画板使用手册")) {
                    NSWorkspace.shared.open(langManager.userGuideURL)
                }
                .keyboardShortcut("?", modifiers: .command)

                Button(L10n.t("访问官方网站")) {
                    NSWorkspace.shared.open(langManager.websiteURL)
                }

                Divider()

                Button(L10n.t("提交问题与反馈")) {
                    if let url = URL(string: "https://github.com/woodti/noda/issues") {
                        NSWorkspace.shared.open(url)
                    }
                }
            }
        }

        WindowGroup(id: "board", for: URL.self) { $boardURL in
            SecondaryBoardWindowView(initialURL: boardURL)
                .id(langManager.resolvedLanguage)
                .environment(\.locale, Locale(identifier: langManager.resolvedLanguage.rawValue))
        }
        .handlesExternalEvents(matching: [])
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1320, height: 840)

        Settings {
            SettingsView(store: store, updater: updater)
        }
    }

    @MainActor
    private func openSupportedFiles(_ urls: [URL], newWindow: Bool) {
        for url in urls {
            let ext = url.pathExtension.lowercased()
            if ext == BoardDocument.fileExtension || ext == "excalidraw" {
                BoardWindowCoordinator.shared.open(url: url, newWindow: newWindow) { targetURL in
                    openWindow(id: "board", value: targetURL)
                }
                return
            }
        }
    }

    @MainActor
    private func checkForUpdatesInteractively() {
        store.statusMessage = L10n.t("正在检查更新…")
        Task { @MainActor in
            let result = await UpdateChecker.checkLatestRelease()
            store.statusMessage = nil
            let alert = NSAlert()
            switch result {
            case .upToDate(let current):
                alert.alertStyle = .informational
                alert.messageText = L10n.t("已是最新版本")
                alert.informativeText = L10n.f("当前使用的诺达画板 v%@ 已是 GitHub 最新正式版本。", current)
                alert.addButton(withTitle: L10n.t("好"))
                alert.runModal()

            case .updateAvailable(let latest, let releaseURL, _):
                alert.alertStyle = .informational
                alert.messageText = L10n.f("发现新版本 v%@", latest)
                alert.informativeText = L10n.f("当前版本为 v%@。\n你可以前往 GitHub Release 下载最新公证版 DMG，或通过 Homebrew 一键升级。", UpdateChecker.currentBundleVersion())
                alert.addButton(withTitle: L10n.t("打开下载页"))
                alert.addButton(withTitle: L10n.t("复制 brew 升级命令"))
                alert.addButton(withTitle: L10n.t("稍后"))
                let resp = alert.runModal()
                if resp == .alertFirstButtonReturn {
                    NSWorkspace.shared.open(releaseURL)
                } else if resp == .alertSecondButtonReturn {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(UpdateChecker.brewUpgradeCommand, forType: .string)
                    store.statusMessage = L10n.f("已复制：%@", UpdateChecker.brewUpgradeCommand)
                }

            case .failed(let message):
                alert.alertStyle = .warning
                alert.messageText = L10n.t("检查更新失败")
                alert.informativeText = message
                alert.addButton(withTitle: L10n.t("好"))
                alert.runModal()
            }
        }
    }
}

private struct SecondaryBoardWindowView: View {
    let initialURL: URL?
    @State private var store = BoardStore(loadInitialWorkspace: false)
    @State private var windowID = UUID()
    @State private var didLoadInitial = false

    var body: some View {
        ContentView(store: store, windowID: windowID, isPrimaryWindow: false)
            .onAppear {
                guard !didLoadInitial else { return }
                didLoadInitial = true
                store.refreshBoards()
                if let initialURL {
                    store.openBoard(at: initialURL)
                }
            }
    }
}
