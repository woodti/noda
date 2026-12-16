import AppKit
import NodaCore
import SwiftUI

struct CommandPaletteView: View {
    @Bindable var store: BoardStore
    @State private var query: String = ""
    @State private var selectedIndex: Int = 0
    @State private var escapeMonitor: Any?
    @FocusState private var isFocused: Bool

    private struct CommandItem: Identifiable {
        let id = UUID()
        let title: String
        let subtitle: String
        let icon: String
        let shortcut: String
        let action: () -> Void
    }

    private var commands: [CommandItem] {
        [
            CommandItem(title: L10n.t("打开画廊与文件夹总览"), subtitle: L10n.t("按文件夹分类浏览所有本地画板的实时缩略图"), icon: "square.grid.2x2", shortcut: "⇧⌘O") {
                withAnimation(.snappy) { store.isGalleryVisible.toggle() }
            },
            CommandItem(title: store.isPresentationMode ? L10n.t("退出展示模式") : L10n.t("展示模式"), subtitle: L10n.t("隐藏所有工具栏，仅保留全屏画布与小地图（适合演示及与 Agent 协作）"), icon: "play.rectangle", shortcut: "⌘\\") {
                withAnimation(.snappy(duration: 0.24)) { store.togglePresentationMode() }
            },
            CommandItem(title: L10n.t("AI & Skills 架构工作室"), subtitle: L10n.t("组合 Skills、自定义 System Prompt、DeepSeek Flash 生成架构图/思维导图/表格"), icon: "sparkles", shortcut: "⇧⌘A") {
                store.isAISheetVisible = true
            },
            CommandItem(title: L10n.t("插入思维导图"), subtitle: L10n.t("在画布创建交互式思维导图（Tab 添加子节点，⌘↩ 添加同级）"), icon: "point.3.connected.trianglepath.dotted", shortcut: "M") {
                _ = store.insertMindMap()
            },
            CommandItem(title: L10n.t("插入数据表格"), subtitle: L10n.t("创建支持单元格 Tab 跳转与 Markdown 互转的可编辑表格"), icon: "tablecells", shortcut: "G") {
                _ = store.insertTable()
            },
            CommandItem(title: L10n.t("AI 总结当前画布为便签"), subtitle: L10n.t("自动阅读当前图表并生成要点便签"), icon: "note.text", shortcut: "") {
                store.aiExplainBoardToStickyNote()
            },
            CommandItem(title: L10n.t("复制画布 AI 语义图谱 JSON"), subtitle: L10n.t("导出 Token 优化的结构化节点/边/表格/备注 JSON，可直接喂给任意 Agent"), icon: "curlybraces", shortcut: "") {
                store.copySemanticJSONSnapshot()
            },
            CommandItem(title: L10n.t("Mermaid 双向工作室"), subtitle: L10n.t("导入 Mermaid 代码或导出当前画布"), icon: "chevron.left.forwardslash.chevron.right", shortcut: "⇧⌘M") {
                store.isMermaidSheetVisible = true
            },
            CommandItem(title: L10n.t("一键整齐自动排版"), subtitle: L10n.t("基于拓扑层级自动重排当前页节点"), icon: "rectangle.3.group", shortcut: "⇧⌘L") {
                store.autoLayoutCurrentPage()
            },
            CommandItem(title: L10n.t("切换为手绘风格 (Sketchy)"), subtitle: L10n.t("Excalidraw 手绘草图质感"), icon: "scribble", shortcut: "") {
                store.setRenderStyle(.sketchy)
            },
            CommandItem(title: L10n.t("切换为精准架构风 (Architectural)"), subtitle: L10n.t("Draw.io 工程级精准矢量与正交连线"), icon: "square.on.square.dashed", shortcut: "") {
                store.setRenderStyle(.architectural)
            },
            CommandItem(title: L10n.t("切换画布主题：工程蓝图"), subtitle: L10n.t("经典深蓝蓝图背景与青色网格"), icon: "grid", shortcut: "") {
                store.setThemePreset(.blueprint)
            },
            CommandItem(title: L10n.t("切换画布主题：暖纸白"), subtitle: L10n.t("柔和温暖的纸张书写质感"), icon: "doc.plaintext", shortcut: "") {
                store.setThemePreset(.paper)
            },
            CommandItem(title: L10n.t("切换画布主题：暗夜深空"), subtitle: L10n.t("低眩光深色画布"), icon: "moon.stars", shortcut: "") {
                store.setThemePreset(.midnight)
            },
            CommandItem(title: L10n.t("复制画布为 2× 高清 PNG"), subtitle: L10n.t("直接粘贴到飞书 / Slack / Notion / GitHub"), icon: "photo.on.rectangle", shortcut: "⇧⌘C") {
                store.copyCanvasAsPNG()
            },
            CommandItem(title: L10n.t("搜索画板与节点"), subtitle: L10n.t("全局搜索当前画布及所有本地 .noda 文件"), icon: "magnifyingglass", shortcut: "⌘F") {
                store.isSearchVisible = true
            },
            CommandItem(title: L10n.t("新建分页"), subtitle: L10n.t("在当前画板内新增一个 Tab 画布页"), icon: "plus.rectangle.on.rectangle", shortcut: "⌘T") {
                store.addPage()
            },
            CommandItem(title: L10n.t("打开组件库（架构 Stencils）"), subtitle: L10n.t("快速插入网关、微服务、数据库、Redis、LLM 等组件"), icon: "square.grid.2x2", shortcut: "") {
                store.isSidebarVisible = true
                store.sidebarTab = .shapes
            },
            CommandItem(title: L10n.t("打开 Skills 侧边栏"), subtitle: L10n.t("一键勾选启用的 AI Diagram Skills"), icon: "wand.and.stars", shortcut: "") {
                store.isSidebarVisible = true
                store.sidebarTab = .skills
            },
            CommandItem(title: L10n.t("缩放以适配全部内容"), subtitle: L10n.t("居中适配当前页所有元素"), icon: "viewfinder", shortcut: "⌘1") {
                store.zoomToFit()
            },
            CommandItem(title: L10n.t("新建本地画板"), subtitle: L10n.t("在 ~/Documents/Noda 创建新画板"), icon: "doc.badge.plus", shortcut: "⌘N") {
                store.createNewBoard(title: L10n.f("画板 %d", store.boards.count + 1))
            },
            CommandItem(title: L10n.t("打开 / 导入 .excalidraw"), subtitle: L10n.t("兼容打开 .noda 和 .excalidraw 文件"), icon: "folder", shortcut: "⌘O") {
                FileIOHelper.openBoard(into: store)
            },
            CommandItem(title: L10n.t("导出高清 PNG"), subtitle: L10n.t("2× Retina 导出当前画板"), icon: "photo", shortcut: "") {
                FileIOHelper.exportPNG(document: store.document, store: store)
            },
            CommandItem(title: L10n.t("导出矢量 SVG"), subtitle: L10n.t("导出可缩放矢量图"), icon: "doc.text.image", shortcut: "") {
                FileIOHelper.exportSVG(document: store.document, store: store)
            },
            CommandItem(title: L10n.t("导出为 .excalidraw"), subtitle: L10n.t("兼容 Excalidraw 网页与桌面版"), icon: "square.and.arrow.up", shortcut: "") {
                FileIOHelper.exportExcalidraw(document: store.document, store: store)
            },
            CommandItem(title: L10n.t("保存当前画板"), subtitle: L10n.t("写入本地 .noda 文件"), icon: "square.and.arrow.down", shortcut: "⌘S") {
                store.saveCurrentBoard()
            },
            CommandItem(title: L10n.t("打开诺达画板使用手册"), subtitle: L10n.t("在浏览器查阅完整图文说明与快捷键速查"), icon: "book", shortcut: "⌘?") {
                NSWorkspace.shared.open(LocalizationManager.shared.userGuideURL)
            },
        ]
    }

