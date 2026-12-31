import AppKit
import Foundation
import Observation

public enum CanvasTool: String, CaseIterable, Sendable, Identifiable {
    case select
    case hand
    case rectangle
    case roundedRectangle
    case ellipse
    case diamond
    case database
    case stickyNote
    case frame
    case mindMap
    case table
    case arrow
    case line
    case freehand
    case text

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .select: return L10n.t("选择")
        case .hand: return L10n.t("抓手平移")
        case .rectangle: return L10n.t("矩形")
        case .roundedRectangle: return L10n.t("圆角卡片")
        case .ellipse: return L10n.t("椭圆")
        case .diamond: return L10n.t("判断菱形")
        case .database: return L10n.t("数据库")
        case .stickyNote: return L10n.t("便签")
        case .frame: return L10n.t("分组框")
        case .mindMap: return L10n.t("思维导图")
        case .table: return L10n.t("表格")
        case .arrow: return L10n.t("箭头连线")
        case .line: return L10n.t("直线")
        case .freehand: return L10n.t("自由画笔")
        case .text: return L10n.t("文本")
        }
    }

    public var shortcutKey: String {
        switch self {
        case .select: return "V"
        case .hand: return "H"
        case .rectangle: return "R"
        case .roundedRectangle: return "U"
        case .ellipse: return "O"
        case .diamond: return "D"
        case .database: return "B"
        case .stickyNote: return "N"
        case .frame: return "F"
        case .mindMap: return "M"
        case .table: return "G"
        case .arrow: return "A"
        case .line: return "L"
        case .freehand: return "P"
        case .text: return "T"
        }
    }

    public var systemImage: String {
        switch self {
        case .select: return "cursorarrow"
        case .hand: return "hand.raised"
        case .rectangle: return "rectangle"
        case .roundedRectangle: return "rectangle.roundedtop"
        case .ellipse: return "circle"
        case .diamond: return "diamond"
        case .database: return "cylinder"
        case .stickyNote: return "note.text"
        case .frame: return "rectangle.dashed"
        case .mindMap: return "point.3.connected.trianglepath.dotted"
        case .table: return "tablecells"
        case .arrow: return "arrow.up.right"
        case .line: return "line.diagonal"
        case .freehand: return "scribble.variable"
        case .text: return "textformat"
        }
    }

    public var elementKind: ElementKind? {
        switch self {
        case .select, .hand: return nil
        case .rectangle: return .rectangle
        case .roundedRectangle: return .roundedRectangle
        case .ellipse: return .ellipse
        case .diamond: return .diamond
        case .database: return .database
        case .stickyNote: return .stickyNote
        case .frame: return .frame
        case .mindMap: return .mindMapNode
        case .table: return .table
        case .arrow: return .arrow
        case .line: return .line
        case .freehand: return .freehand
        case .text: return .text
        }
    }
}

public enum AlignmentAction: String, CaseIterable, Sendable {
    case left, centerHorizontal, right, top, centerVertical, bottom
}

public enum DistributeAxis: String, Sendable {
    case horizontal, vertical
}

public enum SidebarTab: String, CaseIterable, Sendable, Identifiable {
    case boards
    case shapes
    case skills

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .boards: return L10n.t("画板")
        case .shapes: return L10n.t("组件")
        case .skills: return "Skills"
        }
    }
}

@Observable
@MainActor
public final class BoardStore {
    public var document: BoardDocument
    public var currentFileURL: URL?
    public var activeTool: CanvasTool = .select
    public var selectedIDs: Set<UUID> = []
    public var editingElementID: UUID?
    /// One-shot trigger set by UI buttons (e.g. "编辑文字") so the AppKit canvas enters inline editing immediately.
    public var pendingInlineEditID: UUID?
    public var defaultFontSize: Double = 16.0
    public var defaultFontFamily: TextFontFamily = .auto
    public var defaultIsBold: Bool = false

    // Tool defaults for newly drawn shapes
    public var defaultStrokeColor: CanvasColor = .ink
    public var defaultFillColor: CanvasColor = .fillBlue
    public var defaultFillStyle: FillStyle = .hachure
    public var defaultStrokeWidth: Double = 2.0
    public var defaultStrokeStyle: StrokeStyleKind = .solid
    public var defaultRoughness: Double = 1.0
    public var defaultRouting: ConnectorRouting = .curved

    // Search state (in-board + cross-board incremental index)
    public var isSearchVisible: Bool = false
    public var searchQuery: String = "" {
        didSet { recomputeSearchMatches() }
    }
    public var searchCategoryFilter: SearchResultCategory = .all {
        didSet { recomputeSearchMatches() }
    }
    public var searchMatches: [UUID] = []
    public var activeSearchIndex: Int = 0
    public var searchHits: [SearchHit] = []
    public var crossBoardHits: [CrossBoardSearchHit] = []
    public private(set) var searchIndex = BoardSearchIndex()
    public var galleryFocusSearchToken: Int = 0

    // UI panels & AI / Skills state
    public var isGalleryVisible: Bool = false
    public var isCommandPaletteVisible: Bool = false
    public var isAISheetVisible: Bool = false
    public var isMermaidSheetVisible: Bool = false
    public var isInspectorVisible: Bool = false
    public var isSidebarVisible: Bool = true
    public var isPresentationMode: Bool = false
    public var showMinimap: Bool = true
    public var sidebarTab: SidebarTab = .boards
    public var aiSettings: AISettings = .default
    public var skills: [DiagramSkill] = []
    public var activeSkillIDs: Set<String> = ["builtin-cloud-arch"]
    public var aiHistory: [AIGenerationRecord] = []
    public var isRunningQuickAI: Bool = false
    public var statusMessage: String?

    // Local workspace, folders, external opened boards & skills
    public let workspace: WorkspaceManager
    public let skillLibrary: SkillLibrary
    public var boards: [BoardSummary] = []
    public var externalBoards: [BoardSummary] = []
    public var folders: [BoardFolder] = []
    /// Cached flattened folder list (derived in memory from `folders`, zero disk I/O in SwiftUI body).
    public private(set) var cachedFlatFolders: [BoardFolder] = []
    /// Cached unfiltered 3-level sidebar tree so 120Hz canvas pan/zoom/drag never re-evaluates sidebar views.
    public private(set) var cachedSidebarProjects: [BoardProjectGroup] = []
    /// Mirrored active page ID so sidebar highlight does not depend on observing `document`.
    public private(set) var activePageID: UUID = UUID()
    /// `nil` = 全部画板; `""` = 根目录未分组; `"A/B"` = 指定文件夹路径
    public var selectedFolderFilter: String? = nil
    public var showPinnedOnly: Bool = false

    private var trackedExternalURLs: [URL] = []
    private let shouldPersistExternalBoards: Bool
    private var autoSaveTask: Task<Void, Never>?
    public private(set) var hasUnsavedChanges: Bool = false

    // Internal clipboard for copy/paste elements
    private var clipboardElements: [CanvasElement] = []

    // Lightweight named Undo / Redo & Spatial Index
    private var history = HistoryManager(maxDepth: 100)
    public private(set) var spatialIndex = SpatialGridIndex()
    public private(set) var lastViewportSize: Size2D = Size2D(width: 1100, height: 720)
    public var canvasRevision: Int = 0

    public var canUndo: Bool { history.canUndo }
    public var canRedo: Bool { history.canRedo }
    public var undoActionName: String? { history.undoActionName }
    public var redoActionName: String? { history.redoActionName }

    public var selectedElements: [CanvasElement] {
        document.elements.filter { selectedIDs.contains($0.id) }
    }

    public var activeSkills: [DiagramSkill] {
        skills.filter { activeSkillIDs.contains($0.id) }
    }

    public var activeSearchElementID: UUID? {
        guard !searchMatches.isEmpty, searchMatches.indices.contains(activeSearchIndex) else { return nil }
        return searchMatches[activeSearchIndex]
    }

    public init(
        workspace: WorkspaceManager = WorkspaceManager(),
        skillLibrary: SkillLibrary = SkillLibrary(),
        loadInitialWorkspace: Bool = true
    ) {
        self.workspace = workspace
        self.skillLibrary = skillLibrary
        self.shouldPersistExternalBoards = loadInitialWorkspace
        self.document = BoardDocument.sampleWelcomeBoard()
        self.activePageID = self.document.activePageID
        loadPersistedAISettings()
        loadPersistedHistory()
        if loadInitialWorkspace {
            loadPersistedExternalBoards()
        }
        reloadSkills()
        if loadInitialWorkspace {
            refreshBoards()
            if let latest = boards.first, let loaded = try? workspace.load(from: latest.url) {
                self.document = loaded
                self.activePageID = loaded.activePageID
                self.currentFileURL = latest.url
                self.hasUnsavedChanges = false
                self.spatialIndex.rebuild(from: loaded.elements)
                self.rebuildSidebarProjectsCache()
            } else {
                saveCurrentBoard(silent: true)
            }
            rebuildSearchIndexAsync()
        } else {
            self.spatialIndex.rebuild(from: self.document.elements)
        }
    }

    public func togglePresentationMode() {
        isPresentationMode.toggle()
        if isPresentationMode {
            isSearchVisible = false
            isCommandPaletteVisible = false
            isGalleryVisible = false
            editingElementID = nil
        }
    }

    public func updateCanvasSize(_ size: Size2D) {
        guard size.width > 10 && size.height > 10 else { return }
        lastViewportSize = size
    }

    public var viewportCenterWorld: Point2D {
        document.viewport.worldPoint(from: Point2D(x: lastViewportSize.width / 2, y: lastViewportSize.height / 2))
    }

    // MARK: - Pages

    public func selectPage(_ pageID: UUID) {
        guard document.pages.contains(where: { $0.id == pageID }) else { return }
        document.activePageID = pageID
        activePageID = pageID
        selectedIDs.removeAll()
        editingElementID = nil
        spatialIndex.rebuild(from: document.elements)
        recomputeSearchMatches()
        canvasRevision &+= 1
    }

    public func addPage(name: String? = nil) {
        pushUndoSnapshot()
        let pageName = name ?? L10n.f("画布 %d", document.pages.count + 1)
        let page = BoardPage(name: pageName, viewport: ViewportState(offset: Point2D(x: 90, y: 40), zoom: 1.0))
        document.pages.append(page)
        document.activePageID = page.id
        activePageID = page.id
        selectedIDs.removeAll()
        bumpRevision()
        rebuildSidebarProjectsCache()
        saveCurrentBoard(silent: true)
        statusMessage = L10n.f("已新建分页「%@」", pageName)
    }

