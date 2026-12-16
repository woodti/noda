import AppKit
import NodaCore
import SwiftUI

struct ContentView: View {
    @Bindable var store: BoardStore
    var windowID: UUID = UUID()
    var isPrimaryWindow: Bool = true
    @State private var appearanceManager = AppearanceManager.shared
    @State private var showThemePopover = false
    @State private var isHoveringPresentationPill = false
    @Namespace private var hudGlassNS

    /// Resolves window color scheme so Liquid Glass toolbars stay high-contrast even when
    /// macOS is in Dark Mode and the canvas uses a light theme (or vice versa).
    private var resolvedWindowColorScheme: ColorScheme? {
        if store.isGalleryVisible {
            switch appearanceManager.selectedAppearance {
            case .light: return .light
            case .dark: return .dark
            case .matchCanvas, .system: return nil
            }
        }
        guard let isDark = appearanceManager.selectedAppearance.resolvedWindowIsDark(
            for: store.document,
            systemIsDark: AppearanceManager.isSystemDarkMode
        ) else {
            return nil
        }
        return isDark ? .dark : .light
    }

    var body: some View {
        ZStack {
            if store.isGalleryVisible {
                BoardGalleryView(store: store)
                    .transition(.opacity)
            } else {
                canvasWorkspaceBody
            }

            if store.isCommandPaletteVisible {
                CommandPaletteView(store: store)
                    .transition(.opacity)
            }
        }
        .background(
            WindowAccessorView(
                windowID: windowID,
                store: store,
                isPrimary: isPrimaryWindow,
                title: store.document.title,
                fileURL: store.currentFileURL
            )
            .frame(width: 0, height: 0)
        )
        .navigationTitle(store.document.title)
        .preferredColorScheme(resolvedWindowColorScheme)
        .sheet(isPresented: $store.isAISheetVisible) {
            AIDiagramSheet(store: store)
        }
        .sheet(isPresented: $store.isMermaidSheetVisible) {
            MermaidSheet(store: store)
        }
        .frame(minWidth: 1040, minHeight: 680)
    }