    private var filteredCommands: [CommandItem] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return commands }
        return commands.filter {
            $0.title.lowercased().contains(q) || $0.subtitle.lowercased().contains(q)
        }
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.24)
                .ignoresSafeArea()
                .onTapGesture { store.isCommandPaletteVisible = false }

            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    Image(systemName: "command")
                        .foregroundStyle(.secondary)
                    TextField(L10n.t("输入命令、主题或 AI 功能…"), text: $query)
                        .textFieldStyle(.plain)
                        .font(.system(size: 15))
                        .focused($isFocused)
                        .onSubmit {
                            let list = filteredCommands
                            guard !list.isEmpty else { return }
                            let idx = min(selectedIndex, list.count - 1)
                            let chosen = list[idx]
                            store.isCommandPaletteVisible = false
                            chosen.action()
                        }
                    Button("ESC") {
                        store.isCommandPaletteVisible = false
                    }
                    .keyboardShortcut(.cancelAction)
                    .font(.caption.monospaced())
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                }
                .padding(14)

                Divider()

                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(Array(filteredCommands.enumerated()), id: \.element.id) { idx, cmd in
                                let isSelected = idx == selectedIndex
                                Button {
                                    store.isCommandPaletteVisible = false
                                    cmd.action()
                                } label: {
                                    HStack(spacing: 10) {
                                        Image(systemName: cmd.icon)
                                            .font(.system(size: 14))
                                            .foregroundStyle(Color.accentColor)
                                            .frame(width: 24)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(cmd.title)
                                                .font(.system(size: 13, weight: .medium))
                                            Text(cmd.subtitle)
                                                .font(.system(size: 11))
                                                .foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        if !cmd.shortcut.isEmpty {
                                            Text(cmd.shortcut)
                                                .font(.system(size: 11, design: .monospaced))
                                                .foregroundStyle(.secondary)
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 5))
                                        }
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .fill(isSelected ? Color.accentColor.opacity(0.14) : Color.clear)
                                    )
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .id(idx)
                            }
                        }
                        .padding(6)
                    }
                    .frame(maxHeight: 380)
                    .onChange(of: selectedIndex) { _, newIdx in
                        withAnimation(.snappy) {
                            proxy.scrollTo(newIdx, anchor: .center)
                        }
                    }
                }
            }
            .frame(width: 540)
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: .black.opacity(0.26), radius: 28, y: 12)
        }
        .onExitCommand {
            store.isCommandPaletteVisible = false
        }
        .onChange(of: query) { _, _ in
            selectedIndex = 0
        }
        .onAppear {
            isFocused = true
            escapeMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                if let tv = NSApp.keyWindow?.firstResponder as? NSTextView, tv.hasMarkedText() {
                    return event
                }
                if event.keyCode == 53 { // Escape
                    Task { @MainActor in store.isCommandPaletteVisible = false }
                    return nil
                }
                if event.keyCode == 125 { // Down Arrow
                    let count = filteredCommands.count
                    if count > 0 {
                        selectedIndex = (selectedIndex + 1) % count
                    }
                    return nil
                }
                if event.keyCode == 126 { // Up Arrow
                    let count = filteredCommands.count
                    if count > 0 {
                        selectedIndex = (selectedIndex - 1 + count) % count
                    }
                    return nil
                }
                return event
            }
        }
        .onDisappear {
            if let monitor = escapeMonitor {
                NSEvent.removeMonitor(monitor)
                escapeMonitor = nil
            }
        }
    }
}