    public func renamePage(_ pageID: UUID, to newName: String) {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let idx = document.pages.firstIndex(where: { $0.id == pageID }) else { return }
        document.pages[idx].name = trimmed
        bumpRevision()
        rebuildSidebarProjectsCache()
        saveCurrentBoard(silent: true)
    }

    public func duplicateActivePage() {
        pushUndoSnapshot()
        let current = document.pages[document.activePageIndex]
        let copy = BoardPage(
            name: L10n.f("%@ 副本", current.name),
            elements: current.elements,
            viewport: current.viewport
        )
        document.pages.append(copy)
        document.activePageID = copy.id
        activePageID = copy.id
        bumpRevision()
        rebuildSidebarProjectsCache()
        saveCurrentBoard(silent: true)
    }

    public func deletePage(_ pageID: UUID) {
        guard document.pages.count > 1, let idx = document.pages.firstIndex(where: { $0.id == pageID }) else { return }
        pushUndoSnapshot()
        document.pages.remove(at: idx)
        if document.activePageID == pageID {
            document.activePageID = document.pages[max(0, idx - 1)].id
            activePageID = document.activePageID
        }
        selectedIDs.removeAll()
        bumpRevision()
        rebuildSidebarProjectsCache()
        saveCurrentBoard(silent: true)
    }

    // MARK: - History & Mutations

    public func pushUndoSnapshot(actionName: String = L10n.t("编辑")) {
        history.record(document, actionName: actionName)
    }

    public func undo() {
        guard let name = history.undo(current: &document) else { return }
        activePageID = document.activePageID
        selectedIDs = selectedIDs.filter { id in document.elements.contains { $0.id == id } }
        recomputeSearchMatches()
        bumpRevision()
        rebuildSidebarProjectsCache()
        scheduleAutoSave()
        statusMessage = L10n.f("已撤销：%@", name)
    }

    public func redo() {
        guard let name = history.redo(current: &document) else { return }
        activePageID = document.activePageID
        recomputeSearchMatches()
        bumpRevision()
        rebuildSidebarProjectsCache()
        scheduleAutoSave()
        statusMessage = L10n.f("已重做：%@", name)
    }

    public func bumpRevision() {
        document.updatedAt = Date()
        hasUnsavedChanges = true
        spatialIndex.rebuild(from: document.elements)
        canvasRevision &+= 1
    }

    /// Lightweight per-frame revision bump during 120Hz interactive drags/resizes/rotations.
    /// Defers `SpatialGridIndex` rebuild and disk persistence until `commitInteractiveDrag()`.
    public func bumpCanvasInteractive() {
        document.updatedAt = Date()
        hasUnsavedChanges = true
        canvasRevision &+= 1
    }

    /// Commits a completed interactive gesture: rebuilds the spatial index once and schedules a debounced background save.
    public func commitInteractiveDrag() {
        spatialIndex.rebuild(from: document.elements)
        if !searchQuery.isEmpty {
            recomputeSearchMatches()
        }
        scheduleAutoSave()
    }

    /// Updates the board title from UI text fields without rebuilding the spatial index or forcing canvas redraws.
    public func renameCurrentBoardTitle(_ newTitle: String) {
        guard document.title != newTitle else { return }
        document.title = newTitle
        document.updatedAt = Date()
        hasUnsavedChanges = true
        rebuildSidebarProjectsCache()
        scheduleAutoSave(delayMilliseconds: 450)
    }

    /// Schedules a debounced off-main-thread atomic save so high-frequency edits never stall 120Hz interaction.
    /// Explicit `saveCurrentBoard()`, board switching, and app termination always flush synchronously.
    public func scheduleAutoSave(delayMilliseconds: Int = 350) {
        hasUnsavedChanges = true
        let expectedRevision = canvasRevision
        let docSnapshot = document
        let targetURL = currentFileURL
        let ws = workspace

        autoSaveTask?.cancel()
        autoSaveTask = Task { [weak self] in
            do {
                try await Task.sleep(for: .milliseconds(delayMilliseconds))
            } catch {
                return
            }
            guard !Task.isCancelled else { return }

            let savedURL: URL
            do {
                savedURL = try await Task.detached(priority: .utility) {
                    try ws.save(docSnapshot, to: targetURL)
                }.value
            } catch {
                return
            }
            guard !Task.isCancelled, let self else { return }

            if self.currentFileURL == nil || self.currentFileURL?.standardizedFileURL == targetURL?.standardizedFileURL {
                self.currentFileURL = savedURL.standardizedFileURL
            }
            if self.canvasRevision == expectedRevision {
                self.hasUnsavedChanges = false
            }
            if !self.workspace.isInsideWorkspace(savedURL) {
                self.trackExternalBoard(at: savedURL)
            }
            self.upsertBoardSummaryInMemory(for: docSnapshot, at: savedURL)
            let folderRel = self.workspace.relativeFolderPath(forFile: savedURL)
            self.searchIndex.upsert(document: docSnapshot, url: savedURL, folderPath: folderRel)
            Task.detached(priority: .utility) {
                SpotlightIndexer.indexBoard(document: docSnapshot, url: savedURL, folderPath: folderRel)
            }
        }
    }

    @discardableResult
    public func applyAIPatch(batch: CanvasPatchBatch, refMap: [String: UUID]) -> PatchApplyReport {
        pushUndoSnapshot(actionName: batch.summary ?? L10n.t("AI 精准改图"))
        let report = CanvasAIProtocol.apply(batch: batch, to: &document, initialRefMap: refMap)
        if !report.createdIDs.isEmpty {
            selectedIDs = Set(report.createdIDs)
        } else if !report.updatedIDs.isEmpty {
            selectedIDs = Set(report.updatedIDs)
        }
        recomputeSearchMatches()
        bumpRevision()
        saveCurrentBoard(silent: true)
        statusMessage = L10n.f("✨ %@（%d 项变更）", report.summary, report.appliedCount)
        return report
    }

    public func copySemanticJSONSnapshot() {
        let json = CanvasAIProtocol.buildSnapshot(for: document).snapshot.toPrettyJSON()
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(json, forType: .string)
        statusMessage = L10n.t("已复制 AI 语义图 JSON（Token 优化格式）")
    }

    public func nextZIndex() -> Int {
        (document.elements.map(\.zIndex).max() ?? 0) + 1
    }

    public func selectElementExpandingGroup(_ id: UUID, additive: Bool) {
        var idsToSelect: Set<UUID> = [id]
        if let target = document.element(withID: id), let gid = target.groupID {
            for el in document.elements where el.groupID == gid {
                idsToSelect.insert(el.id)
            }
        }
        if additive {
            if idsToSelect.isSubset(of: selectedIDs) {
                selectedIDs.subtract(idsToSelect)
            } else {
                selectedIDs.formUnion(idsToSelect)
            }
        } else {
            selectedIDs = idsToSelect
        }
        canvasRevision &+= 1
    }

    public func addElement(_ element: CanvasElement, recordUndo: Bool = true, select: Bool = true) {
        if recordUndo { pushUndoSnapshot() }
        var item = element
        if item.zIndex == 0 {
            item.zIndex = nextZIndex()
        }
        document.elements.append(item)
        if select {
            selectedIDs = [item.id]
        }
        recomputeSearchMatches()
        bumpRevision()
    }

    public func addElements(_ newElements: [CanvasElement], replaceExisting: Bool = false) {
        guard !newElements.isEmpty else { return }
        pushUndoSnapshot()
        if replaceExisting {
            document.elements = newElements
        } else {
            document.elements.append(contentsOf: newElements)
        }
        selectedIDs = Set(newElements.map(\.id))
        recomputeSearchMatches()
        bumpRevision()
        zoomToFit(elements: newElements)
        saveCurrentBoard(silent: true)
    }

    public func insertTemplate(_ template: ShapeTemplate, at worldPoint: Point2D? = nil) {
        let center = worldPoint ?? viewportCenterWorld
        if template.kind == .mindMapNode {
            insertMindMap(at: center)
            return
        }
        if template.kind == .table {
            insertTable(at: center)
            return
        }
        let el = template.instantiate(at: center, renderStyle: document.renderStyle, zIndex: nextZIndex())
        addElement(el, recordUndo: true, select: true)
        saveCurrentBoard(silent: true)
        statusMessage = L10n.f("已插入「%@」", template.localizedName)
    }

    // MARK: - Collapsible Card, Code Block & Board Templates

    public func toggleElementCollapse(id: UUID) {
        guard let idx = document.elements.firstIndex(where: { $0.id == id && ($0.kind == .card || $0.kind == .codeBlock) }) else {
            return
        }
        pushUndoSnapshot(actionName: L10n.t("折叠/展开"))
        var el = document.elements[idx]
        let headerH = CanvasGeometryEngine.headerHeight(for: el.kind)
        if el.isCollapsed {
            el.isCollapsed = false
            let savedH: Double?
            switch el.metadata["expandedHeight"] {
            case .double(let d)?: savedH = d
            case .int(let i)?: savedH = Double(i)
            default: savedH = nil
            }
            if let savedH, savedH > headerH + 20 {
                el.frame.height = savedH
            } else {
                el.frame.height = el.kind == .codeBlock ? 180 : 150
            }
        } else {
            el.metadata["expandedHeight"] = .double(el.frame.height)
            el.isCollapsed = true
            el.frame.height = headerH
        }
        document.elements[idx] = el
        bumpRevision()
        scheduleAutoSave()
    }

    public func toggleCardChecklistItem(elementID: UUID, lineIndex: Int) {
        guard let idx = document.elements.firstIndex(where: { $0.id == elementID && $0.kind == .card }) else {
            return
        }
        var lines = document.elements[idx].text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        guard lines.indices.contains(lineIndex) else { return }
        let line = lines[lineIndex]
        if line.hasPrefix("- [ ] ") {
            lines[lineIndex] = "- [x] " + String(line.dropFirst(6))
        } else if line.hasPrefix("- [x] ") || line.hasPrefix("- [X] ") {
            lines[lineIndex] = "- [ ] " + String(line.dropFirst(6))
        } else {
            return
        }
        pushUndoSnapshot(actionName: L10n.t("切换清单状态"))
        document.elements[idx].text = lines.joined(separator: "\n")
        recomputeSearchMatches()
        bumpRevision()
        scheduleAutoSave()
    }