    private var canvasWorkspaceBody: some View {
        ZStack {
            // Full-bleed 120Hz infinite canvas
            InfiniteCanvasView(store: store)
                .ignoresSafeArea()

            if store.isPresentationMode {
                presentationOverlay
                    .transition(.opacity)
            } else {
                // Floating macOS 26 Liquid Glass HUD
                VStack(spacing: 0) {
                    // Unified Top Glass Container (Title | Tool Dock | Utility Pill + Morphing Selection Bar)
                    GlassEffectContainer(spacing: 10) {
                        VStack(spacing: 8) {
                            HStack(alignment: .center, spacing: 10) {
                                HStack(spacing: 6) {
                                    Button {
                                        withAnimation(.snappy) {
                                            store.isGalleryVisible = true
                                        }
                                    } label: {
                                        Image(systemName: "square.grid.2x2")
                                            .frame(width: 24, height: 24)
                                    }
                                    .buttonStyle(.plain)
                                    .help(L10n.t("画廊与文件夹总览 (⇧⌘O)"))

                                    Button {
                                        withAnimation(.snappy) {
                                            store.isSidebarVisible.toggle()
                                        }
                                    } label: {
                                        Image(systemName: "sidebar.left")
                                            .frame(width: 24, height: 24)
                                    }
                                    .buttonStyle(.plain)
                                    .help(L10n.t("显示/隐藏侧边栏（画板 / 组件 / Skills）"))

                                    Divider().frame(height: 15)

                                    TextField(L10n.t("画板标题"), text: Binding(
                                        get: { store.document.title },
                                        set: {
                                            store.document.title = $0
                                            store.bumpRevision()
                                        }
                                    ))
                                    .textFieldStyle(.plain)
                                    .font(.system(size: 13, weight: .semibold))
                                    .frame(minWidth: 96, maxWidth: 160)
                                    .onSubmit {
                                        store.saveCurrentBoard(silent: true)
                                    }
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .glassEffect(.regular.interactive(), in: .capsule)
                                .glassEffectID("top-title", in: hudGlassNS)
                                .padding(.leading, 68)

                                Spacer(minLength: 6)

                                FloatingToolbarView(store: store, glassNamespace: hudGlassNS)

                                Spacer(minLength: 6)

                                HStack(spacing: 5) {
                                    // 1-click Canvas Background & Theme quick popover
                                    Button {
                                        showThemePopover.toggle()
                                    } label: {
                                        Image(systemName: "paintpalette")
                                            .frame(width: 25, height: 24)
                                    }
                                    .buttonStyle(.plain)
                                    .help(L10n.t("切换画布背景主题与底纹"))
                                    .popover(isPresented: $showThemePopover, arrowEdge: .bottom) {
                                        quickThemePopover
                                    }

                                    Button {
                                        store.copyCanvasAsPNG()
                                    } label: {
                                        Image(systemName: "photo.on.rectangle")
                                            .frame(width: 25, height: 24)
                                    }
                                    .buttonStyle(.plain)
                                    .help(L10n.t("复制 2× 高清 PNG 到剪贴板 (⇧⌘C)"))

                                    Button {
                                        withAnimation(.snappy) {
                                            store.isSearchVisible.toggle()
                                        }
                                    } label: {
                                        Image(systemName: "magnifyingglass")
                                            .frame(width: 25, height: 24)
                                    }
                                    .buttonStyle(.plain)
                                    .help(L10n.t("搜索节点、表格与全部本地画板 (⌘F)"))

                                    Button {
                                        withAnimation(.snappy) {
                                            store.isCommandPaletteVisible.toggle()
                                        }
                                    } label: {
                                        Image(systemName: "command")
                                            .frame(width: 25, height: 24)
                                    }
                                    .buttonStyle(.plain)
                                    .help(L10n.t("命令面板 (⌘K)"))

                                    Button {
                                        withAnimation(.snappy(duration: 0.24)) {
                                            store.togglePresentationMode()
                                        }
                                    } label: {
                                        Image(systemName: "play.rectangle")
                                            .frame(width: 25, height: 24)
                                    }
                                    .buttonStyle(.plain)
                                    .help(L10n.t("展示模式 (⌘\\)"))

                                    Button {
                                        withAnimation(.snappy) {
                                            store.isInspectorVisible.toggle()
                                        }
                                    } label: {
                                        Image(systemName: "sidebar.right")
                                            .foregroundStyle(store.isInspectorVisible ? Color.accentColor : Color.primary)
                                            .frame(width: 25, height: 24)
                                    }
                                    .buttonStyle(.plain)
                                    .help(L10n.t("显示/隐藏详细属性与背景设置面板"))
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .glassEffect(.regular.interactive(), in: .capsule)
                                .glassEffectID("top-utils", in: hudGlassNS)
                            }
                            .padding(.horizontal, 16)
                            .padding(.top, 8)

                            // Contextual Floating Selection Action Bar (liquid-morphs smoothly beneath dock!)
                            if !store.selectedIDs.isEmpty {
                                FloatingSelectionBarView(store: store, glassNamespace: hudGlassNS)
                            }
                        }
                        .animation(.snappy(duration: 0.26), value: store.selectedIDs.isEmpty)
                    }

                    // Middle region: Left Drawer | Open Canvas | Right Search + Inspector
                    GlassEffectContainer(spacing: 12) {
                        HStack(alignment: .top) {
                            if store.isSidebarVisible {
                                WorkspaceSidebarView(store: store)
                                    .glassEffectID("left-drawer", in: hudGlassNS)
                                    .padding(.leading, 14)
                                    .padding(.top, 10)
                                    .padding(.bottom, 12)
                                    .transition(.move(edge: .leading).combined(with: .opacity))
                            }

                            Spacer()

                            VStack(alignment: .trailing, spacing: 10) {
                                if store.isSearchVisible {
                                    SearchOverlayView(store: store)
                                        .glassEffectID("search-overlay", in: hudGlassNS)
                                        .transition(.move(edge: .top).combined(with: .opacity))
                                }

                                if store.isInspectorVisible {
                                    InspectorPanelView(store: store)
                                        .glassEffectID("right-inspector", in: hudGlassNS)
                                        .transition(.move(edge: .trailing).combined(with: .opacity))
                                }
                            }
                            .padding(.trailing, 14)
                            .padding(.top, 10)
                            .padding(.bottom, 12)
                        }
                        .animation(.snappy(duration: 0.26), value: store.isSidebarVisible)
                        .animation(.snappy(duration: 0.26), value: store.isSearchVisible)
                        .animation(.snappy(duration: 0.26), value: store.isInspectorVisible)
                    }

                    Spacer(minLength: 0)

                    // Bottom HUD (Undo/Zoom | Multi-Page Tabs | Toast | Style + Mermaid + AI Skills)
                    BottomOverlayBarsView(store: store)
                }
                .transition(.opacity)
            }
        }
        .animation(.snappy(duration: 0.24), value: store.isPresentationMode)
        .overlay(alignment: .bottomTrailing) {
            if store.showMinimap {
                CanvasMinimapView(store: store)
                    .padding(.trailing, (!store.isPresentationMode && store.isInspectorVisible) ? 284 : 16)
                    .padding(.bottom, store.isPresentationMode ? 16 : 64)
                    .animation(.snappy, value: store.isInspectorVisible)
                    .animation(.snappy, value: store.isPresentationMode)
            }
        }
    }

    /// Ultra-minimal floating pill shown in Presentation Mode: auto-dims when idle so the canvas
    /// stays distraction-free while preserving one-click page switching and exit.
    private var presentationOverlay: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text(store.document.title)
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)
                    .frame(maxWidth: 200)

                if store.document.pages.count > 1 {
                    Divider().frame(height: 12)
                    let idx = store.document.activePageIndex
                    Button {
                        let prev = (idx - 1 + store.document.pages.count) % store.document.pages.count
                        store.selectPage(store.document.pages[prev].id)
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 10.5, weight: .semibold))
                            .frame(width: 18, height: 18)
                    }
                    .buttonStyle(.plain)

