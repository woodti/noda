import AppKit
import NodaCore
import SwiftUI
import UniformTypeIdentifiers

struct WorkspaceSidebarView: View {
    @Bindable var store: BoardStore
    @State private var filterText: String = ""
    @State private var isCreatingFolder = false
    @State private var newFolderName = ""
    @State private var collapsedProjectIDs: Set<String> = []
    @State private var expandedBoardPaths: Set<String> = []
    @State private var manuallyCollapsedBoardPaths: Set<String> = []
    @State private var libraryMode: Int = 0
    @State private var librarySearchText: String = ""

    private var allFlatFolders: [BoardFolder] {
        store.cachedFlatFolders
    }

    private var projectGroups: [BoardProjectGroup] {
        isSearching ? store.sidebarProjectGroups(filter: filterText) : store.cachedSidebarProjects
    }

    private var isSearching: Bool {
        !filterText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func isProjectExpanded(_ group: BoardProjectGroup) -> Bool {
        isSearching || !collapsedProjectIDs.contains(group.id)
    }

    private func isBoardExpanded(_ summary: BoardSummary, isActive: Bool) -> Bool {
        let path = summary.url.standardizedFileURL.path
        if isSearching { return !summary.pages.isEmpty }
        if expandedBoardPaths.contains(path) { return true }
        if isActive && !manuallyCollapsedBoardPaths.contains(path) { return true }
        return false
    }

    private func toggleBoardExpansion(_ summary: BoardSummary, isActive: Bool) {
        let path = summary.url.standardizedFileURL.path
        if isBoardExpanded(summary, isActive: isActive) {
            expandedBoardPaths.remove(path)
            if isActive { manuallyCollapsedBoardPaths.insert(path) }
        } else {
            manuallyCollapsedBoardPaths.remove(path)
            expandedBoardPaths.insert(path)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Top segmented tab switcher
            Picker("", selection: $store.sidebarTab) {
                ForEach(SidebarTab.allCases) { tab in
                    Text(tab.title).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(.horizontal, 10)
            .padding(.top, 10)
            .padding(.bottom, 8)

            Divider().opacity(0.6)

            switch store.sidebarTab {
            case .boards:
                boardsTabContent
            case .shapes:
                shapesTabContent
            case .skills:
                skillsTabContent
            }
        }
        .frame(width: 262)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .onChange(of: store.currentFileURL) { _, newURL in
            guard let path = newURL?.standardizedFileURL.path else { return }
            manuallyCollapsedBoardPaths.remove(path)
            // Ensure parent project of the newly opened board is expanded
            for group in projectGroups where group.boards.contains(where: { $0.url.standardizedFileURL.path == path }) {
                collapsedProjectIDs.remove(group.id)
            }
        }
        .alert(L10n.t("新建文件夹"), isPresented: $isCreatingFolder) {
            TextField(L10n.t("文件夹名称"), text: $newFolderName)
            Button(L10n.t("取消"), role: .cancel) {}
            Button(L10n.t("创建")) {
                let clean = newFolderName.trimmingCharacters(in: .whitespacesAndNewlines)
                if !clean.isEmpty {
                    store.createFolder(name: clean)
                }
            }
        }
    }

    // MARK: - Tab 1: Hierarchical Project -> Board -> Page Outline

    private var boardsTabContent: some View {
        VStack(spacing: 0) {
            // Quick Gallery + New Folder + New Board row
            HStack(spacing: 6) {
                Button {
                    withAnimation(.snappy) {
                        store.isGalleryVisible = true
                    }
                } label: {
                    Label(L10n.t("画廊视图"), systemImage: "square.grid.2x2")
                        .font(.system(size: 11.5, weight: .medium))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 7))
                }
                .buttonStyle(.plain)
                .help(L10n.t("打开画廊与文件夹总览 (⇧⌘O)"))

                Button {
                    newFolderName = ""
                    isCreatingFolder = true
                } label: {
                    Image(systemName: "folder.badge.plus")
                        .font(.system(size: 12))
                        .frame(width: 26, height: 26)
                        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 7))
                }
                .buttonStyle(.plain)
                .help(L10n.t("新建文件夹"))

                Button {
                    store.createNewBoard(title: L10n.f("画板 %d", store.boards.count + 1))
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(width: 26, height: 26)
                        .background(Color.accentColor.opacity(0.14), in: RoundedRectangle(cornerRadius: 7))
                }
                .buttonStyle(.plain)
                .help(L10n.t("新建画板 (⌘N)"))
            }
            .padding(.horizontal, 10)
            .padding(.top, 8)

            // Search box (matches projects, boards, and pages)
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField(L10n.t("过滤画板…"), text: $filterText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                if !filterText.isEmpty {
                    Button { filterText = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
            .padding(.horizontal, 10)
            .padding(.vertical, 8)

            // 3-Level Outline: Project (Folder) -> Board -> Page
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 6) {
                    ForEach(projectGroups) { group in
                        projectSection(group)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 10)
            }

            Divider().opacity(0.6)

            HStack(spacing: 8) {
                Button {
                    FileIOHelper.openBoard(into: store)
                } label: {
                    Label(L10n.t("打开 / 导入"), systemImage: "folder")
                        .font(.system(size: 11.5, weight: .medium))
                }
                .buttonStyle(.plain)
                .help(L10n.t("打开 .noda 或导入 .excalidraw"))

                Spacer()

                Button {
                    NSWorkspace.shared.open(store.workspace.rootURL)
                } label: {
                    Image(systemName: "arrow.up.forward.square")
                        .font(.system(size: 12))
                }
                .buttonStyle(.plain)
                .help(L10n.t("在 Finder 打开 ~/Documents/Noda"))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
        }
    }

    @ViewBuilder
    private func projectSection(_ group: BoardProjectGroup) -> some View {
        let expanded = isProjectExpanded(group)
        VStack(alignment: .leading, spacing: 2) {
            // Level 1: Project / Folder header
            HStack(spacing: 5) {
                Button {
                    withAnimation(.snappy(duration: 0.18)) {
                        if expanded {
                            collapsedProjectIDs.insert(group.id)
                        } else {
                            collapsedProjectIDs.remove(group.id)
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: expanded ? "chevron.down" : "chevron.right")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 12, height: 12)

                        Image(systemName: group.isExternal ? "folder.badge.gearshape" : "folder.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(group.isExternal ? Color.accentColor : Color.secondary)

                        Text(group.name)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)

                        Spacer(minLength: 4)

                        Text("\(group.boards.count)")
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundStyle(.tertiary)
                    }
                    .padding(.vertical, 4)
                    .padding(.horizontal, 6)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(group.subtitle ?? group.name)

                if let folderPath = group.folderPath {
                    Button {
                        store.createNewBoard(
                            title: L10n.f("画板 %d", store.boards.count + 1),
                            inFolder: folderPath
                        )
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 20, height: 20)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(L10n.t("在此文件夹新建画板"))
                }
            }
            .contextMenu {
                if let folderPath = group.folderPath {
                    Button(L10n.t("在此文件夹新建画板")) {
                        store.createNewBoard(
                            title: L10n.f("画板 %d", store.boards.count + 1),
                            inFolder: folderPath
                        )
                    }
                    if !folderPath.isEmpty {
                        Button(L10n.t("在 Finder 中显示")) {
                            let url = store.workspace.rootURL.appendingPathComponent(folderPath, isDirectory: true)
                            NSWorkspace.shared.activateFileViewerSelecting([url])
                        }
                    }
                } else if let firstBoard = group.boards.first {
                    Button(L10n.t("在 Finder 中显示")) {
                        NSWorkspace.shared.activateFileViewerSelecting([firstBoard.url.deletingLastPathComponent()])
                    }
                }
            }

            // Level 2: Boards inside project
            if expanded {
                ForEach(group.boards) { summary in
                    boardRow(summary)
                }
            }
        }
    }

    @ViewBuilder
    private func boardRow(_ summary: BoardSummary) -> some View {
        let isActive = store.currentFileURL?.standardizedFileURL == summary.url.standardizedFileURL
        let pages = summary.pages
        let hasPages = !pages.isEmpty
        let boardExpanded = hasPages && isBoardExpanded(summary, isActive: isActive)

        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Button {
                    withAnimation(.snappy(duration: 0.16)) {
                        toggleBoardExpansion(summary, isActive: isActive)
                    }
                } label: {
                    Image(systemName: boardExpanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 8.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 14, height: 20)
                        .opacity(hasPages ? 0.85 : 0.0)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!hasPages)

                Button {
                    store.openBoard(at: summary.url)
                } label: {
                    HStack(spacing: 7) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(isActive ? Color.accentColor.opacity(0.20) : Color.primary.opacity(0.06))
                                .frame(width: 24, height: 24)
                            Image(systemName: summary.renderStyle == .sketchy ? "scribble" : "square.on.square.dashed")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(isActive ? Color.accentColor : Color.secondary)
                        }

                        VStack(alignment: .leading, spacing: 1) {
                            HStack(spacing: 3) {
                                if summary.isPinned {
                                    Image(systemName: "pin.fill")
                                        .font(.system(size: 8.5))
                                        .foregroundStyle(Color.accentColor)
                                }
                                Text(summary.title)
                                    .font(.system(size: 12, weight: isActive ? .semibold : .medium))
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                            }
                            Text(L10n.f("%d页 · %d项", summary.pageCount, summary.elementCount))
                                .font(.system(size: 9.5))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.vertical, 4)
            .padding(.leading, 8)
            .padding(.trailing, 6)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(isActive ? Color.accentColor.opacity(0.12) : Color.clear)
            )
            .help(summary.isExternal ? summary.url.path : summary.title)
            .contextMenu {
                if isActive {
                    Button(L10n.t("新建分页")) {
                        store.addPage()
                    }
                    Divider()
                }
                Button(summary.isPinned ? L10n.t("取消置顶") : L10n.t("置顶画板")) {
                    store.togglePinBoard(summary)
                }
                if !summary.isExternal {
                    Button(L10n.t("创建副本")) {
                        store.duplicateBoard(summary)
                    }
                    Menu(L10n.t("移动到文件夹")) {
                        Button(L10n.t("根目录（未分组）")) {
                            store.moveBoard(summary, toFolder: "")
                        }
                        ForEach(allFlatFolders) { folder in
                            Button(folder.relativePath) {
                                store.moveBoard(summary, toFolder: folder.relativePath)
                            }
                        }
                    }
                }
                Button(L10n.t("在 Finder 中显示")) {
                    NSWorkspace.shared.activateFileViewerSelecting([summary.url])
                }
                Divider()
                if summary.isExternal {
                    Button(L10n.t("从列表移除")) {
                        store.removeExternalBoard(summary)
                    }
                } else {
                    Button(L10n.t("删除画板"), role: .destructive) {
                        store.deleteBoard(summary)
                    }
                }
            }

            // Level 3: Pages inside expanded board
            if boardExpanded {
                VStack(alignment: .leading, spacing: 1) {
                    ForEach(pages) { page in
                        let isPageActive = isActive && store.activePageID == page.id
                        Button {
                            if isActive {
                                store.selectPage(page.id)
                            } else {
                                store.openBoard(at: summary.url, pageID: page.id)
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: isPageActive ? "doc.text.fill" : "doc.text")
                                    .font(.system(size: 10))
                                    .foregroundStyle(isPageActive ? Color.accentColor : Color.secondary)
                                Text(page.name)
                                    .font(.system(size: 11.5, weight: isPageActive ? .semibold : .regular))
                                    .foregroundStyle(isPageActive ? Color.accentColor : Color.primary)
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                                Spacer(minLength: 4)
                                if page.elementCount > 0 {
                                    Text("\(page.elementCount)")
                                        .font(.system(size: 9.5, design: .monospaced))
                                        .foregroundStyle(.tertiary)
                                }
                            }
                            .padding(.vertical, 3.5)
                            .padding(.horizontal, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(isPageActive ? Color.accentColor.opacity(0.10) : Color.clear)
                            )
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            if isActive {
                                Button(L10n.t("复制当前页")) {
                                    store.selectPage(page.id)
                                    store.duplicateActivePage()
                                }
                                if pages.count > 1 {
                                    Divider()
                                    Button(L10n.t("删除此页"), role: .destructive) {
                                        store.deletePage(page.id)
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.leading, 26)
                .padding(.trailing, 4)
            }
        }
    }

    // MARK: - Tab 2: Architecture, Smart Cards & Preset Board Templates

    private var shapesTabContent: some View {
        let q = librarySearchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let filteredShapes = ShapeTemplate.library.filter { tpl in
            guard !q.isEmpty else { return true }
            return tpl.localizedName.lowercased().contains(q)
                || tpl.localizedCategory.lowercased().contains(q)
                || tpl.tags.contains { $0.lowercased().contains(q) }
        }
        let grouped = Dictionary(grouping: filteredShapes, by: \.category)
        let filteredBoards = BoardTemplate.library.filter { tpl in
            guard !q.isEmpty else { return true }
            return tpl.localizedName.lowercased().contains(q)
                || tpl.localizedSubtitle.lowercased().contains(q)
                || tpl.localizedCategory.lowercased().contains(q)
        }

        return VStack(spacing: 0) {
            Picker("", selection: $libraryMode) {
                Text(L10n.t("组件")).tag(0)
                Text(L10n.t("整板模板")).tag(1)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(.horizontal, 10)
            .padding(.top, 8)

            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField(L10n.t("过滤组件或模板…"), text: $librarySearchText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                if !librarySearchText.isEmpty {
                    Button { librarySearchText = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
            .padding(.horizontal, 10)
            .padding(.vertical, 8)

            ScrollView {
                if libraryMode == 0 {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(L10n.t("点击组件即可插入到画布中心"))
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 2)

                        ForEach(ShapeTemplate.categoryOrder, id: \.self) { category in
                            if let items = grouped[category], !items.isEmpty {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(L10n.t(category))
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundStyle(.secondary)

                                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 6) {
                                        ForEach(items) { tpl in
                                            Button {
                                                store.insertTemplate(tpl)
                                            } label: {
                                                VStack(spacing: 5) {
                                                    let sc = tpl.strokeColor.rgba
                                                    Image(systemName: tpl.iconName)
                                                        .font(.system(size: 15, weight: .medium))
                                                        .foregroundStyle(Color(red: sc.r, green: sc.g, blue: sc.b))
                                                        .frame(height: 20)
                                                    Text(tpl.localizedName)
                                                        .font(.system(size: 10.5, weight: .medium))
                                                        .lineLimit(1)
                                                        .minimumScaleFactor(0.75)
                                                }
                                                .frame(maxWidth: .infinity)
                                                .padding(.vertical, 8)
                                                .padding(.horizontal, 4)
                                                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                                        .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.8)
                                                )
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.bottom, 12)
                } else {
                    LazyVStack(spacing: 8) {
                        ForEach(filteredBoards) { tpl in
                            let c = tpl.accentColor.rgba
                            let accent = Color(red: c.r, green: c.g, blue: c.b)
                            VStack(alignment: .leading, spacing: 6) {
                                HStack(spacing: 8) {
                                    Image(systemName: tpl.iconName)
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(accent)
                                        .frame(width: 28, height: 28)
                                        .background(accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(tpl.localizedName)
                                            .font(.system(size: 12, weight: .semibold))
                                            .lineLimit(1)
                                        Text(tpl.localizedCategory)
                                            .font(.system(size: 10))
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer(minLength: 0)
                                }
                                Text(tpl.localizedSubtitle)
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                                HStack(spacing: 6) {
                                    Button {
                                        store.insertBoardTemplate(tpl, asNewBoard: false)
                                    } label: {
                                        Text(L10n.t("插入当前"))
                                            .font(.system(size: 10.5, weight: .medium))
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 4)
                                            .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 6))
                                    }
                                    .buttonStyle(.plain)

                                    Button {
                                        store.insertBoardTemplate(tpl, asNewBoard: true)
                                    } label: {
                                        Text(L10n.t("新建画板"))
                                            .font(.system(size: 10.5, weight: .semibold))
                                            .foregroundStyle(.white)
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 4)
                                            .background(accent, in: RoundedRectangle(cornerRadius: 6))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(9)
                            .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(accent.opacity(0.22), lineWidth: 0.9)
                            )
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.bottom, 12)
                }
            }
        }
    }

    // MARK: - Tab 3: Diagram Skills Quick Launcher

    private var skillsTabContent: some View {
        VStack(spacing: 0) {
            HStack {
                Text(L10n.f("已启用 %d 个 Skills", store.activeSkillIDs.count))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    store.isAISheetVisible = true
                } label: {
                    Label(L10n.t("管理 / 提示词"), systemImage: "slider.horizontal.3")
                        .font(.system(size: 11, weight: .medium))
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.accentColor)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            ScrollView {
                LazyVStack(spacing: 6) {
                    ForEach(store.skills) { skill in
                        let enabled = store.activeSkillIDs.contains(skill.id)
                        HStack(alignment: .top, spacing: 8) {
                            Button {
                                store.toggleSkill(skill.id)
                            } label: {
                                Image(systemName: enabled ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 14))
                                    .foregroundStyle(enabled ? Color.accentColor : Color.secondary)
                                    .padding(.top, 2)
                            }
                            .buttonStyle(.plain)

                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 4) {
                                    Image(systemName: skill.icon)
                                        .font(.system(size: 11))
                                        .foregroundStyle(enabled ? Color.accentColor : Color.secondary)
                                    Text(skill.localizedName)
                                        .font(.system(size: 12, weight: .semibold))
                                        .lineLimit(1)
                                }
                                Text(skill.localizedSummary)
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(8)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(enabled ? Color.accentColor.opacity(0.11) : Color.primary.opacity(0.04))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(enabled ? Color.accentColor.opacity(0.35) : Color.clear, lineWidth: 1)
                        )
                        .onTapGesture {
                            store.toggleSkill(skill.id)
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 10)
            }

            Divider().opacity(0.6)

            HStack(spacing: 8) {
                Button {
                    importSkillFromDisk()
                } label: {
                    Label(L10n.t("导入 SKILL.md"), systemImage: "square.and.arrow.down")
                        .font(.system(size: 11, weight: .medium))
                }
                .buttonStyle(.plain)

                Spacer()

                Button {
                    store.isAISheetVisible = true
                } label: {
                    Label(L10n.t("AI 工作室"), systemImage: "sparkles")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Color.accentColor)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
        }
    }

    private func importSkillFromDisk() {
        let panel = NSOpenPanel()
        panel.title = L10n.t("选择 SKILL.md 或 Markdown 技能文件")
        panel.allowedContentTypes = [.plainText, UTType(filenameExtension: "md") ?? .plainText]
        panel.allowsMultipleSelection = true
        if panel.runModal() == .OK {
            for url in panel.urls {
                store.importSkillFile(from: url)
            }
        }
    }
}