    public func appendCardChecklistItem(elementID: UUID) {
        guard let idx = document.elements.firstIndex(where: { $0.id == elementID && $0.kind == .card }) else {
            return
        }
        pushUndoSnapshot(actionName: L10n.t("添加清单项"))
        var el = document.elements[idx]
        if el.isCollapsed {
            el.isCollapsed = false
            let savedH: Double?
            switch el.metadata["expandedHeight"] {
            case .double(let d)?: savedH = d
            case .int(let i)?: savedH = Double(i)
            default: savedH = nil
            }
            if let savedH, savedH > 80 {
                el.frame.height = savedH
            } else {
                el.frame.height = 160
            }
        }
        let itemText = "- [ ] " + L10n.t("待办事项")
        if el.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            el.text = itemText
        } else {
            el.text += "\n" + itemText
        }
        let lineCount = el.text.split(separator: "\n", omittingEmptySubsequences: false).count
        let neededH = CanvasGeometryEngine.headerHeight(for: .card) + 22 + Double(lineCount) * max(el.fontSize * 1.55, 22)
        if el.frame.height < neededH {
            el.frame.height = neededH
        }
        document.elements[idx] = el
        recomputeSearchMatches()
        bumpRevision()
        scheduleAutoSave()
    }

    public func setCodeBlockLanguage(elementID: UUID, language: String) {
        guard let idx = document.elements.firstIndex(where: { $0.id == elementID && $0.kind == .codeBlock }) else {
            return
        }
        pushUndoSnapshot(actionName: L10n.t("切换代码语言"))
        document.elements[idx].codeLanguage = language
        recomputeSearchMatches()
        bumpRevision()
        scheduleAutoSave()
    }

    public func insertBoardTemplate(_ template: BoardTemplate, asNewBoard: Bool = false) {
        if asNewBoard {
            createNewBoard(title: template.localizedName, style: template.renderStyle)
            let created = template.instantiate(origin: Point2D(x: 60, y: 60), renderStyle: template.renderStyle, baseZIndex: 1)
            document.elements = created
            selectedIDs = []
            recomputeSearchMatches()
            bumpRevision()
            zoomToFit(elements: created)
            saveCurrentBoard(silent: true)
            statusMessage = L10n.f("已从模板创建「%@」", template.localizedName)
        } else {
            let origin: Point2D
            if let bounds = document.contentBounds {
                origin = Point2D(x: bounds.maxX + 90, y: bounds.minY)
            } else {
                origin = Point2D(x: viewportCenterWorld.x - 420, y: viewportCenterWorld.y - 240)
            }
            let created = template.instantiate(origin: origin, renderStyle: document.renderStyle, baseZIndex: nextZIndex())
            addElements(created, replaceExisting: false)
            statusMessage = L10n.f("已插入模板「%@」", template.localizedName)
        }
    }

    // MARK: - Mind Map Operations

    @discardableResult
    public func insertMindMap(
        at center: Point2D? = nil,
        rootTitle: String = L10n.t("核心主题"),
        branches: [String] = [L10n.t("核心目标"), L10n.t("技术方案"), L10n.t("落地计划")],
        layoutStyle: MindMapLayoutStyle = .balanced
    ) -> UUID? {
        let target = center ?? viewportCenterWorld
        let nodes = MindMapLayoutEngine.createStarterMindMap(
            at: target,
            rootTitle: rootTitle,
            branches: branches,
            layoutStyle: layoutStyle,
            renderStyle: document.renderStyle,
            baseZIndex: nextZIndex()
        )
        guard let root = nodes.first else { return nil }
        pushUndoSnapshot()
        document.elements.append(contentsOf: nodes)
        selectedIDs = [root.id]
        recomputeSearchMatches()
        bumpRevision()
        saveCurrentBoard(silent: true)
        statusMessage = L10n.t("已创建思维导图（按 Tab 添加子节点，⌘↩ 添加同级）")
        return root.id
    }

    @discardableResult
    public func addMindMapChild(to parentID: UUID, text: String = L10n.t("子主题")) -> UUID? {
        guard let parentIdx = document.elements.firstIndex(where: { $0.id == parentID && $0.kind == .mindMapNode }) else {
            return nil
        }
        pushUndoSnapshot()
        document.elements[parentIdx].isMindMapCollapsed = false
        let parent = document.elements[parentIdx]
        let rootID = MindMapLayoutEngine.rootID(for: parentID, in: document.elements)
        let newLevel = parent.mindMapLevel + 1

        let existingChildrenCount = document.elements.filter { $0.kind == .mindMapNode && $0.mindMapParentID == parentID }.count
        let colorPair: (stroke: CanvasColor, fill: CanvasColor)
        if parent.mindMapLevel == 0 {
            colorPair = MindMapLayoutEngine.branchPalette[existingChildrenCount % MindMapLayoutEngine.branchPalette.count]
        } else {
            colorPair = (parent.strokeColor, document.renderStyle == .architectural ? .fillWhite : parent.fillColor)
        }

        let child = CanvasElement(
            kind: .mindMapNode,
            frame: Rect2D(x: parent.frame.maxX + 70, y: parent.frame.minY, width: 130, height: 38),
            text: text,
            fontSize: newLevel == 1 ? 15 : 13.5,
            strokeColor: colorPair.stroke,
            fillColor: colorPair.fill,
            fillStyle: newLevel == 1 ? (document.renderStyle == .architectural ? .solid : .hachure) : .solid,
            strokeWidth: newLevel == 1 ? 2.0 : 1.6,
            roughness: document.renderStyle == .architectural ? 0 : 0.8,
            cornerRadius: newLevel == 1 ? 14 : 10,
            zIndex: nextZIndex(),
            tags: ["mindmap"],
            mindMapParentID: parentID,
            mindMapLevel: newLevel,
            mindMapLayout: parent.mindMapLayout ?? .balanced
        )
        document.elements.append(child)
        var els = document.elements
        MindMapLayoutEngine.layoutTree(rootID: rootID, in: &els)
        document.elements = els
        selectedIDs = [child.id]
        recomputeSearchMatches()
        bumpRevision()
        saveCurrentBoard(silent: true)
        return child.id
    }

    @discardableResult
    public func addMindMapSibling(of nodeID: UUID, text: String = L10n.t("同级主题")) -> UUID? {
        guard let node = document.element(withID: nodeID), node.kind == .mindMapNode else { return nil }
        if let parentID = node.mindMapParentID {
            return addMindMapChild(to: parentID, text: text)
        } else {
            // Root has no sibling -> add child instead
            return addMindMapChild(to: nodeID, text: text)
        }
    }

    public func toggleMindMapCollapse(nodeID: UUID) {
        guard let idx = document.elements.firstIndex(where: { $0.id == nodeID && $0.kind == .mindMapNode }) else { return }
        pushUndoSnapshot()
        document.elements[idx].isMindMapCollapsed.toggle()
        let rootID = MindMapLayoutEngine.rootID(for: nodeID, in: document.elements)
        var els = document.elements
        MindMapLayoutEngine.layoutTree(rootID: rootID, in: &els)
        document.elements = els
        bumpRevision()
        saveCurrentBoard(silent: true)
    }

    public func setMindMapLayout(_ style: MindMapLayoutStyle, for nodeID: UUID) {
        let rootID = MindMapLayoutEngine.rootID(for: nodeID, in: document.elements)
        guard let rootIdx = document.elements.firstIndex(where: { $0.id == rootID }) else { return }
        pushUndoSnapshot()
        document.elements[rootIdx].mindMapLayout = style
        var els = document.elements
        MindMapLayoutEngine.layoutTree(rootID: rootID, in: &els)
        document.elements = els
        bumpRevision()
        saveCurrentBoard(silent: true)
        statusMessage = L10n.f("思维导图已切换为「%@」", style.chineseName)
    }

    public func relayoutMindMap(containing nodeID: UUID) {
        guard document.element(withID: nodeID)?.kind == .mindMapNode else { return }
        let rootID = MindMapLayoutEngine.rootID(for: nodeID, in: document.elements)
        var els = document.elements
        MindMapLayoutEngine.layoutTree(rootID: rootID, in: &els)
        document.elements = els
        bumpRevision()
    }

    public func exportMindMapMarkdown(containing nodeID: UUID) {
        let rootID = MindMapLayoutEngine.rootID(for: nodeID, in: document.elements)
        let md = MindMapLayoutEngine.toMarkdownOutline(rootID: rootID, in: document.elements)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(md, forType: .string)
        statusMessage = L10n.t("已复制思维导图 Markdown 大纲")
    }

    // MARK: - Table Operations

    @discardableResult
    public func insertTable(at center: Point2D? = nil, data: TableData = TableData()) -> UUID {
        let target = center ?? viewportCenterWorld
        let width = max(340.0, min(720.0, Double(data.colCount) * 126.0))
        let height = max(140.0, min(520.0, Double(data.rowCount) * 44.0))
        let el = CanvasElement(
            kind: .table,
            frame: Rect2D(x: target.x - width / 2, y: target.y - height / 2, width: width, height: height),
            fontSize: 13.5,
            strokeColor: .ink,
            fillColor: .fillWhite,
            fillStyle: .solid,
            strokeWidth: 1.8,
            roughness: document.renderStyle == .architectural ? 0 : 0.75,
            cornerRadius: 10,
            zIndex: nextZIndex(),
            tags: ["table"],
            tableData: data
        )
        addElement(el, recordUndo: true, select: true)
        saveCurrentBoard(silent: true)
        statusMessage = L10n.t("已插入表格（双击单元格编辑，Tab 切换下一格）")
        return el.id
    }

    public func updateTableCell(elementID: UUID, row: Int, col: Int, value: String) {
        guard let idx = document.elements.firstIndex(where: { $0.id == elementID && $0.kind == .table }) else { return }
        var table = document.elements[idx].tableData ?? TableData()
        guard table.cell(row: row, col: col) != value else { return }
        pushUndoSnapshot()
        table.setCell(row: row, col: col, value: value)
        document.elements[idx].tableData = table
        recomputeSearchMatches()
        bumpRevision()
        saveCurrentBoard(silent: true)
    }

    public func addTableRow(elementID: UUID) {
        guard let idx = document.elements.firstIndex(where: { $0.id == elementID && $0.kind == .table }) else { return }
        pushUndoSnapshot()
        var table = document.elements[idx].tableData ?? TableData()
        let oldRows = max(table.rowCount, 1)
        let rowH = document.elements[idx].frame.height / Double(oldRows)
        table.addRow()
        document.elements[idx].tableData = table
        document.elements[idx].frame.height += max(rowH, 38)
        bumpRevision()
        saveCurrentBoard(silent: true)
    }

    public func removeTableRow(elementID: UUID) {
        guard let idx = document.elements.firstIndex(where: { $0.id == elementID && $0.kind == .table }) else { return }
        var table = document.elements[idx].tableData ?? TableData()
        guard table.rowCount > 1 else { return }
        pushUndoSnapshot()
        let rowH = document.elements[idx].frame.height / Double(table.rowCount)
        table.removeLastRow()
        document.elements[idx].tableData = table
        document.elements[idx].frame.height = max(72, document.elements[idx].frame.height - rowH)
        bumpRevision()
        saveCurrentBoard(silent: true)
    }

    public func addTableColumn(elementID: UUID) {
        guard let idx = document.elements.firstIndex(where: { $0.id == elementID && $0.kind == .table }) else { return }
        pushUndoSnapshot()
        var table = document.elements[idx].tableData ?? TableData()
        let oldCols = max(table.colCount, 1)
        let colW = document.elements[idx].frame.width / Double(oldCols)
        table.addColumn()
        document.elements[idx].tableData = table
        document.elements[idx].frame.width += max(colW, 110)
        bumpRevision()
        saveCurrentBoard(silent: true)
    }

    public func removeTableColumn(elementID: UUID) {
        guard let idx = document.elements.firstIndex(where: { $0.id == elementID && $0.kind == .table }) else { return }
        var table = document.elements[idx].tableData ?? TableData()
        guard table.colCount > 1 else { return }
        pushUndoSnapshot()
        let colW = document.elements[idx].frame.width / Double(table.colCount)
        table.removeLastColumn()
        document.elements[idx].tableData = table
        document.elements[idx].frame.width = max(160, document.elements[idx].frame.width - colW)
        bumpRevision()
        saveCurrentBoard(silent: true)
    }

    public func exportTableMarkdown(elementID: UUID) {
        guard let table = document.element(withID: elementID)?.tableData else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(table.toMarkdown(), forType: .string)
        statusMessage = L10n.t("已复制 Markdown 表格到剪贴板")
    }

    public func insertImage(data: Data, size: Size2D? = nil, at worldPoint: Point2D? = nil) {
        let center = worldPoint ?? viewportCenterWorld
        var finalSize = size ?? Size2D(width: 360, height: 240)
        var pxW: Int?
        var pxH: Int?
        if let nsImg = NSImage(data: data), nsImg.size.width > 0 {
            pxW = Int(nsImg.size.width)
            pxH = Int(nsImg.size.height)
            if size == nil {
                let maxSide = 440.0
                let scale = min(maxSide / Double(nsImg.size.width), maxSide / Double(nsImg.size.height), 1.0)
                finalSize = Size2D(width: Double(nsImg.size.width) * scale, height: Double(nsImg.size.height) * scale)
            }
        }
        let assetID = document.registerAsset(data: data, mimeType: "image/png", pixelWidth: pxW, pixelHeight: pxH)
        let el = CanvasElement(
            kind: .image,
            frame: Rect2D(
                x: center.x - finalSize.width / 2,
                y: center.y - finalSize.height / 2,
                width: finalSize.width,
                height: finalSize.height
            ),
            strokeColor: .slate,
            fillColor: .clear,
            strokeWidth: 1.0,
            roughness: 0,
            zIndex: nextZIndex(),
            tags: ["image"],
            assetID: assetID
        )
        addElement(el, recordUndo: true, select: true)
        saveCurrentBoard(silent: true)
        statusMessage = L10n.t("已插入图片（资产库已去重存储）")
    }

    public func updateElement(
        id: UUID,
        recordUndo: Bool = false,
        rebuildSpatialIndex: Bool = true,
        _ mutate: (inout CanvasElement) -> Void
    ) {
        guard let idx = document.elements.firstIndex(where: { $0.id == id }) else { return }
        if recordUndo { pushUndoSnapshot() }
        var copy = document.elements[idx]
        mutate(&copy)
        document.elements[idx] = copy
        if rebuildSpatialIndex {
            recomputeSearchMatches()
            bumpRevision()
        } else {
            bumpCanvasInteractive()
        }
    }

    public func updateSelectedElements(recordUndo: Bool = true, _ mutate: (inout CanvasElement) -> Void) {
        guard !selectedIDs.isEmpty else { return }
        if recordUndo { pushUndoSnapshot() }
        let targetIndices = document.elements.indices.filter { selectedIDs.contains(document.elements[$0].id) }
        for idx in targetIndices {
            var copy = document.elements[idx]
            mutate(&copy)
            document.elements[idx] = copy
        }
        recomputeSearchMatches()
        bumpRevision()
    }

    public func requestInlineEdit(for elementID: UUID) {
        selectedIDs = [elementID]
        pendingInlineEditID = elementID
        canvasRevision &+= 1
    }

    public func adjustSelectedFontSize(by delta: Double) {
        guard !selectedIDs.isEmpty else {
            defaultFontSize = max(10, min(72, defaultFontSize + delta))
            return
        }
        updateSelectedElements(recordUndo: true) { el in
            el.fontSize = max(10, min(72, el.fontSize + delta))
        }
        if let first = selectedElements.first {
            defaultFontSize = first.fontSize
            if first.kind == .mindMapNode {
                relayoutMindMap(containing: first.id)
            }
        }
        saveCurrentBoard(silent: true)
    }

    public func setSelectedFontSize(_ size: Double) {
        let clamped = max(10, min(72, size))
        defaultFontSize = clamped
        guard !selectedIDs.isEmpty else { return }
        updateSelectedElements(recordUndo: true) { el in
            el.fontSize = clamped
        }
        if let first = selectedElements.first, first.kind == .mindMapNode {
            relayoutMindMap(containing: first.id)
        }
        saveCurrentBoard(silent: true)
    }

    public func toggleSelectedBold() {
        guard !selectedIDs.isEmpty else {
            defaultIsBold.toggle()
            return
        }
        let nextBold = !(selectedElements.first?.isBold ?? false)
        defaultIsBold = nextBold
        updateSelectedElements(recordUndo: true) { el in
            el.isBold = nextBold
        }
        saveCurrentBoard(silent: true)
    }

    public func insertTextBox(at worldPoint: Point2D? = nil) {
        let center = worldPoint ?? viewportCenterWorld
        let el = CanvasElement(
            kind: .text,
            frame: Rect2D(x: center.x - 110, y: center.y - 22, width: 220, height: 44),
            text: "",
            fontSize: max(defaultFontSize, 18),
            isBold: defaultIsBold,
            fontFamily: defaultFontFamily,
            textAlignment: .left,
            strokeColor: defaultStrokeColor,
            fillColor: .clear,
            zIndex: nextZIndex()
        )
        addElement(el, recordUndo: true, select: true)
        activeTool = .select
        requestInlineEdit(for: el.id)
    }

    public func deleteSelectedElements() {
        guard !selectedIDs.isEmpty else { return }
        pushUndoSnapshot()
        var removing = selectedIDs
        var affectedMindMapRoots = Set<UUID>()
        for id in selectedIDs {
            if let el = document.element(withID: id), el.kind == .mindMapNode {
                let root = MindMapLayoutEngine.rootID(for: id, in: document.elements)
                if !removing.contains(root) { affectedMindMapRoots.insert(root) }
                removing.formUnion(MindMapLayoutEngine.descendantIDs(of: id, in: document.elements, includeSelf: true))
            }
        }
        document.elements.removeAll { removing.contains($0.id) }
        for idx in document.elements.indices {
            if let sb = document.elements[idx].startBinding, removing.contains(sb.elementID) {
                document.elements[idx].startBinding = nil
            }
            if let eb = document.elements[idx].endBinding, removing.contains(eb.elementID) {
                document.elements[idx].endBinding = nil
            }
        }
        for root in affectedMindMapRoots {
            var els = document.elements
            MindMapLayoutEngine.layoutTree(rootID: root, in: &els)
            document.elements = els
        }
        selectedIDs.removeAll()
        editingElementID = nil
        recomputeSearchMatches()
        bumpRevision()
        saveCurrentBoard(silent: true)
    }

    // MARK: - Copy / Paste / Duplicate / Group / Lock

    public func copySelectedElements() {
        let targets = selectedElements
        guard !targets.isEmpty else { return }
        clipboardElements = targets
        if let data = try? JSONEncoder().encode(targets), let str = String(data: data, encoding: .utf8) {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(str, forType: NSPasteboard.PasteboardType("app.noda.elements"))
        }
        statusMessage = L10n.f("已复制 %d 个元素", targets.count)
    }

    public func pasteFromClipboard(at worldPoint: Point2D? = nil) {
        let pb = NSPasteboard.general

        // 1. Check Noda elements on pasteboard or internal clipboard
        if let raw = pb.string(forType: NSPasteboard.PasteboardType("app.noda.elements")),
           let data = raw.data(using: .utf8),
           let decoded = try? JSONDecoder().decode([CanvasElement].self, from: data),
           !decoded.isEmpty {
            pasteClonedElements(decoded, offset: 30)
            return
        }

        // 2. Check PNG / TIFF / Image on system clipboard (screenshots!)
        if let pngData = pb.data(forType: .png) {
            insertImage(data: pngData, at: worldPoint)
            return
        }
        if let tiffData = pb.data(forType: .tiff),
           let rep = NSBitmapImageRep(data: tiffData),
           let pngData = rep.representation(using: .png, properties: [:]) {
            insertImage(data: pngData, at: worldPoint)
            return
        }

        // 3. Check plain text, Markdown table, Mind Map outline, or Mermaid snippet on clipboard
        if let text = pb.string(forType: .string)?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty {
            if let mdTable = TableData.fromMarkdown(text) {
                insertTable(at: worldPoint, data: mdTable)
                statusMessage = L10n.f("已从剪贴板解析 Markdown 表格 (%d×%d)", mdTable.rowCount, mdTable.colCount)
                return
            }
            if text.lowercased().hasPrefix("flowchart ") || text.lowercased().hasPrefix("graph ") || text.lowercased().hasPrefix("mindmap") || text.contains("```mermaid") {
                let els = MermaidEngine.generateElements(
                    from: text,
                    origin: worldPoint ?? viewportCenterWorld,
                    baseZIndex: nextZIndex(),
                    renderStyle: document.renderStyle
                )
                if !els.isEmpty {
                    addElements(els, replaceExisting: false)
                    statusMessage = L10n.f("已从剪贴板生成 %d 个元素", els.count)
                    return
                }
            }
            if !clipboardElements.isEmpty {
                pasteClonedElements(clipboardElements, offset: 30)
                return
            }
            let center = worldPoint ?? viewportCenterWorld
            let note = CanvasElement(
                kind: .stickyNote,
                frame: Rect2D(x: center.x - 100, y: center.y - 60, width: 220, height: 120),
                text: text,
                fontSize: 14,
                strokeColor: .amber,
                fillColor: .fillYellow,
                fillStyle: .solid,
                zIndex: nextZIndex()
            )
            addElement(note)
            return
        }

        if !clipboardElements.isEmpty {
            pasteClonedElements(clipboardElements, offset: 30)
        }
    }

    public func copyCanvasAsPNG() {
        guard let data = CanvasRenderer.renderPNGData(for: document, scale: 2.0, systemDarkMode: false) else {
            statusMessage = L10n.t("导出图片失败")
            return
        }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setData(data, forType: .png)
        statusMessage = L10n.t("已复制 2× 高清 PNG 到剪贴板")
    }

    public func duplicateSelectedElements() {
        let targets = selectedElements
        guard !targets.isEmpty else { return }
        pasteClonedElements(targets, offset: 28)
    }

    /// Used by Option+Drag to clone elements at zero offset right before dragging them.
    public func duplicateSelectedElementsInPlace() {
        let targets = selectedElements
        guard !targets.isEmpty else { return }
        pasteClonedElements(targets, offset: 0)
    }

    private func pasteClonedElements(_ targets: [CanvasElement], offset: Double) {
        pushUndoSnapshot()
        var idMap: [UUID: UUID] = [:]
        var groupMap: [UUID: UUID] = [:]
        for item in targets {
            idMap[item.id] = UUID()
            for g in item.groupIDs where groupMap[g] == nil {
                groupMap[g] = UUID()
            }
        }

        var z = nextZIndex()
        var clones: [CanvasElement] = []
        for var item in targets {
            item.id = idMap[item.id] ?? UUID()
            item.seed = UInt64.random(in: 1...UInt64.max)
            item.zIndex = z
            item.isLocked = false
            item.groupIDs = item.groupIDs.compactMap { groupMap[$0] }
            if let pid = item.parentID {
                item.parentID = idMap[pid]
            }
            z += 1
            item.translate(dx: offset, dy: offset)
            if let sb = item.startBinding, let mapped = idMap[sb.elementID] {
                item.startBinding = ElementBinding(elementID: mapped, anchor: sb.anchor)
            } else {
                item.startBinding = nil
            }
            if let eb = item.endBinding, let mapped = idMap[eb.elementID] {
                item.endBinding = ElementBinding(elementID: mapped, anchor: eb.anchor)
            } else {
                item.endBinding = nil
            }
            clones.append(item)
        }
        document.elements.append(contentsOf: clones)
        selectedIDs = Set(clones.map(\.id))
        bumpRevision()
        saveCurrentBoard(silent: true)
    }

    public func groupSelectedElements() {
        guard selectedIDs.count >= 2 else { return }
        let gid = UUID()
        updateSelectedElements(recordUndo: true) { $0.groupIDs.append(gid) }
        statusMessage = L10n.f("已组合 %d 个元素", selectedIDs.count)
    }

    public func ungroupSelectedElements() {
        guard !selectedIDs.isEmpty else { return }
        updateSelectedElements(recordUndo: true) {
            if !$0.groupIDs.isEmpty {
                $0.groupIDs.removeLast()
            }
        }
        statusMessage = L10n.t("已取消组合")
    }

    public func toggleLockSelectedElements() {
        guard !selectedIDs.isEmpty else { return }
        let shouldLock = selectedElements.contains { !$0.isLocked }
        updateSelectedElements(recordUndo: true) { $0.isLocked = shouldLock }
        statusMessage = shouldLock ? L10n.t("已锁定选中元素") : L10n.t("已解锁选中元素")
    }

    public func selectAll() {
        selectedIDs = Set(document.elements.map(\.id))
        bumpRevision()
    }

    public func bringSelectedToFront() {
        guard !selectedIDs.isEmpty else { return }
        pushUndoSnapshot()
        var z = nextZIndex()
        for idx in document.elements.indices where selectedIDs.contains(document.elements[idx].id) {
            document.elements[idx].zIndex = z
            z += 1
        }
        bumpRevision()
    }

    public func sendSelectedToBack() {
        guard !selectedIDs.isEmpty else { return }
        pushUndoSnapshot()
        var z = (document.elements.map(\.zIndex).min() ?? 0) - selectedIDs.count - 1
        for idx in document.elements.indices where selectedIDs.contains(document.elements[idx].id) {
            document.elements[idx].zIndex = z
            z += 1
        }
        bumpRevision()
    }

    public func alignSelected(_ action: AlignmentAction) {
        let targets = selectedElements.filter { !$0.kind.isConnector }
        guard targets.count >= 2 else { return }
        let boxes = targets.map(\.boundingBox)
        guard let first = boxes.first else { return }
        let union = boxes.dropFirst().reduce(first) { $0.union($1) }

        pushUndoSnapshot()
        for idx in document.elements.indices where selectedIDs.contains(document.elements[idx].id) && !document.elements[idx].kind.isConnector {
            let box = document.elements[idx].boundingBox
            switch action {
            case .left: document.elements[idx].translate(dx: union.minX - box.minX, dy: 0)
            case .centerHorizontal: document.elements[idx].translate(dx: union.midX - box.midX, dy: 0)
            case .right: document.elements[idx].translate(dx: union.maxX - box.maxX, dy: 0)
            case .top: document.elements[idx].translate(dx: 0, dy: union.minY - box.minY)
            case .centerVertical: document.elements[idx].translate(dx: 0, dy: union.midY - box.midY)
            case .bottom: document.elements[idx].translate(dx: 0, dy: union.maxY - box.maxY)
            }
        }
        bumpRevision()
    }

    public func distributeSelected(_ axis: DistributeAxis) {
        let targets = selectedElements.filter { !$0.kind.isConnector }
        guard targets.count >= 3 else { return }
        pushUndoSnapshot()

        if axis == .horizontal {
            let sorted = targets.sorted { $0.frame.midX < $1.frame.midX }
            guard let first = sorted.first, let last = sorted.last else { return }
            let span = last.frame.midX - first.frame.midX
            let step = span / Double(sorted.count - 1)
            for (i, item) in sorted.enumerated() {
                let targetMidX = first.frame.midX + Double(i) * step
                if let idx = document.elements.firstIndex(where: { $0.id == item.id }) {
                    document.elements[idx].translate(dx: targetMidX - item.frame.midX, dy: 0)
                }
            }
        } else {
            let sorted = targets.sorted { $0.frame.midY < $1.frame.midY }
            guard let first = sorted.first, let last = sorted.last else { return }
            let span = last.frame.midY - first.frame.midY
            let step = span / Double(sorted.count - 1)
            for (i, item) in sorted.enumerated() {
                let targetMidY = first.frame.midY + Double(i) * step
                if let idx = document.elements.firstIndex(where: { $0.id == item.id }) {
                    document.elements[idx].translate(dx: 0, dy: targetMidY - item.frame.midY)
                }
            }
        }
        bumpRevision()
    }

    public func autoLayoutCurrentPage() {
        let mermaid = MermaidEngine.export(document: document)
        let laidOut = MermaidEngine.generateElements(
            from: mermaid,
            origin: Point2D(x: 80, y: 80),
            baseZIndex: 1,
            renderStyle: document.renderStyle
        )
        guard !laidOut.isEmpty else { return }
        addElements(laidOut, replaceExisting: true)
        statusMessage = L10n.t("已自动整齐重排当前画布")
    }

    public func setRenderStyle(_ style: RenderStyle) {
        guard document.renderStyle != style else { return }
        pushUndoSnapshot()
        document.renderStyle = style
        for idx in document.elements.indices {
            if style == .architectural {
                document.elements[idx].roughness = 0.0
                if document.elements[idx].kind.isConnector && document.elements[idx].routing == .curved {
                    document.elements[idx].routing = .orthogonal
                }
            } else {
                document.elements[idx].roughness = 1.0
                if document.elements[idx].kind.isConnector && document.elements[idx].routing == .orthogonal {
                    document.elements[idx].routing = .curved
                }
            }
        }
        defaultRoughness = style == .architectural ? 0.0 : 1.0
        defaultRouting = style == .architectural ? .orthogonal : .curved
        bumpRevision()
        rebuildSidebarProjectsCache()
        statusMessage = L10n.f("已切换为%@", style.chineseName)
    }

    public func setThemePreset(_ preset: CanvasThemePreset) {
        document.themePreset = preset
        if preset == .blueprint {
            document.background = .grid
            document.gridOpacity = 0.22
        } else if preset == .paper && document.background == .plain {
            document.background = .dots
        }
        bumpRevision()
        saveCurrentBoard(silent: true)
    }

    // MARK: - Skills & Quick AI Canvas Workflows

    public func reloadSkills() {
        skills = skillLibrary.loadAllSkills()
    }

    public func toggleSkill(_ id: String) {
        if activeSkillIDs.contains(id) {
            activeSkillIDs.remove(id)
        } else {
            activeSkillIDs.insert(id)
        }
    }

    public func saveCustomSkill(_ skill: DiagramSkill) {
        do {
            _ = try skillLibrary.saveSkill(skill)
            reloadSkills()
            activeSkillIDs.insert(skill.id)
            statusMessage = L10n.f("已保存 Skill「%@」", skill.localizedName)
        } catch {
            statusMessage = L10n.f("保存 Skill 失败：%@", error.localizedDescription)
        }
    }

    public func deleteCustomSkill(_ skill: DiagramSkill) {
        do {
            try skillLibrary.deleteSkill(skill)
            activeSkillIDs.remove(skill.id)
            reloadSkills()
            statusMessage = L10n.f("已删除 Skill「%@」", skill.localizedName)
        } catch {
            statusMessage = L10n.f("删除失败：%@", error.localizedDescription)
        }
    }

    public func importSkillFile(from url: URL) {
        do {
            let imported = try skillLibrary.importSkillFile(from: url)
            reloadSkills()
            activeSkillIDs.insert(imported.id)
            statusMessage = L10n.f("已导入 Skill「%@」", imported.localizedName)
        } catch {
            statusMessage = L10n.f("导入 Skill 失败：%@", error.localizedDescription)
        }
    }

    public func recordAIHistory(prompt: String, provider: String, mermaid: String) {
        let entry = AIGenerationRecord(
            prompt: prompt,
            skillNames: activeSkills.map(\.name),
            provider: provider,
            mermaidCode: mermaid
        )
        aiHistory.insert(entry, at: 0)
        if aiHistory.count > 25 { aiHistory = Array(aiHistory.prefix(25)) }
        persistHistory()
    }

    public func aiExplainBoardToStickyNote() {
        guard !isRunningQuickAI else { return }
        isRunningQuickAI = true
        statusMessage = L10n.t("AI 正在总结当前画布…")
        let mermaid = MermaidEngine.export(document: document)
        let settings = aiSettings

        Task {
            defer { isRunningQuickAI = false }
            do {
                let summary = try await AIDiagramService.explainDiagram(mermaid: mermaid, settings: settings)
                let origin: Point2D
                if let b = document.contentBounds {
                    origin = Point2D(x: b.maxX + 60, y: b.minY)
                } else {
                    origin = viewportCenterWorld
                }
                let note = CanvasElement(
                    kind: .stickyNote,
                    frame: Rect2D(x: origin.x, y: origin.y, width: 280, height: 190),
                    text: L10n.f("AI 图表总结\n%@", summary),
                    fontSize: 13,
                    strokeColor: .purple,
                    fillColor: .fillPurple,
                    fillStyle: .solid,
                    zIndex: nextZIndex(),
                    tags: ["ai-summary"]
                )
                addElement(note)
                centerOn(elementID: note.id)
                saveCurrentBoard(silent: true)
                statusMessage = L10n.t("已生成 AI 总结便签")
            } catch {
                statusMessage = L10n.f("AI 总结失败：%@", error.localizedDescription)
            }
        }
    }

    public func aiExpandSelectedNode() {
        guard !isRunningQuickAI, let target = selectedElements.first, !target.text.isEmpty else {
            statusMessage = L10n.t("请先选中一个带文字的节点")
            return
        }
        isRunningQuickAI = true
        statusMessage = L10n.f("AI 正在拆解「%@」…", target.text.replacingOccurrences(of: "\n", with: " "))
        let mermaid = MermaidEngine.export(document: document)
        let skillsToUse = activeSkills
        let settings = aiSettings

        Task {
            defer { isRunningQuickAI = false }
            do {
                let result = try await AIDiagramService.expandNode(
                    nodeLabel: target.text,
                    contextMermaid: mermaid,
                    activeSkills: skillsToUse,
                    settings: settings
                )
                let origin = Point2D(x: target.boundingBox.maxX + 110, y: target.boundingBox.minY)
                let newEls = MermaidEngine.generateElements(
                    from: result.mermaidCode,
                    origin: origin,
                    baseZIndex: nextZIndex(),
                    renderStyle: document.renderStyle
                )
                if !newEls.isEmpty {
                    addElements(newEls, replaceExisting: false)
                    recordAIHistory(prompt: L10n.f("扩写节点：%@", target.text), provider: result.providerUsed, mermaid: result.mermaidCode)
                    statusMessage = L10n.f("已拆解并插入 %d 个子节点", newEls.count)
                }
            } catch {
                statusMessage = L10n.f("AI 拆解失败：%@", error.localizedDescription)
            }
        }
    }

    // MARK: - Viewport Controls

    public func zoom(by factor: Double, around screenPoint: Point2D? = nil) {
        let center = screenPoint ?? Point2D(x: lastViewportSize.width / 2, y: lastViewportSize.height / 2)
        let worldBefore = document.viewport.worldPoint(from: center)
        let newZoom = max(0.15, min(document.viewport.zoom * factor, 6.0))
        document.viewport.zoom = newZoom
        document.viewport.offset = Point2D(
            x: center.x - worldBefore.x * newZoom,
            y: center.y - worldBefore.y * newZoom
        )
        canvasRevision &+= 1
    }

    public func resetZoom() {
        document.viewport = ViewportState(offset: Point2D(x: 90, y: 40), zoom: 1.0)
        canvasRevision &+= 1
    }

    public func pan(dx: Double, dy: Double) {
        document.viewport.offset.x += dx
        document.viewport.offset.y += dy
        canvasRevision &+= 1
    }

    public func centerOn(worldPoint: Point2D) {
        let zoom = document.viewport.zoom
        document.viewport.offset = Point2D(
            x: lastViewportSize.width / 2 - worldPoint.x * zoom,
            y: lastViewportSize.height / 2 - worldPoint.y * zoom
        )
        canvasRevision &+= 1
    }

    public func centerOn(elementID: UUID) {
        guard let el = document.element(withID: elementID) else { return }
        let box = el.boundingBox
        let targetZoom = max(document.viewport.zoom, 0.9)
        document.viewport.zoom = targetZoom
        document.viewport.offset = Point2D(
            x: lastViewportSize.width / 2 - box.midX * targetZoom,
            y: lastViewportSize.height / 2 - box.midY * targetZoom
        )
        selectedIDs = [elementID]
        canvasRevision &+= 1
    }

    public func zoomToFit(elements subset: [CanvasElement]? = nil) {
        let list = subset ?? document.elements
        guard let first = list.first else {
            resetZoom()
            return
        }
        let bounds = list.dropFirst().reduce(first.boundingBox) { $0.union($1.boundingBox) }
        let pad = 110.0
        let availW = max(lastViewportSize.width - pad * 2, 240)
        let availH = max(lastViewportSize.height - pad * 2, 240)
        let zoomX = availW / max(bounds.width, 60)
        let zoomY = availH / max(bounds.height, 60)
        let targetZoom = max(0.2, min(min(zoomX, zoomY), 1.35))
        document.viewport.zoom = targetZoom
        document.viewport.offset = Point2D(
            x: lastViewportSize.width / 2 - bounds.midX * targetZoom,
            y: lastViewportSize.height / 2 - bounds.midY * targetZoom
        )
        canvasRevision &+= 1
    }

    // MARK: - Search (Incremental In-Memory Index + Pinyin + Ranking + Gallery)

    public func rebuildSearchIndexAsync() {
        let ws = workspace
        Task.detached(priority: .utility) {
            let built = BoardSearchIndex.build(from: ws)
            await MainActor.run { [weak self] in
                guard let self else { return }
                self.searchIndex = built
                if let url = self.currentFileURL {
                    self.searchIndex.upsert(
                        document: self.document,
                        url: url,
                        folderPath: self.workspace.relativeFolderPath(forFile: url)
                    )
                }
                if !self.searchQuery.isEmpty {
                    self.recomputeSearchMatches()
                }
            }
        }
    }

    public func gallerySearchMatches(for query: String) -> [URL: SearchHit] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [:] }
        if let url = currentFileURL {
            searchIndex.upsert(
                document: document,
                url: url,
                folderPath: workspace.relativeFolderPath(forFile: url)
            )
        }
        return searchIndex.bestHitPerBoard(for: trimmed)
    }

    public func recomputeSearchMatches() {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else {
            if !searchMatches.isEmpty || !searchHits.isEmpty || !crossBoardHits.isEmpty || activeSearchIndex != 0 {
                searchMatches = []
                searchHits = []
                crossBoardHits = []
                activeSearchIndex = 0
                canvasRevision &+= 1
            }
            return
        }

        // Keep active board live in index (even for unsaved in-memory edits!)
        let activeURL = currentFileURL ?? workspace.defaultURL(for: document)
        let activeFolder = currentFileURL.map { workspace.relativeFolderPath(forFile: $0) } ?? ""
        searchIndex.upsert(document: document, url: activeURL, folderPath: activeFolder)

        // 1. Ranked matches in current active page (zero disk I/O!)
        let pageHits = searchIndex.search(
            query: q,
            category: searchCategoryFilter,
            onlyBoardURL: activeURL,
            onlyPageID: document.activePageID,
            limit: 200
        )
        searchMatches = pageHits.compactMap(\.elementID)

        if activeSearchIndex >= searchMatches.count {
            activeSearchIndex = 0
        }

        // 2. Ranked matches across ALL local boards in memory (< 2ms!)
        let globalHits = searchIndex.search(query: q, category: searchCategoryFilter, limit: 40)
        searchHits = globalHits
        crossBoardHits = globalHits.map { h in
            CrossBoardSearchHit(
                boardTitle: h.boardTitle,
                boardURL: h.boardURL,
                pageID: h.pageID,
                pageName: h.pageName,
                elementID: h.elementID,
                snippet: h.snippet,
                elementKind: h.elementKind
            )
        }
        canvasRevision &+= 1
    }

    public func focusNextSearchMatch() {
        guard !searchMatches.isEmpty else { return }
        activeSearchIndex = (activeSearchIndex + 1) % searchMatches.count
        centerOn(elementID: searchMatches[activeSearchIndex])
    }

    public func focusPreviousSearchMatch() {
        guard !searchMatches.isEmpty else { return }
        activeSearchIndex = (activeSearchIndex - 1 + searchMatches.count) % searchMatches.count
        centerOn(elementID: searchMatches[activeSearchIndex])
    }

    // MARK: - Workspace, Folders & File Persistence

    private static func flattenFolders(_ roots: [BoardFolder]) -> [BoardFolder] {
        var result: [BoardFolder] = []
        for folder in roots {
            result.append(folder)
            result.append(contentsOf: flattenFolders(folder.children))
        }
        return result
    }

    private func rebuildSidebarProjectsCache() {
        cachedSidebarProjects = sidebarProjectGroups(filter: "")
    }

    private func upsertBoardSummaryInMemory(for doc: BoardDocument, at url: URL) {
        let stdURL = url.standardizedFileURL
        let summary = workspace.makeSummary(for: doc, at: stdURL)
        if workspace.isInsideWorkspace(stdURL) {
            if let idx = boards.firstIndex(where: { $0.url.standardizedFileURL == stdURL }) {
                boards[idx] = summary
            } else {
                boards.append(summary)
            }
            boards.sort { a, b in
                if a.isPinned != b.isPinned { return a.isPinned && !b.isPinned }
                return a.updatedAt > b.updatedAt
            }
        } else {
            if let idx = externalBoards.firstIndex(where: { $0.url.standardizedFileURL == stdURL }) {
                externalBoards[idx] = summary
            } else {
                externalBoards.append(summary)
            }
        }
        rebuildSidebarProjectsCache()
    }

    public func refreshBoards() {
        boards = workspace.listBoards()
        folders = workspace.listFolders()
        cachedFlatFolders = Self.flattenFolders(folders)
        refreshExternalBoards()
        rebuildSidebarProjectsCache()
    }

    public func trackExternalBoard(at url: URL) {
        let stdURL = url.standardizedFileURL
        guard stdURL.pathExtension.lowercased() == BoardDocument.fileExtension,
              !workspace.isInsideWorkspace(stdURL) else {
            return
        }
        if !trackedExternalURLs.contains(where: { $0.standardizedFileURL == stdURL }) {
            trackedExternalURLs.append(stdURL)
            persistExternalBoards()
        }
        refreshExternalBoards()
    }

    public func removeExternalBoard(_ summary: BoardSummary) {
        let stdURL = summary.url.standardizedFileURL
        trackedExternalURLs.removeAll { $0.standardizedFileURL == stdURL }
        persistExternalBoards()
        refreshExternalBoards()
        if currentFileURL?.standardizedFileURL == stdURL {
            if let next = boards.first ?? externalBoards.first {
                openBoard(at: next.url)
            } else {
                createNewBoard()
            }
        }
    }

    private func refreshExternalBoards() {
        var validURLs: [URL] = []
        var summaries: [BoardSummary] = []
        var seen: Set<String> = []
        let workspacePaths = Set(boards.map { $0.url.standardizedFileURL.path })

        for url in trackedExternalURLs {
            let stdURL = url.standardizedFileURL
            let path = stdURL.path
            guard !seen.contains(path), !workspacePaths.contains(path) else { continue }
            guard FileManager.default.fileExists(atPath: path),
                  let summary = workspace.boardSummary(for: stdURL) else {
                continue
            }
            seen.insert(path)
            validURLs.append(stdURL)
            summaries.append(summary)
        }

        if validURLs.count != trackedExternalURLs.count {
            trackedExternalURLs = validURLs
            persistExternalBoards()
        }
        externalBoards = summaries
        rebuildSidebarProjectsCache()
    }

    /// Builds a deterministic, flicker-free 3-level sidebar hierarchy: Project (Folder) -> Board -> Page.
    /// Includes both workspace folders and externally opened `.noda` files grouped by parent folder.
    public func sidebarProjectGroups(filter: String = "") -> [BoardProjectGroup] {
        let query = filter.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        func liveOverlay(_ summary: BoardSummary) -> BoardSummary {
            guard currentFileURL?.standardizedFileURL == summary.url.standardizedFileURL else {
                return summary
            }
            var live = summary
            live.title = document.title
            live.renderStyle = document.renderStyle
            live.themePreset = document.themePreset
            live.pageCount = document.pages.count
            live.elementCount = document.pages.reduce(0) { $0 + $1.elements.count }
            live.pages = document.pages.map { PageSummary(id: $0.id, name: $0.name, elementCount: $0.elements.count) }
            return live
        }

        func stableSort(_ list: [BoardSummary]) -> [BoardSummary] {
            list.sorted { a, b in
                if a.isPinned != b.isPinned { return a.isPinned && !b.isPinned }
                let cmp = a.title.localizedStandardCompare(b.title)
                if cmp != .orderedSame { return cmp == .orderedAscending }
                return a.url.path < b.url.path
            }
        }

        func boardMatches(_ board: BoardSummary, projectName: String) -> Bool {
            guard !query.isEmpty else { return true }
            if projectName.lowercased().contains(query) { return true }
            if board.title.lowercased().contains(query) { return true }
            if board.folderPath.lowercased().contains(query) { return true }
            return board.pages.contains { $0.name.lowercased().contains(query) }
        }

        // 1. Workspace boards grouped by relative folder path
        var workspaceByFolder: [String: [BoardSummary]] = [:]
        for summary in boards {
            workspaceByFolder[summary.folderPath, default: []].append(liveOverlay(summary))
        }

        // Ensure all workspace folders (including empty ones) appear as projects (in-memory, zero disk I/O!)
        let flatFolderPaths = cachedFlatFolders.map(\.relativePath)
        for path in flatFolderPaths where workspaceByFolder[path] == nil {
            workspaceByFolder[path] = []
        }

        var groups: [BoardProjectGroup] = []

        // Root default workspace group
        let rootName = L10n.t("默认工作区")
        let rootBoards = stableSort((workspaceByFolder[""] ?? []).filter { boardMatches($0, projectName: rootName) })
        if !rootBoards.isEmpty || (query.isEmpty && flatFolderPaths.isEmpty && externalBoards.isEmpty) {
            groups.append(
                BoardProjectGroup(
                    id: "",
                    name: rootName,
                    subtitle: nil,
                    folderPath: "",
                    isExternal: false,
                    boards: rootBoards
                )
            )
        }

        // Workspace subfolders sorted deterministically
        let sortedWorkspaceFolders = workspaceByFolder.keys
            .filter { !$0.isEmpty }
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }

        for folderPath in sortedWorkspaceFolders {
            let folderMatchesQuery = query.isEmpty || folderPath.lowercased().contains(query)
            let items = stableSort((workspaceByFolder[folderPath] ?? []).filter { boardMatches($0, projectName: folderPath) })
            if !items.isEmpty || (query.isEmpty && flatFolderPaths.contains(folderPath)) || (folderMatchesQuery && !items.isEmpty) {
                groups.append(
                    BoardProjectGroup(
                        id: folderPath,
                        name: folderPath,
                        subtitle: nil,
                        folderPath: folderPath,
                        isExternal: false,
                        boards: items
                    )
                )
            }
        }

        // 2. External opened `.noda` files grouped by their parent folder
        var externalByDir: [String: [BoardSummary]] = [:]
        for summary in externalBoards {
            let dirPath = summary.url.deletingLastPathComponent().standardizedFileURL.path
            externalByDir[dirPath, default: []].append(liveOverlay(summary))
        }
        // Also ensure currently active external `.noda` board is always visible even before refresh
        if let activeURL = currentFileURL?.standardizedFileURL,
           activeURL.pathExtension.lowercased() == BoardDocument.fileExtension,
           !workspace.isInsideWorkspace(activeURL) {
            let dirPath = activeURL.deletingLastPathComponent().standardizedFileURL.path
            let alreadyPresent = externalByDir[dirPath]?.contains(where: { $0.url.standardizedFileURL == activeURL }) ?? false
            if !alreadyPresent {
                let activeSummary = BoardSummary(
                    id: document.id,
                    title: document.title,
                    url: activeURL,
                    folderPath: activeURL.deletingLastPathComponent().lastPathComponent,
                    updatedAt: document.updatedAt,
                    elementCount: document.pages.reduce(0) { $0 + $1.elements.count },
                    pageCount: document.pages.count,
                    pages: document.pages.map { PageSummary(id: $0.id, name: $0.name, elementCount: $0.elements.count) },
                    renderStyle: document.renderStyle,
                    themePreset: document.themePreset,
                    isPinned: false,
                    isExternal: true
                )
                externalByDir[dirPath, default: []].append(activeSummary)
            }
        }

        let sortedExternalDirs = externalByDir.keys.sorted {
            URL(fileURLWithPath: $0).lastPathComponent.localizedStandardCompare(
                URL(fileURLWithPath: $1).lastPathComponent
            ) == .orderedAscending
        }
        for dirPath in sortedExternalDirs {
            let dirName = URL(fileURLWithPath: dirPath).lastPathComponent
            let abbreviated = (dirPath as NSString).abbreviatingWithTildeInPath
            let items = stableSort((externalByDir[dirPath] ?? []).filter { boardMatches($0, projectName: dirName) })
            if !items.isEmpty {
                groups.append(
                    BoardProjectGroup(
                        id: "ext::\(dirPath)",
                        name: dirName,
                        subtitle: abbreviated,
                        folderPath: nil,
                        isExternal: true,
                        boards: items
                    )
                )
            }
        }

        return groups
    }

    public func createFolder(name: String, parentPath: String = "") {
        do {
            _ = try workspace.createFolder(name: name, parentRelativePath: parentPath)
            refreshBoards()
            statusMessage = L10n.f("已新建文件夹「%@」", name)
        } catch {
            statusMessage = L10n.f("创建文件夹失败：%@", error.localizedDescription)
        }
    }

    public func renameFolder(_ folder: BoardFolder, to newName: String) {
        do {
            let newURL = try workspace.renameFolder(at: folder.url, to: newName)
            if let cur = currentFileURL, cur.path.hasPrefix(folder.url.path) {
                let suffix = String(cur.path.dropFirst(folder.url.path.count))
                currentFileURL = URL(fileURLWithPath: newURL.path + suffix)
            }
            refreshBoards()
            rebuildSearchIndexAsync()
            statusMessage = L10n.f("已重命名文件夹为「%@」", newName)
        } catch {
            statusMessage = L10n.f("重命名失败：%@", error.localizedDescription)
        }
    }

    public func deleteFolder(_ folder: BoardFolder) {
        do {
            try workspace.deleteFolder(at: folder.url)
            if selectedFolderFilter == folder.relativePath {
                selectedFolderFilter = nil
            }
            refreshBoards()
            rebuildSearchIndexAsync()
            statusMessage = L10n.f("已删除文件夹「%@」", folder.name)
        } catch {
            statusMessage = L10n.f("删除文件夹失败：%@", error.localizedDescription)
        }
    }

    public func moveBoard(_ summary: BoardSummary, toFolder folderPath: String) {
        do {
            let newURL = try workspace.moveBoard(from: summary.url, toFolderRelativePath: folderPath)
            searchIndex.remove(boardURL: summary.url)
            SpotlightIndexer.removeBoard(at: summary.url)
            if let movedDoc = try? workspace.load(from: newURL) {
                searchIndex.upsert(document: movedDoc, url: newURL, folderPath: folderPath)
                SpotlightIndexer.indexBoard(document: movedDoc, url: newURL, folderPath: folderPath)
            }
            if currentFileURL?.standardizedFileURL == summary.url.standardizedFileURL {
                currentFileURL = newURL
            }
            refreshBoards()
            let destName = folderPath.isEmpty ? L10n.t("根目录") : folderPath
            statusMessage = L10n.f("已移动「%@」到 %@", summary.title, destName)
        } catch {
            statusMessage = L10n.f("移动失败：%@", error.localizedDescription)
        }
    }

    public func duplicateBoard(_ summary: BoardSummary) {
        do {
            let newURL = try workspace.duplicateBoard(at: summary.url)
            if let dupDoc = try? workspace.load(from: newURL) {
                let rel = workspace.relativeFolderPath(forFile: newURL)
                searchIndex.upsert(document: dupDoc, url: newURL, folderPath: rel)
                SpotlightIndexer.indexBoard(document: dupDoc, url: newURL, folderPath: rel)
            }
            refreshBoards()
            statusMessage = L10n.f("已创建「%@」副本", summary.title)
        } catch {
            statusMessage = L10n.f("复制失败：%@", error.localizedDescription)
        }
    }

    public func togglePinBoard(_ summary: BoardSummary) {
        do {
            var doc = try workspace.load(from: summary.url)
            let wasPinned: Bool
            if case .bool(let b) = doc.metadata["pinned"] { wasPinned = b } else { wasPinned = false }
            doc.metadata["pinned"] = .bool(!wasPinned)
            _ = try workspace.save(doc, to: summary.url)
            if currentFileURL?.standardizedFileURL == summary.url.standardizedFileURL {
                document.metadata["pinned"] = .bool(!wasPinned)
            }
            refreshBoards()
            statusMessage = !wasPinned ? L10n.f("已置顶「%@」", summary.title) : L10n.t("已取消置顶")
        } catch {
            statusMessage = L10n.f("操作失败：%@", error.localizedDescription)
        }
    }

    public func createNewBoard(title: String = L10n.t("未命名画板"), inFolder folderPath: String? = nil, style: RenderStyle? = nil) {
        autoSaveTask?.cancel()
        autoSaveTask = nil
        if hasUnsavedChanges {
            saveCurrentBoard(silent: true)
        }
        history.clear()
        selectedIDs.removeAll()
        editingElementID = nil
        document = BoardDocument(
            title: title,
            renderStyle: style ?? document.renderStyle,
            background: document.background,
            themePreset: document.themePreset
        )
        activePageID = document.activePageID
        let targetFolder = folderPath ?? selectedFolderFilter ?? ""
        currentFileURL = nil
        do {
            currentFileURL = try workspace.save(document, to: nil, inFolder: targetFolder)
        } catch {}
        isGalleryVisible = false
        hasUnsavedChanges = false
        spatialIndex.rebuild(from: document.elements)
        if let saved = currentFileURL {
            upsertBoardSummaryInMemory(for: document, at: saved)
        } else {
            refreshBoards()
        }
        canvasRevision &+= 1
    }

    public func openBoard(at url: URL, pageID: UUID? = nil, focusElementID: UUID? = nil) {
        if currentFileURL?.standardizedFileURL == url.standardizedFileURL {
            reloadFromExternalChange(at: url, pageID: pageID, focusElementID: focusElementID)
            if let pageID, document.activePageID != pageID {
                selectPage(pageID)
            }
            isGalleryVisible = false
            return
        }
        do {
            autoSaveTask?.cancel()
            autoSaveTask = nil
            if hasUnsavedChanges {
                saveCurrentBoard(silent: true)
            }
            var loaded = try workspace.load(from: url)
            if let pageID, loaded.pages.contains(where: { $0.id == pageID }) {
                loaded.activePageID = pageID
            }
            history.clear()
            selectedIDs.removeAll()
            editingElementID = nil
            document = loaded
            activePageID = loaded.activePageID
            let isNodaFile = url.pathExtension.lowercased() == BoardDocument.fileExtension
            currentFileURL = isNodaFile ? url.standardizedFileURL : nil
            isGalleryVisible = false
            hasUnsavedChanges = false
            if isNodaFile && !workspace.isInsideWorkspace(url) {
                trackExternalBoard(at: url)
            }
            spatialIndex.rebuild(from: document.elements)
            rebuildSidebarProjectsCache()
            recomputeSearchMatches()
            if let targetID = focusElementID {
                centerOn(elementID: targetID)
            } else {
                zoomToFit()
            }
            canvasRevision &+= 1
            statusMessage = L10n.f("已打开「%@」", loaded.title)
        } catch {
            statusMessage = L10n.f("打开失败：%@", error.localizedDescription)
        }
    }

    /// Hot-reloads a board modified externally (e.g. via `noda` CLI / Claude Code / Codex),
    /// recording an Undo snapshot so the user can press ⌘Z to revert any external edit.
    public func reloadFromExternalChange(at url: URL, pageID: UUID? = nil, focusElementID: UUID? = nil) {
        refreshBoards()
        guard let loadedDoc = try? workspace.load(from: url) else { return }
        let folderRel = workspace.relativeFolderPath(forFile: url)
        searchIndex.upsert(document: loadedDoc, url: url, folderPath: folderRel)

        guard currentFileURL?.standardizedFileURL == url.standardizedFileURL else {
            if !searchQuery.isEmpty {
                recomputeSearchMatches()
            }
            return
        }

        var nextDoc = loadedDoc
        if let pageID, nextDoc.pages.contains(where: { $0.id == pageID }) {
            nextDoc.activePageID = pageID
        } else if document.pages.contains(where: { $0.id == nextDoc.activePageID }) {
            // Preserve the user's current viewport when reloading the same page if elements already existed
            if !document.elements.isEmpty,
               let idx = nextDoc.pages.firstIndex(where: { $0.id == nextDoc.activePageID }),
               nextDoc.activePageID == document.activePageID {
                nextDoc.pages[idx].viewport = document.viewport
            }
        }

        let contentChanged = nextDoc.pages != document.pages
            || nextDoc.title != document.title
            || nextDoc.renderStyle != document.renderStyle
            || nextDoc.themePreset != document.themePreset
            || nextDoc.background != document.background

        if contentChanged {
            let hadElements = !document.elements.isEmpty
            pushUndoSnapshot(actionName: L10n.t("外部工具修改"))
            document = nextDoc
            activePageID = nextDoc.activePageID
            editingElementID = nil
            selectedIDs = selectedIDs.filter { id in document.elements.contains { $0.id == id } }
            spatialIndex.rebuild(from: document.elements)
            rebuildSidebarProjectsCache()
            recomputeSearchMatches()
            if let focusElementID {
                centerOn(elementID: focusElementID)
            } else if !hadElements && !document.elements.isEmpty {
                zoomToFit()
            }
            canvasRevision &+= 1
            statusMessage = L10n.t("已同步外部修改")
        } else if let focusElementID {
            centerOn(elementID: focusElementID)
        }
    }

    public func saveCurrentBoard(to explicitURL: URL? = nil, silent: Bool = false) {
        autoSaveTask?.cancel()
        autoSaveTask = nil
        do {
            let savedURL = try workspace.save(document, to: explicitURL ?? currentFileURL)
            currentFileURL = savedURL.standardizedFileURL
            hasUnsavedChanges = false
            if !workspace.isInsideWorkspace(savedURL) {
                trackExternalBoard(at: savedURL)
            }
            let folderRel = workspace.relativeFolderPath(forFile: savedURL)
            searchIndex.upsert(document: document, url: savedURL, folderPath: folderRel)
            let docCopy = document
            Task.detached(priority: .utility) {
                SpotlightIndexer.indexBoard(document: docCopy, url: savedURL, folderPath: folderRel)
            }
            upsertBoardSummaryInMemory(for: document, at: savedURL)
            if !silent {
                statusMessage = L10n.f("已保存到 %@", savedURL.lastPathComponent)
            }
        } catch {
            if !silent {
                statusMessage = L10n.f("保存失败：%@", error.localizedDescription)
            }
        }
    }

    public func deleteBoard(_ summary: BoardSummary) {
        try? workspace.deleteBoard(at: summary.url)
        searchIndex.remove(boardURL: summary.url)
        SpotlightIndexer.removeBoard(at: summary.url)
        refreshBoards()
        if currentFileURL == summary.url {
            if let next = boards.first {
                openBoard(at: next.url)
            } else {
                createNewBoard()
            }
        }
    }

    public func persistAISettings() {
        if let data = try? JSONEncoder().encode(aiSettings) {
            UserDefaults.standard.set(data, forKey: "noda.aiSettings.v2")
        }
    }

    private func loadPersistedAISettings() {
        if let data = UserDefaults.standard.data(forKey: "noda.aiSettings.v2"),
           let decoded = try? JSONDecoder().decode(AISettings.self, from: data) {
            aiSettings = decoded
        }
    }

    private func persistHistory() {
        if let data = try? JSONEncoder().encode(aiHistory) {
            UserDefaults.standard.set(data, forKey: "noda.aiHistory.v1")
        }
    }

    private func loadPersistedHistory() {
        if let data = UserDefaults.standard.data(forKey: "noda.aiHistory.v1"),
           let decoded = try? JSONDecoder().decode([AIGenerationRecord].self, from: data) {
            aiHistory = decoded
        }
    }

    private func persistExternalBoards() {
        guard shouldPersistExternalBoards else { return }
        let paths = trackedExternalURLs.map { $0.standardizedFileURL.path }
        UserDefaults.standard.set(paths, forKey: "noda.externalBoards.v1")
    }

    private func loadPersistedExternalBoards() {
        guard let paths = UserDefaults.standard.stringArray(forKey: "noda.externalBoards.v1") else { return }
        trackedExternalURLs = paths
            .map { URL(fileURLWithPath: $0).standardizedFileURL }
            .filter { FileManager.default.fileExists(atPath: $0.path) && !workspace.isInsideWorkspace($0) }
    }
}