                    Text("\(idx + 1)/\(store.document.pages.count)")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)

                    Button {
                        let next = (idx + 1) % store.document.pages.count
                        store.selectPage(store.document.pages[next].id)
                    } label: {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10.5, weight: .semibold))
                            .frame(width: 18, height: 18)
                    }
                    .buttonStyle(.plain)
                }

                Divider().frame(height: 12)

                Button {
                    withAnimation(.snappy(duration: 0.24)) {
                        store.isPresentationMode = false
                    }
                } label: {
                    Label(L10n.t("退出展示"), systemImage: "xmark.circle")
                        .font(.system(size: 11.5, weight: .medium))
                }
                .buttonStyle(.plain)
                .help(L10n.t("退出展示模式 (⌘\\ / Esc)"))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .glassEffect(.regular.interactive(), in: .capsule)
            .opacity(isHoveringPresentationPill ? 1.0 : 0.28)
            .animation(.easeInOut(duration: 0.2), value: isHoveringPresentationPill)
            .onHover { hovering in
                isHoveringPresentationPill = hovering
            }
            .padding(.top, 10)

            Spacer()

            if let msg = store.statusMessage {
                Text(msg)
                    .font(.system(size: 11.5, weight: .medium))
                    .lineLimit(1)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .glassEffect(.regular, in: .capsule)
                    .padding(.bottom, 16)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
    }

    private var quickThemePopover: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L10n.t("画布主题与底纹"))
                .font(.system(size: 12, weight: .semibold))

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 6) {
                ForEach(CanvasThemePreset.allCases.filter { $0 != .custom }) { preset in
                    let isSelected = store.document.themePreset == preset
                    Button {
                        store.setThemePreset(preset)
                    } label: {
                        VStack(spacing: 3) {
                            let bg = preset.backgroundColor?.rgba
                            RoundedRectangle(cornerRadius: 7)
                                .fill(bg.map { Color(red: $0.r, green: $0.g, blue: $0.b) } ?? Color(nsColor: .windowBackgroundColor))
                                .frame(height: 24)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 7)
                                        .strokeBorder(isSelected ? Color.accentColor : Color.primary.opacity(0.18), lineWidth: isSelected ? 2 : 0.8)
                                )
                            Text(preset.chineseName)
                                .font(.system(size: 9.5, weight: isSelected ? .semibold : .regular))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack(spacing: 4) {
                ForEach(CanvasBackground.allCases) { pat in
                    let active = store.document.background == pat
                    Button {
                        store.document.background = pat
                        store.bumpRevision()
                        store.saveCurrentBoard(silent: true)
                    } label: {
                        Text(pat.chineseName)
                            .font(.system(size: 10.5, weight: active ? .semibold : .regular))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5)
                            .background(RoundedRectangle(cornerRadius: 7).fill(active ? Color.accentColor : Color.primary.opacity(0.06)))
                            .foregroundStyle(active ? .white : .primary)
                    }
                    .buttonStyle(.plain)
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text(L10n.t("窗口外观"))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)

                HStack(spacing: 4) {
                    ForEach(AppAppearance.allCases) { mode in
                        let active = appearanceManager.selectedAppearance == mode
                        Button {
                            appearanceManager.selectedAppearance = mode
                        } label: {
                            Text(mode.displayName)
                                .font(.system(size: 10.5, weight: active ? .semibold : .regular))
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 5)
                                .background(RoundedRectangle(cornerRadius: 7).fill(active ? Color.accentColor : Color.primary.opacity(0.06)))
                                .foregroundStyle(active ? .white : .primary)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(12)
        .frame(width: 296)
    }
}
