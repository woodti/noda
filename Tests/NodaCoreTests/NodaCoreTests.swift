import AppKit
import CoreGraphics
import Foundation
import Testing
@testable import NodaCore

@Suite("NodaCore Engine Tests")
struct NodaCoreTests {
    @Test("BoardDocument v2 multi-page JSON round-trip preserves pages, themes, and elements")
    func boardJSONRoundTrip() throws {
        var original = BoardDocument.sampleWelcomeBoard()
        original.themePreset = .blueprint
        original.background = .isometric
        original.gridOpacity = 0.30

        let data = try original.encodeJSON()
        let decoded = try BoardDocument.decodeJSON(from: data)

        #expect(decoded.id == original.id)
        #expect(decoded.title == original.title)
        #expect(decoded.pages.count == 2)
        #expect(decoded.themePreset == .blueprint)
        #expect(decoded.background == .isometric)
        #expect(decoded.elements.count == original.elements.count)
        #expect(decoded.resolvedBackgroundColor(systemDarkMode: false).isDarkColor)
    }

    @Test("BoardDocument v1 legacy single-page JSON decodes cleanly into pages")
    func legacyV1Decode() throws {
        let legacyJSON = """
        {
          "schemaVersion": 1,
          "id": "11111111-2222-3333-4444-555555555555",
          "title": "Legacy Board",
          "renderStyle": "sketchy",
          "background": "dots",
          "gridSize": 24,
          "snapToGrid": false,
          "elements": [
            {
              "id": "AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE",
              "kind": "rectangle",
              "frame": { "x": 10, "y": 20, "width": 120, "height": 60 },
              "text": "Legacy Node"
            }
          ],
          "viewport": { "offset": { "x": 0, "y": 0 }, "zoom": 1.0 }
        }
        """
        let doc = try BoardDocument.decodeJSON(from: Data(legacyJSON.utf8))
        #expect(doc.pages.count == 1)
        #expect(doc.elements.count == 1)
        #expect(doc.elements.first?.text == "Legacy Node")
    }

    @Test("Excalidraw bidirectional import and export")
    func excalidrawInterop() throws {
        let board = BoardDocument.sampleWelcomeBoard()
        let data = try ExcalidrawCodec.exportData(from: board)
        let imported = try ExcalidrawCodec.importDocument(from: data, title: "RoundTrip")

        #expect(imported.title == "RoundTrip")
        #expect(imported.elements.count == board.elements.count)
        #expect(imported.elements.contains { $0.text.contains("Noda Canvas Engine") })
    }

    @Test("RoughEngine generates deterministic paths for same seed")
    func roughEngineDeterminism() {
        let el = CanvasElement(
            kind: .rectangle,
            frame: Rect2D(x: 10, y: 20, width: 160, height: 80),
            seed: 424242
        )
        let p1 = RoughEngine.shapeStrokePath(for: el, documentStyle: .sketchy)
        let p2 = RoughEngine.shapeStrokePath(for: el, documentStyle: .sketchy)

        #expect(p1.boundingBox == p2.boundingBox)
        #expect(!p1.isEmpty)

        let arch = RoughEngine.shapeStrokePath(for: el, documentStyle: .architectural)
        #expect(abs(arch.boundingBox.width - 160) < 0.01)
        #expect(abs(arch.boundingBox.height - 80) < 0.01)
    }

    @Test("Mermaid parser handles subgraphs, shapes, labels, and round-trip export")
    func mermaidBidirectional() {
        let source = """
        ```mermaid
        flowchart LR
            subgraph Edge
                C(macOS Client) --> G[API Gateway]
            end
            G -->|auth| D{Valid Token?}
            D -->|Yes| DB[(PostgreSQL)]
            D -.->|No| E((401 Reject))
        ```
        """
        let parsed = MermaidEngine.parse(source)
        #expect(parsed.direction == .leftRight)
        #expect(parsed.nodes.count == 5)
        #expect(parsed.edges.count == 4)
        #expect(parsed.subgraphs == ["Edge"])
        #expect(parsed.nodes.first { $0.key == "D" }?.kind == .diamond)
        #expect(parsed.nodes.first { $0.key == "DB" }?.kind == .database)
        #expect(parsed.nodes.first { $0.key == "E" }?.kind == .ellipse)

        let elements = MermaidEngine.generateElements(from: source, renderStyle: .architectural)
        #expect(elements.contains { $0.kind == .frame && $0.text == "Edge" })
        #expect(elements.filter { $0.kind.isConnector }.count == 4)

        let doc = BoardDocument(title: "MermaidTest", elements: elements)
        let exported = MermaidEngine.export(document: doc)
        #expect(exported.contains("flowchart"))
        #expect(exported.contains("API Gateway"))
        #expect(exported.contains("PostgreSQL"))
        #expect(exported.contains("-.->"))
    }

    @Test("DiagramSkill Markdown round-trip and SkillLibrary persistence")
    func diagramSkillMarkdownAndLibrary() throws {
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("noda-skills-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let library = SkillLibrary(skillsDirectory: tmpDir)
        let custom = DiagramSkill(
            id: "custom-k8s",
            name: "K8s 集群架构师",
            icon: "server.rack",
            category: .architecture,
            summary: "绘制 Kubernetes Pod/Ingress/Service 拓扑图",
            instructions: "Always group Pods inside Deployment subgraphs.",
            promptTemplate: "画一个多可用区 K8s 集群部署图",
            preferredStyle: .architectural,
            isBuiltIn: false
        )

        let savedURL = try library.saveSkill(custom)
        let raw = try String(contentsOf: savedURL, encoding: .utf8)
        let parsed = DiagramSkill.fromMarkdown(raw, fileURL: savedURL)

        #expect(parsed.id == "custom-k8s")
        #expect(parsed.name == "K8s 集群架构师")
        #expect(parsed.preferredStyle == .architectural)
        #expect(parsed.instructions.contains("Deployment subgraphs"))
        #expect(parsed.promptTemplate == "画一个多可用区 K8s 集群部署图")

        let all = library.loadAllSkills()
        #expect(all.count >= DiagramSkill.builtInSkills.count + 1)

        let composed = AIDiagramService.composeSystemPrompt(base: "BASE PROMPT", activeSkills: [parsed])
        #expect(composed.contains("BASE PROMPT"))
        #expect(composed.contains("K8s 集群架构师"))
        #expect(composed.contains("Deployment subgraphs"))
    }

    @Test("EnvConfigLoader reads quoted DEEPSEEK_API keys safely")
    func envConfigLoaderParsing() throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("noda-test-\(UUID().uuidString).env")
        defer { try? FileManager.default.removeItem(at: tmp) }
        try """
        # comment
        DEEPSEEK_API="sk-test-token-123"
        export CUSTOM_MODEL='deepseek-flash'
        """.write(to: tmp, atomically: true, encoding: .utf8)

        let parsed = EnvConfigLoader.loadDotEnv(at: tmp)
        #expect(parsed["DEEPSEEK_API"] == "sk-test-token-123")
        #expect(parsed["CUSTOM_MODEL"] == "deepseek-flash")
    }

    @Test("Connector bindings, orthogonal routing, and endpoint handle hit-testing")
    func connectorBindingsAndEndpoints() {
        let a = CanvasElement(kind: .rectangle, frame: Rect2D(x: 0, y: 0, width: 100, height: 60), zIndex: 1)
        let b = CanvasElement(kind: .rectangle, frame: Rect2D(x: 300, y: 120, width: 100, height: 60), zIndex: 2)
        let arrow = CanvasElement(
            kind: .arrow,
            frame: .zero,
            points: [.zero, .zero],
            zIndex: 3,
            startBinding: ElementBinding(elementID: a.id, anchor: .right),
            endBinding: ElementBinding(elementID: b.id, anchor: .left),
            routing: .orthogonal
        )
        let doc = BoardDocument(elements: [a, b, arrow])
        let pts = CanvasGeometryEngine.resolvedConnectorPoints(for: arrow, in: doc)

        #expect(pts.count == 4)
        #expect(pts.first == Point2D(x: 100, y: 30))
        #expect(pts.last == Point2D(x: 300, y: 150))

        #expect(CanvasGeometryEngine.hitTestConnectorEndpoint(point: Point2D(x: 101, y: 31), connector: arrow, in: doc, zoom: 1.0) == .start)
        #expect(CanvasGeometryEngine.hitTestConnectorEndpoint(point: Point2D(x: 299, y: 149), connector: arrow, in: doc, zoom: 1.0) == .end)
    }

    @Test("SVG and PNG renderer succeed across Paper and Blueprint themes")
    func svgAndPNGRenderThemes() {
        var doc = BoardDocument.sampleWelcomeBoard()
        let svg = SVGExporter.exportSVG(for: doc)
        #expect(svg.contains("<svg"))
        #expect(svg.contains("#FAF7F2"))

        doc.themePreset = .blueprint
        doc.background = .grid
        let png = CanvasRenderer.renderPNGData(for: doc, scale: 1.0)
        #expect(png != nil)
        #expect((png?.count ?? 0) > 1000)
    }

    @Test("BoardStore pages, grouping, distribution, undo/redo, style toggle, and cross-board search")
    @MainActor
    func storeFullWorkflow() throws {
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("noda-ws-\(UUID().uuidString)", isDirectory: true)
        let tmpSkills = tmpDir.appendingPathComponent("Skills", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let ws = WorkspaceManager(rootURL: tmpDir)
        let store = BoardStore(workspace: ws, skillLibrary: SkillLibrary(skillsDirectory: tmpSkills), loadInitialWorkspace: false)

        // Multi-page test
        store.addPage(name: "后端架构")
        #expect(store.document.pages.count == 3)

        let n1 = CanvasElement(kind: .rectangle, frame: Rect2D(x: 0, y: 0, width: 100, height: 60), text: "Gateway")
        let n2 = CanvasElement(kind: .rectangle, frame: Rect2D(x: 80, y: 0, width: 100, height: 60), text: "Kafka Event Bus", tags: ["messaging"])
        let n3 = CanvasElement(kind: .rectangle, frame: Rect2D(x: 400, y: 0, width: 100, height: 60), text: "Postgres")
        store.addElement(n1)
        store.addElement(n2)
        store.addElement(n3)

        // Distribute horizontally
        store.selectedIDs = [n1.id, n2.id, n3.id]
        store.distributeSelected(.horizontal)
        let movedN2 = store.document.element(withID: n2.id)!
        #expect(abs(movedN2.frame.midX - 250.0) < 0.5)

        // Grouping expands selection
        store.groupSelectedElements()
        store.selectedIDs.removeAll()
        store.selectElementExpandingGroup(n1.id, additive: false)
        #expect(store.selectedIDs == Set([n1.id, n2.id, n3.id]))

        // Cross-board & cross-page search
        store.saveCurrentBoard(silent: true)
        store.searchQuery = "Kafka"
        #expect(store.searchMatches == [n2.id])
        #expect(store.crossBoardHits.contains { $0.snippet.contains("Kafka") && $0.pageName == "后端架构" })

        // Dual style switch + undo/redo
        store.setRenderStyle(.architectural)
        #expect(store.document.renderStyle == .architectural)
        store.undo()
        #expect(store.document.renderStyle == .sketchy)
        store.redo()
        #expect(store.document.renderStyle == .architectural)
    }

    @Test("MindMap tree creation, Tab-child/sibling, collapse, layout switch, and Mermaid mindmap import")
    @MainActor
    func mindMapWorkflow() {
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("noda-mm-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }
        let store = BoardStore(workspace: WorkspaceManager(rootURL: tmpDir), skillLibrary: SkillLibrary(skillsDirectory: tmpDir), loadInitialWorkspace: false)
        store.document.elements.removeAll()

        let rootID = store.insertMindMap(at: Point2D(x: 400, y: 300), rootTitle: "产品规划", branches: ["Q1", "Q2"])!
        #expect(store.document.elements.filter { $0.kind == .mindMapNode }.count == 3)

        let q1 = store.document.elements.first { $0.text == "Q1" }!
        let leafID = store.addMindMapChild(to: q1.id, text: "上线思维导图")!
        #expect(store.document.element(withID: leafID)?.mindMapLevel == 2)

        // Collapse hides descendants
        store.toggleMindMapCollapse(nodeID: q1.id)
        let hidden = MindMapLayoutEngine.hiddenNodeIDs(in: store.document.elements)
        #expect(hidden.contains(leafID))
        store.toggleMindMapCollapse(nodeID: q1.id)

        // Layout switch to downTree places children below root
        store.setMindMapLayout(.downTree, for: rootID)
        let rootAfter = store.document.element(withID: rootID)!
        let q1After = store.document.element(withID: q1.id)!
        #expect(q1After.frame.minY > rootAfter.frame.maxY)

        // Markdown outline export
        let outline = MindMapLayoutEngine.toMarkdownOutline(rootID: rootID, in: store.document.elements)
        #expect(outline.contains("# 产品规划"))
        #expect(outline.contains("- Q1"))
        #expect(outline.contains("  - 上线思维导图"))

        // Mermaid `mindmap` auto-detection
        let mermaidMM = """
        ```mermaid
        mindmap
          root((Noda))
            Canvas
              Sketchy
              Architectural
            AI
              DeepSeek Flash
        ```
        """
        let generated = MermaidEngine.generateElements(from: mermaidMM)
        #expect(generated.count == 6)
        #expect(generated.allSatisfy { $0.kind == .mindMapNode })
        #expect(generated.first?.text == "Noda")

        // Deleting a branch deletes its descendants cleanly
        store.selectedIDs = [q1.id]
        store.deleteSelectedElements()
        #expect(store.document.element(withID: q1.id) == nil)
        #expect(store.document.element(withID: leafID) == nil)
    }

    @Test("Table Markdown round-trip, cell hit-test, row/col ops, search, and SVG/PNG render")
    @MainActor
    func tableWorkflow() {
        let md = """
        | 引擎 | 速度 | 特点 |
        | --- | --- | --- |
        | DeepSeek Flash | 极快 | 性价比高 |
        | Apple Intelligence | 端侧 | 离线隐私 |
        """
        let parsed = TableData.fromMarkdown(md)
        #expect(parsed != nil)
        #expect(parsed?.rowCount == 3)
        #expect(parsed?.colCount == 3)
        #expect(parsed?.cell(row: 1, col: 0) == "DeepSeek Flash")
        #expect(parsed?.toMarkdown().contains("| DeepSeek Flash | 极快 | 性价比高 |") == true)

        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("noda-tbl-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }
        let store = BoardStore(workspace: WorkspaceManager(rootURL: tmpDir), skillLibrary: SkillLibrary(skillsDirectory: tmpDir), loadInitialWorkspace: false)
        store.document.elements.removeAll()

        let tblID = store.insertTable(at: Point2D(x: 300, y: 200), data: parsed!)
        store.addTableRow(elementID: tblID)
        store.addTableColumn(elementID: tblID)
        store.updateTableCell(elementID: tblID, row: 3, col: 3, value: "已验证")

        let el = store.document.element(withID: tblID)!
        #expect(el.tableData?.rowCount == 4)
        #expect(el.tableData?.colCount == 4)
        #expect(el.tableData?.cell(row: 3, col: 3) == "已验证")

        // Hit-test bottom-right cell
        let hitCell = CanvasGeometryEngine.tableCellAt(
            point: Point2D(x: el.frame.maxX - 8, y: el.frame.maxY - 8),
            in: el
        )
        #expect(hitCell?.row == 3 && hitCell?.col == 3)

        // Full-text search finds text inside table cells
        store.saveCurrentBoard(silent: true)
        store.searchQuery = "已验证"
        #expect(store.searchMatches == [tblID])
        #expect(store.crossBoardHits.contains { $0.snippet.contains("已验证") })

        // SVG & PNG rendering include table
        let svg = SVGExporter.exportSVG(for: store.document)
        #expect(svg.contains("DeepSeek Flash"))
        let png = CanvasRenderer.renderPNGData(for: store.document, scale: 1.0)
        #expect((png?.count ?? 0) > 1000)
    }

    @Test("Anchor port hit-test, rotation handle, and table column divider weights")
    func interactiveHandlesAndPorts() {
        let box = CanvasElement(kind: .rectangle, frame: Rect2D(x: 100, y: 100, width: 160, height: 80), rotation: 0.5)
        #expect(CanvasGeometryEngine.hitTestAnchorPort(point: Point2D(x: 260, y: 140), element: box, zoom: 1.0) == .right)
        #expect(CanvasGeometryEngine.hitTestAnchorPort(point: Point2D(x: 180, y: 100), element: box, zoom: 1.0) == .top)

        let rotPt = CanvasGeometryEngine.rotationHandlePosition(for: box.frame, zoom: 1.0)
        #expect(CanvasGeometryEngine.hitTestRotationHandle(point: rotPt, selectionRect: box.frame, zoom: 1.0))

        var tableData = TableData(rows: [["A", "B", "C"], ["1", "2", "3"]])
        tableData.columnWeights = [0.2, 0.5, 0.3]
        let tbl = CanvasElement(kind: .table, frame: Rect2D(x: 0, y: 0, width: 500, height: 100), tableData: tableData)
        let xs = CanvasGeometryEngine.tableColumnXs(for: tbl)
        #expect(abs(xs[1] - 100.0) < 0.5)
        #expect(abs(xs[2] - 350.0) < 0.5)
        #expect(CanvasGeometryEngine.hitTestTableColumnDivider(point: Point2D(x: 101, y: 50), tableElement: tbl, zoom: 1.0) == 1)
        #expect(CanvasGeometryEngine.hitTestTableColumnDivider(point: Point2D(x: 349, y: 50), tableElement: tbl, zoom: 1.0) == 2)
    }

    @Test("Schema v3 Asset Store deduplicates binaries, migrates legacy inline images, and persists JSONValue metadata")
    func assetStoreAndExtensibleMetadata() throws {
        var doc = BoardDocument(title: "AssetTest")
        let fakePNG = Data([0x89, 0x50, 0x4E, 0x47, 1, 2, 3, 4, 5])
        let id1 = doc.registerAsset(data: fakePNG, mimeType: "image/png", pixelWidth: 100, pixelHeight: 80)
        let id2 = doc.registerAsset(data: fakePNG, mimeType: "image/png", pixelWidth: 100, pixelHeight: 80)
        #expect(id1 == id2)
        #expect(doc.assets.count == 1)

        // Legacy inline image auto-migrates into asset store on decode
        let legacyImgEl = CanvasElement(
            kind: .image,
            frame: Rect2D(x: 0, y: 0, width: 200, height: 150),
            imageData: Data([9, 8, 7, 6]),
            semanticRole: .custom,
            notes: "架构截图说明",
            linkURL: "https://example.com/spec",
            metadata: [
                "plugin": .string("noda-mcp"),
                "priority": .int(1),
                "flags": .array([.bool(true), .string("verified")]),
            ]
        )
        doc.elements = [legacyImgEl]
        doc.metadata["repo"] = .string("noda-mac")

        let encoded = try doc.encodeJSON()
        let decoded = try BoardDocument.decodeJSON(from: encoded)
        #expect(decoded.schemaVersion == BoardDocument.currentSchemaVersion)
        #expect(decoded.metadata["repo"] == .string("noda-mac"))
        let restored = decoded.elements.first!
        #expect(restored.assetID != nil)
        #expect(restored.imageData == nil)
        #expect(decoded.resolvedImageData(for: restored) == Data([9, 8, 7, 6]))
        #expect(restored.notes == "架构截图说明")
        #expect(restored.metadata["plugin"] == .string("noda-mcp"))
    }

    @Test("SpatialGridIndex accurately queries 500-element canvas in O(k)")
    func spatialGridIndexAccuracy() {
        var els: [CanvasElement] = []
        for i in 0..<500 {
            let x = Double((i % 25) * 180)
            let y = Double((i / 25) * 140)
            els.append(CanvasElement(kind: .rectangle, frame: Rect2D(x: x, y: y, width: 120, height: 60)))
        }
        let index = SpatialGridIndex(elements: els, cellSize: 256)
        #expect(index.count == 500)

        let probe = els[137]
        let hits = index.query(point: probe.frame.center, radius: 4)
        #expect(hits.contains(probe.id))
        #expect(hits.count < 10)
    }

    @Test("CanvasAIProtocol builds token-efficient semantic snapshot and executes surgical Patch batch in one Undo transaction")
    @MainActor
    func aiSemanticSnapshotAndSurgicalPatch() throws {
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("noda-patch-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }
        let store = BoardStore(workspace: WorkspaceManager(rootURL: tmpDir), skillLibrary: SkillLibrary(skillsDirectory: tmpDir), loadInitialWorkspace: false)

        let built = CanvasAIProtocol.buildSnapshot(for: store.document)
        #expect(!built.snapshot.nodes.isEmpty)
        #expect(!built.snapshot.edges.isEmpty)
        let firstNodeRef = built.snapshot.nodes.first { $0.kind == "roundedRectangle" }!.ref

        let llmJSON = """
        ```json
        {
          "summary": "新增 Redis 缓存并创建指标表",
          "operations": [
            {
              "op": "createNode",
              "ref": "redis1",
              "kind": "database",
              "text": "Redis Cache",
              "role": "cache",
              "near": "\(firstNodeRef)",
              "placement": "below",
              "stroke": "red",
              "fill": "fillRed",
              "notes": "TTL 5分钟，降低 DB 读压"
            },
            {
              "op": "connect",
              "from": "\(firstNodeRef)",
              "to": "redis1",
              "label": "Cache Hit",
              "routing": "orthogonal"
            },
            {
              "op": "updateNode",
              "target": "\(firstNodeRef)",
              "notes": "已接入本地缓存降级"
            },
            {
              "op": "createTable",
              "ref": "kpi",
              "rows": [["指标", "目标"], ["P99 延迟", "< 20ms"]]
            },
            {
              "op": "updateTableCell",
              "target": "kpi",
              "row": 1,
              "col": 1,
              "value": "< 10ms"
            },
            {
              "op": "setBoardStyle",
              "theme": "blueprint",
              "renderStyle": "architectural"
            }
          ]
        }
        ```
        """

        let batch = try CanvasAIProtocol.decodePatchBatch(from: llmJSON)
        let initialCount = store.document.elements.count
        let report = store.applyAIPatch(batch: batch, refMap: built.refToUUID)

        #expect(report.appliedCount == 6)
        #expect(report.warnings.isEmpty)
        #expect(store.document.elements.count == initialCount + 3)
        #expect(store.document.themePreset == .blueprint)
        #expect(store.document.renderStyle == .architectural)
        #expect(store.document.elements.contains { $0.text == "Redis Cache" && $0.semanticRole == .cache && $0.notes.contains("TTL") })
        #expect(store.document.elements.contains { $0.kind == .table && $0.tableData?.cell(row: 1, col: 1) == "< 10ms" })
        #expect(store.undoActionName == "新增 Redis 缓存并创建指标表")

        // Search finds newly added AI notes too!
        store.searchQuery = "降级"
        #expect(!store.searchMatches.isEmpty)

        // Single Undo rolls back the entire 6-op AI patch cleanly!
        store.undo()
        #expect(store.document.elements.count == initialCount)
        #expect(store.document.themePreset == .paper)
        #expect(store.document.renderStyle == .sketchy)
    }

    @Test("WorkspaceManager nested folders, move/pin/duplicate, and cached thumbnails")
    @MainActor
    func foldersAndGalleryThumbnails() throws {
        let tmpRoot = FileManager.default.temporaryDirectory.appendingPathComponent("noda-folders-\(UUID().uuidString)", isDirectory: true)
        let tmpCache = tmpRoot.appendingPathComponent(".cache", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tmpRoot) }

        let ws = WorkspaceManager(rootURL: tmpRoot, thumbnailCacheURL: tmpCache)
        let store = BoardStore(workspace: ws, skillLibrary: SkillLibrary(skillsDirectory: tmpRoot.appendingPathComponent("Skills")), loadInitialWorkspace: false)

        // Create nested folders
        store.createFolder(name: "系统架构")
        store.createFolder(name: "后端", parentPath: "系统架构")
        #expect(store.folders.count == 1)
        #expect(store.folders.first?.children.first?.relativePath == "系统架构/后端")

        // Create board directly inside nested folder
        store.createNewBoard(title: "支付链路", inFolder: "系统架构/后端")
        let paymentSummary = store.boards.first { $0.title == "支付链路" }!
        #expect(paymentSummary.folderPath == "系统架构/后端")

        // Pin + Duplicate + Move back to root
        store.togglePinBoard(paymentSummary)
        let pinned = store.boards.first { $0.title == "支付链路" }!
        #expect(pinned.isPinned)

        store.duplicateBoard(pinned)
        #expect(store.boards.contains { $0.title == "支付链路 副本" })

        store.moveBoard(pinned, toFolder: "")
        let moved = store.boards.first { $0.title == "支付链路" }!
        #expect(moved.folderPath == "")

        // Thumbnail rendering & disk cache
        let thumb1 = ws.thumbnailPNGData(for: moved)
        let thumb2 = ws.thumbnailPNGData(for: moved)
        #expect(thumb1 != nil && thumb1 == thumb2)
    }

    @Test("BoardSearchIndex supports Chinese Pinyin/initials, multi-word AND, #tag, @role, ranking, and Gallery content matching")
    @MainActor
    func advancedSearchEngine() {
        let py = PinyinHelper.pinyinForms(for: "思维导图")
        #expect(py.full == "siweidaotu")
        #expect(py.initials == "swdt")

        let tmpRoot = FileManager.default.temporaryDirectory.appendingPathComponent("noda-search-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tmpRoot) }

        let ws = WorkspaceManager(rootURL: tmpRoot)
        let store = BoardStore(workspace: ws, skillLibrary: SkillLibrary(skillsDirectory: tmpRoot.appendingPathComponent("Skills")), loadInitialWorkspace: false)
        store.document.title = "订单系统架构"
        store.document.elements = [
            CanvasElement(
                kind: .roundedRectangle,
                frame: Rect2D(x: 0, y: 0, width: 160, height: 60),
                text: "支付网关服务",
                tags: ["core", "payment"],
                semanticRole: .gateway,
                notes: "支持灰度分流与熔断降级"
            ),
            CanvasElement(
                kind: .mindMapNode,
                frame: Rect2D(x: 200, y: 0, width: 140, height: 48),
                text: "思维导图规划",
                tags: ["plan"],
                semanticRole: .topic
            ),
            CanvasElement(
                kind: .table,
                frame: Rect2D(x: 0, y: 120, width: 320, height: 120),
                tags: ["metrics"],
                semanticRole: .dataTable,
                tableData: TableData(rows: [["中间件", "状态"], ["Kafka 重试队列", "已上线"]])
            ),
        ]
        store.saveCurrentBoard(silent: true)

        // 1. Pinyin full & initials search
        store.searchQuery = "swdt"
        #expect(store.searchHits.contains { $0.snippet.contains("思维导图规划") })

        store.searchQuery = "zhifuwangguan"
        #expect(store.searchHits.contains { $0.snippet.contains("支付网关服务") })

        // 2. Multi-word AND + #tag + @role structured search
        store.searchQuery = "熔断 #payment @gateway"
        #expect(store.searchHits.contains { $0.badge == "备注" && $0.snippet.contains("熔断") })

        // 3. Category filter (.table only)
        store.searchCategoryFilter = .table
        store.searchQuery = "Kafka"
        #expect(store.searchHits.count == 1)
        #expect(store.searchHits.first?.category == .table)
        #expect(store.searchHits.first?.snippet.contains("Kafka 重试队列") == true)

        // 4. Gallery full-content search finds board by hidden table cell!
        store.searchCategoryFilter = .all
        let galleryHits = store.gallerySearchMatches(for: "Kafka")
        let boardURL = store.currentFileURL!.standardizedFileURL
        #expect(galleryHits[boardURL] != nil)
        #expect(galleryHits[boardURL]?.badge == "表格")
    }

    @Test("UpdateChecker parses semantic versions and evaluates update availability")
    func updateCheckerSemantics() {
        #expect(AppVersion("v0.1.2")! > AppVersion("0.1.1")!)
        #expect(AppVersion("1.0.0")! > AppVersion("0.9.9")!)
        #expect(AppVersion("v0.1.1-beta") == AppVersion("0.1.1"))
        #expect(AppVersion("invalid") == nil)

        let url = URL(string: "https://github.com/woodti/noda/releases/tag/v0.2.0")!
        let newer = UpdateChecker.evaluate(currentVersion: "0.1.1", latestTag: "v0.2.0", releaseURL: url)
        #expect(newer == .updateAvailable(latestVersion: "0.2.0", releaseURL: url, releaseNotes: ""))

        let same = UpdateChecker.evaluate(currentVersion: "0.1.1", latestTag: "v0.1.1", releaseURL: url)
        #expect(same == .upToDate(currentVersion: "0.1.1"))
    }

    @Test("AIDiagramService normalizes OpenAI-compatible endpoints and detects localhost")
    func aiEndpointNormalization() {
        #expect(
            AIDiagramService.normalizedChatCompletionsEndpoint("https://api.example.com/v1")
                == "https://api.example.com/v1/chat/completions"
        )
        #expect(
            AIDiagramService.normalizedChatCompletionsEndpoint("http://localhost:11434/v1/")
                == "http://localhost:11434/v1/chat/completions"
        )
        #expect(
            AIDiagramService.normalizedChatCompletionsEndpoint("https://api.deepseek.com/chat/completions")
                == "https://api.deepseek.com/chat/completions"
        )
        #expect(AIDiagramService.isLocalEndpoint("http://localhost:11434/v1/chat/completions"))
        #expect(AIDiagramService.isLocalEndpoint("http://127.0.0.1:8080/v1"))
        #expect(!AIDiagramService.isLocalEndpoint("https://api.openai.com/v1/chat/completions"))
    }

    @Test("Excalidraw export embeds official repo URL and dark midnight hachure renders cleanly")
    func excalidrawURLAndDarkCanvasRender() throws {
        var doc = BoardDocument.sampleWelcomeBoard()
        let exported = try ExcalidrawCodec.exportData(from: doc)
        let jsonString = String(decoding: exported, as: UTF8.self)
        #expect(jsonString.contains("https://github.com/woodti/noda"))
        #expect(!jsonString.contains("noda-app"))

        doc.themePreset = .midnight
        doc.renderStyle = .sketchy
        let png = CanvasRenderer.renderPNGData(for: doc, scale: 1.0)
        #expect(png != nil && (png?.count ?? 0) > 1000)

        let darkIndigo = CanvasColor.indigo.readableCGColor(darkCanvas: true)
        let lightIndigo = CanvasColor.indigo.cgColor(darkCanvas: false)
        #expect((darkIndigo.components?[0] ?? 0) > (lightIndigo.components?[0] ?? 0))
    }

    @Test("Vertical text alignment renders cleanly across CanvasRenderer, SVGExporter, and ExcalidrawCodec")
    func verticalTextAlignmentAndExcalidrawRoundTrip() throws {
        let topBox = CanvasElement(
            kind: .rectangle,
            frame: Rect2D(x: 40, y: 40, width: 220, height: 180),
            text: "Top Header",
            textVerticalAlignment: .top,
            textColor: .ink,
            strokeColor: .indigo,
            fillColor: .fillBlue
        )
        let midBox = CanvasElement(
            kind: .rectangle,
            frame: Rect2D(x: 300, y: 40, width: 220, height: 180),
            text: "Mid Label",
            textVerticalAlignment: .middle,
            strokeColor: .teal,
            fillColor: .fillTeal
        )
        let botBox = CanvasElement(
            kind: .rectangle,
            frame: Rect2D(x: 560, y: 40, width: 220, height: 180),
            text: "Bottom Footer",
            textVerticalAlignment: .bottom,
            strokeColor: .purple,
            fillColor: .fillPurple
        )

        let doc = BoardDocument(title: "VerticalAlign", elements: [topBox, midBox, botBox])
        let png = CanvasRenderer.renderPNGData(for: doc, scale: 1.0)
        #expect(png != nil && (png?.count ?? 0) > 1000)

        // SVG y-coordinates must strictly satisfy top < middle < bottom
        let svg = SVGExporter.exportSVG(for: doc)
        func extractTextY(_ label: String) -> Double? {
            let pattern = #"y="([0-9.]+)"[^>]*>"# + NSRegularExpression.escapedPattern(for: label)
            guard let regex = try? NSRegularExpression(pattern: pattern),
                  let match = regex.firstMatch(in: svg, range: NSRange(svg.startIndex..., in: svg)),
                  let range = Range(match.range(at: 1), in: svg) else { return nil }
            return Double(svg[range])
        }
        let yTop = try #require(extractTextY("Top Header"))
        let yMid = try #require(extractTextY("Mid Label"))
        let yBot = try #require(extractTextY("Bottom Footer"))
        #expect(yTop < yMid)
        #expect(yMid < yBot)

        // Excalidraw bidirectional verticalAlign preservation
        let exData = try ExcalidrawCodec.exportData(from: doc)
        let imported = try ExcalidrawCodec.importDocument(from: exData, title: "Reimported")
        #expect(imported.elements.first { $0.text == "Top Header" }?.textVerticalAlignment == .top)
        #expect(imported.elements.first { $0.text == "Mid Label" }?.textVerticalAlignment == .middle)
        #expect(imported.elements.first { $0.text == "Bottom Footer" }?.textVerticalAlignment == .bottom)
    }

    @Test("Forward-compatible schema preserves unknown future element kinds, nested groupIDs, parentID, textColor, and page metadata")
    @MainActor
    func forwardCompatibleSchemaAndNestedGroups() throws {
        let legacyGroupID = UUID()
        let parentFrameID = UUID()
        let pageID = UUID()
        let docID = UUID()
        let knownElID = UUID()

        let futureJSON = """
        {
          "schemaVersion": 4,
          "id": "\(docID.uuidString)",
          "title": "Future Board",
          "renderStyle": "futureWatercolor",
          "background": "hexGrid",
          "themePreset": "hologram",
          "activePageID": "\(pageID.uuidString)",
          "pages": [
            {
              "id": "\(pageID.uuidString)",
              "name": "Page 1",
              "metadata": { "slideIndex": 1, "speakerNote": "Demo" },
              "viewport": { "offset": { "x": 0, "y": 0 }, "zoom": 1.0 },
              "elements": [
                {
                  "id": "\(knownElID.uuidString)",
                  "kind": "rectangle",
                  "frame": { "x": 10, "y": 20, "width": 160, "height": 90 },
                  "text": "Legacy Grouped Node",
                  "groupID": "\(legacyGroupID.uuidString)",
                  "parentID": "\(parentFrameID.uuidString)",
                  "textColor": { "hex": "#1E1E24" },
                  "semanticRole": "quantumRouter",
                  "fillStyle": "watercolor"
                },
                {
                  "id": "\(UUID().uuidString)",
                  "kind": "codeBlock3D",
                  "frame": { "x": 200, "y": 20, "width": 240, "height": 120 },
                  "code": "print('future')"
                }
              ]
            }
          ]
        }
        """

        let decoded = try BoardDocument.decodeJSON(from: Data(futureJSON.utf8))
        #expect(decoded.renderStyle == .sketchy)
        #expect(decoded.background == .dots)
        #expect(decoded.themePreset == .paper)
        #expect(decoded.pages.count == 1)
        #expect(decoded.pages[0].metadata["speakerNote"]?.stringValue == "Demo")
        #expect(decoded.pages[0].elements.count == 1)
        #expect(decoded.pages[0].unknownElements.count == 1)

        let el = decoded.pages[0].elements[0]
        #expect(el.textVerticalAlignment == .middle)
        #expect(el.textColor?.hex == "#1E1E24")
        #expect(el.groupIDs == [legacyGroupID])
        #expect(el.groupID == legacyGroupID)
        #expect(el.parentID == parentFrameID)
        #expect(el.semanticRole == nil)
        #expect(el.fillStyle == .hachure)

        // Round-trip save must NOT lose the future unknown element!
        let reencoded = try decoded.encodeJSON()
        let reencodedStr = String(decoding: reencoded, as: UTF8.self)
        #expect(reencodedStr.contains("codeBlock3D"))
        let redecoded = try BoardDocument.decodeJSON(from: reencoded)
        #expect(redecoded.pages[0].unknownElements.count == 1)

        // Nested group / ungroup in BoardStore peels one level at a time
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("noda-groups-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tmpDir) }
        let store = BoardStore(workspace: WorkspaceManager(rootURL: tmpDir))
        let a = CanvasElement(kind: .rectangle, frame: Rect2D(x: 0, y: 0, width: 80, height: 50), text: "A")
        let b = CanvasElement(kind: .rectangle, frame: Rect2D(x: 100, y: 0, width: 80, height: 50), text: "B")
        let c = CanvasElement(kind: .rectangle, frame: Rect2D(x: 200, y: 0, width: 80, height: 50), text: "C")
        store.document.elements = [a, b, c]

        store.selectedIDs = [a.id, b.id]
        store.groupSelectedElements()
        let innerGid = store.document.element(withID: a.id)?.groupID
        #expect(innerGid != nil)

        store.selectedIDs = [a.id, b.id, c.id]
        store.groupSelectedElements()
        #expect(store.document.element(withID: a.id)?.groupIDs.count == 2)
        #expect(store.document.element(withID: c.id)?.groupIDs.count == 1)

        // Ungrouping peels only the outer group, preserving inner A+B group!
        store.ungroupSelectedElements()
        #expect(store.document.element(withID: a.id)?.groupIDs == [innerGid!])
        #expect(store.document.element(withID: c.id)?.groupIDs.isEmpty == true)
    }

    @Test("BoardStore.updateElement avoids simultaneous access crash when rebinding connector endpoints")
    @MainActor
    func connectorEndpointDragNoExclusivityCrash() {
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("noda-conn-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tmpDir) }
        let store = BoardStore(workspace: WorkspaceManager(rootURL: tmpDir))

        let boxA = CanvasElement(kind: .rectangle, frame: Rect2D(x: 40, y: 80, width: 120, height: 60), text: "A")
        let boxB = CanvasElement(kind: .rectangle, frame: Rect2D(x: 300, y: 80, width: 120, height: 60), text: "B")
        let arrow = CanvasElement(
            kind: .arrow,
            frame: .zero,
            points: [boxA.anchorPoint(for: .right), Point2D(x: 240, y: 110)],
            startBinding: ElementBinding(elementID: boxA.id, anchor: .right)
        )
        store.document.elements = [boxA, boxB, arrow]

        // Reading `store.document` inside `updateElement` previously crashed with Swift exclusivity violation (Issue #3)
        let targetPt = Point2D(x: 302, y: 110)
        store.updateElement(id: arrow.id, recordUndo: false) { conn in
            let excludeID = conn.startBinding?.elementID
            let binding = CanvasGeometryEngine.nearestBindableElement(to: targetPt, in: store.document, excluding: excludeID)
            conn.endBinding = binding
            let resolved = binding.flatMap { b in
                store.document.element(withID: b.elementID)?.anchorPoint(for: b.anchor, toward: targetPt)
            } ?? targetPt
            conn.points[conn.points.count - 1] = resolved
        }

        let updatedArrow = store.document.element(withID: arrow.id)
        #expect(updatedArrow?.endBinding?.elementID == boxB.id)
        #expect(updatedArrow?.points.last?.x == 300)
    }

    @Test("Multi-language localization engine resolves system locales and guarantees 100% key and format-specifier parity across all 7 target languages")
    func multiLanguageLocalizationParity() throws {
        // 1. System locale resolution (including Traditional vs Simplified Chinese and English fallback)
        #expect(AppLanguage.resolveSystemLanguage(preferred: ["zh-Hans-CN"]) == .zhHans)
        #expect(AppLanguage.resolveSystemLanguage(preferred: ["zh-Hant-TW"]) == .zhHant)
        #expect(AppLanguage.resolveSystemLanguage(preferred: ["zh-HK"]) == .zhHant)
        #expect(AppLanguage.resolveSystemLanguage(preferred: ["en-US"]) == .en)
        #expect(AppLanguage.resolveSystemLanguage(preferred: ["ja-JP"]) == .ja)
        #expect(AppLanguage.resolveSystemLanguage(preferred: ["ko-KR"]) == .ko)
        #expect(AppLanguage.resolveSystemLanguage(preferred: ["es-MX"]) == .es)
        #expect(AppLanguage.resolveSystemLanguage(preferred: ["de-DE"]) == .de)
        #expect(AppLanguage.resolveSystemLanguage(preferred: ["fr-FR"]) == .fr)
        #expect(AppLanguage.resolveSystemLanguage(preferred: ["it-IT"]) == .en)
        #expect(AppLanguage.resolveSystemLanguage(preferred: []) == .en)

        // 2. Spot-check translations across all 8 languages
        #expect(L10n.t("新建画板", language: .zhHans) == "新建画板")
        #expect(L10n.t("新建画板", language: .zhHant) == "新增畫板")
        #expect(L10n.t("新建画板", language: .en) == "New Board")
        #expect(L10n.t("新建画板", language: .ja) == "新規ボード")
        #expect(L10n.t("新建画板", language: .ko) == "새 보드")
        #expect(L10n.t("新建画板", language: .es) == "Nueva pizarra")
        #expect(L10n.t("新建画板", language: .de) == "Neues Board")
        #expect(L10n.t("新建画板", language: .fr) == "Nouveau tableau")

        // 3. 100% key coverage & format-specifier parity across all 7 compiled translation tables
        let enTable = L10n.table(for: .en)
        #expect(enTable.count >= 650)

        let specRegex = try NSRegularExpression(pattern: #"%(\d+\$)?[@dDuUxXoOfeEgGcCsSp]"#)
        func extractSpecs(_ text: String) -> [String] {
            let range = NSRange(text.startIndex..., in: text)
            return specRegex.matches(in: text, range: range).compactMap { m in
                Range(m.range, in: text).map { String(text[$0]) }
            }
        }

        let targetLanguages: [AppLanguage] = [.en, .zhHant, .ja, .ko, .es, .de, .fr]
        for lang in targetLanguages {
            let table = L10n.table(for: lang)
            #expect(table.count == enTable.count, "Table count mismatch for \(lang.rawValue)")
            for key in enTable.keys {
                let translated = try #require(table[key], "Missing key \(key) in \(lang.rawValue)")
                #expect(!translated.isEmpty, "Empty translation for \(key) in \(lang.rawValue)")
                #expect(
                    extractSpecs(key) == extractSpecs(translated),
                    "Format specifier mismatch in \(lang.rawValue) for key '\(key)' -> '\(translated)'"
                )
            }
        }
    }

    @Test("DeepSeek API key supports manual entry with priority over .env and legacy migration")
    func deepSeekManualAPIKeyResolutionAndMigration() throws {
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("noda-ds-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let emptyEnv = tmpDir.appendingPathComponent("empty.env")
        try "OTHER_KEY=123\n".write(to: emptyEnv, atomically: true, encoding: .utf8)

        let filledEnv = tmpDir.appendingPathComponent("filled.env")
        try "DEEPSEEK_API=\"sk-from-dotenv\"\n".write(to: filledEnv, atomically: true, encoding: .utf8)

        // 1. Manual key works even when .env has no DEEPSEEK_API
        var settings = AISettings.default
        settings.deepseekAPIKey = "  sk-manual-key  "
        #expect(AIDiagramService.deepSeekKeySource(settings: settings, dotEnvURL: emptyEnv) == .manual)
        #expect(AIDiagramService.hasDeepSeekKey(settings: settings, dotEnvURL: emptyEnv))
        #expect(AIDiagramService.resolvedDeepSeekAPIKey(settings: settings, dotEnvURL: emptyEnv) == "sk-manual-key")

        // 2. Manual key takes precedence over .env
        #expect(AIDiagramService.resolvedDeepSeekAPIKey(settings: settings, dotEnvURL: filledEnv) == "sk-manual-key")

        // 3. Clearing manual key falls back cleanly to .env
        settings.deepseekAPIKey = ""
        #expect(AIDiagramService.deepSeekKeySource(settings: settings, dotEnvURL: filledEnv) == .environment)
        #expect(AIDiagramService.resolvedDeepSeekAPIKey(settings: settings, dotEnvURL: filledEnv) == "sk-from-dotenv")

        // 4. Persisted round-trip preserves separate deepseekAPIKey & customAPIKey
        settings.deepseekAPIKey = "sk-ds-dedicated"
        settings.customAPIKey = "sk-openai-dedicated"
        let encoded = try JSONEncoder().encode(settings)
        let decoded = try JSONDecoder().decode(AISettings.self, from: encoded)
        #expect(decoded.deepseekAPIKey == "sk-ds-dedicated")
        #expect(decoded.customAPIKey == "sk-openai-dedicated")

        // 5. Legacy JSON without `deepseekAPIKey` migrates from `customAPIKey` when provider is deepseekFlash
        let legacyJSON = #"{"provider":"deepseekFlash","customAPIKey":"sk-legacy-ds"}"#.data(using: .utf8)!
        let migrated = try JSONDecoder().decode(AISettings.self, from: legacyJSON)
        #expect(migrated.deepseekAPIKey == "sk-legacy-ds")
    }

    @Test("noda CLI creates, reads, patches, manages pages, and exports boards end-to-end")
    func cliEndToEndWorkflow() throws {
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("noda-cli-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let ws = WorkspaceManager(rootURL: tmpDir)
        var openedURLs: [URL] = []

        // 1. Create board with Mermaid architecture via stdin + --open
        let mermaid = """
        flowchart LR
          Client[Web App] --> GW[API Gateway]
          GW --> API[Order Service]
          API --> DB[(PostgreSQL)]
        """
        let createRes = NodaCLIEngine.run(
            arguments: ["create", "Order Architecture", "--folder", "Backend", "--style", "architectural", "--theme", "blueprint", "--bg", "grid", "--mermaid", "-", "--open", "--json"],
            stdin: mermaid,
            workspace: ws,
            notifyRunningApp: false,
            openHandler: { url in
                openedURLs.append(url)
                return 0
            }
        )
        #expect(createRes.exitCode == 0, "stderr: \(createRes.stderr)")
        #expect(createRes.stdout.contains("\"renderStyle\" : \"architectural\""))
        #expect(createRes.stdout.contains("\"themePreset\" : \"blueprint\""))
        #expect(openedURLs.count == 1)

        // 2. List boards
        let listRes = NodaCLIEngine.run(arguments: ["list", "--folder", "Backend", "--json"], workspace: ws, notifyRunningApp: false)
        #expect(listRes.exitCode == 0)
        #expect(listRes.stdout.contains("Order Architecture"))

        // 3. Read semantic JSON + Mermaid + summary
        let readJSON = NodaCLIEngine.run(arguments: ["read", "Order Architecture", "--format", "json"], workspace: ws, notifyRunningApp: false)
        #expect(readJSON.exitCode == 0)
        #expect(readJSON.stdout.contains("\"ref\" : \"n1\""))
        #expect(readJSON.stdout.contains("API Gateway"))

        let readMermaid = NodaCLIEngine.run(arguments: ["read", "Order Architecture", "--format", "mermaid"], workspace: ws, notifyRunningApp: false)
        #expect(readMermaid.exitCode == 0)
        #expect(readMermaid.stdout.contains("flowchart"))

        let readSummary = NodaCLIEngine.run(arguments: ["read", "Order Architecture", "--format", "summary"], workspace: ws, notifyRunningApp: false)
        #expect(readSummary.exitCode == 0)
        #expect(readSummary.stdout.contains("Nodes ("))

        // 4. Surgical patch using semantic ref n1
        let patchPayload = """
        {
          "summary": "Add Redis Cache",
          "operations": [
            { "op": "createNode", "ref": "cache", "kind": "database", "role": "cache", "text": "Redis Cache", "near": "n1", "placement": "below", "stroke": "orange", "fill": "fillOrange" },
            { "op": "connect", "from": "n1", "to": "cache", "label": "read-through", "routing": "orthogonal" }
          ]
        }
        """
        let patchRes = NodaCLIEngine.run(
            arguments: ["patch", "Order Architecture", "--json"],
            stdin: patchPayload,
            workspace: ws,
            notifyRunningApp: false
        )
        #expect(patchRes.exitCode == 0, "stderr: \(patchRes.stderr)")
        #expect(patchRes.stdout.contains("\"appliedCount\" : 2"))

        // 5. Add a Mind Map page and a Table page
        let mmRes = NodaCLIEngine.run(
            arguments: ["mindmap", "Order Architecture", "--new-page", "Rollout Plan", "--layout", "balanced"],
            stdin: "# Rollout\n- Phase 1\n  - Canary\n- Phase 2\n  - GA",
            workspace: ws,
            notifyRunningApp: false
        )
        #expect(mmRes.exitCode == 0, "stderr: \(mmRes.stderr)")

        let tblRes = NodaCLIEngine.run(
            arguments: ["table", "Order Architecture", "--new-page", "SLAs"],
            stdin: "| Service | SLA |\n| --- | --- |\n| Gateway | 99.99% |\n| Orders | 99.95% |",
            workspace: ws,
            notifyRunningApp: false
        )
        #expect(tblRes.exitCode == 0, "stderr: \(tblRes.stderr)")

        let pagesRes = NodaCLIEngine.run(arguments: ["page", "Order Architecture", "--list", "--json"], workspace: ws, notifyRunningApp: false)
        #expect(pagesRes.exitCode == 0)
        #expect(pagesRes.stdout.contains("Rollout Plan"))
        #expect(pagesRes.stdout.contains("SLAs"))

        // 6. Export page 1 to PNG, SVG, Excalidraw, and Mermaid
        let exportDir = tmpDir.appendingPathComponent("exports", isDirectory: true)
        for ext in ["png", "svg", "excalidraw", "mmd"] {
            let outPath = exportDir.appendingPathComponent("arch.\(ext)").path
            let expRes = NodaCLIEngine.run(
                arguments: ["export", "Order Architecture", "--page", "1", "--to", outPath, "--json"],
                workspace: ws,
                notifyRunningApp: false
            )
            #expect(expRes.exitCode == 0, "export .\(ext) failed: \(expRes.stderr)")
            let data = try Data(contentsOf: URL(fileURLWithPath: outPath))
            #expect(data.count > 64)
        }

        // 7. Schema output is valid JSON
        let schemaRes = NodaCLIEngine.run(arguments: ["schema"], workspace: ws, notifyRunningApp: false)
        #expect(schemaRes.exitCode == 0)
        let schemaObj = try JSONSerialization.jsonObject(with: Data(schemaRes.stdout.utf8)) as? [String: Any]
        #expect(schemaObj?["operations"] != nil)
    }

    @Test("BoardStore hot-reloads external CLI edits and records an undo snapshot without clobbering disk")
    @MainActor
    func boardStoreExternalReloadPreservesUndo() throws {
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("noda-reload-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let ws = WorkspaceManager(rootURL: tmpDir)
        let store = BoardStore(workspace: ws, loadInitialWorkspace: false)
        store.createNewBoard(title: "Live Sync Demo")
        let initialURL = try #require(store.currentFileURL)
        let initialNode = CanvasElement(kind: .roundedRectangle, frame: Rect2D(x: 100, y: 100, width: 160, height: 60), text: "Initial Service")
        store.document.elements = [initialNode]
        store.saveCurrentBoard(silent: true)
        #expect(store.document.elements.count == 1)

        // Mutate the board on disk via CLI
        let patchJSON = """
        {
          "summary": "CLI adds Cache",
          "operations": [
            { "op": "createNode", "ref": "c1", "text": "CLI Added Redis", "near": "n1", "placement": "right" }
          ]
        }
        """
        let res = NodaCLIEngine.run(arguments: ["patch", initialURL.path], stdin: patchJSON, workspace: ws, notifyRunningApp: false)
        #expect(res.exitCode == 0, "stderr: \(res.stderr)")

        // Calling openBoard on the SAME already-open URL must reload from disk (NOT overwrite disk with stale memory)
        store.openBoard(at: initialURL)
        #expect(store.document.elements.count == 2)
        #expect(store.document.elements.contains { $0.text == "CLI Added Redis" })
        #expect(store.canUndo)

        // Pressing Undo reverts the external CLI edit cleanly
        store.undo()
        #expect(store.document.elements.count == 1)
        #expect(!store.document.elements.contains { $0.text == "CLI Added Redis" })
    }

    @Test("AppAppearance resolves high-contrast HUD scheme across dark system + light canvas and Presentation Mode preserves workspace state")
    @MainActor
    func appearanceResolutionAndPresentationMode() {
        let lightPaperBoard = BoardDocument(title: "Light", themePreset: .paper)
        let darkBlueprintBoard = BoardDocument(title: "Blueprint", themePreset: .blueprint)
        let adaptiveBoard = BoardDocument(title: "Adaptive", themePreset: .adaptive)

        // Issue #5: macOS Dark Mode + Light Canvas -> matchCanvas forces Light HUD (high contrast!)
        #expect(AppAppearance.matchCanvas.resolvedWindowIsDark(for: lightPaperBoard, systemIsDark: true) == false)
        #expect(AppAppearance.matchCanvas.resolvedWindowIsDark(for: darkBlueprintBoard, systemIsDark: false) == true)
        #expect(AppAppearance.matchCanvas.resolvedWindowIsDark(for: adaptiveBoard, systemIsDark: true) == nil)

        // Explicit user overrides
        #expect(AppAppearance.system.resolvedWindowIsDark(for: lightPaperBoard, systemIsDark: true) == nil)
        #expect(AppAppearance.light.resolvedWindowIsDark(for: darkBlueprintBoard, systemIsDark: true) == false)
        #expect(AppAppearance.dark.resolvedWindowIsDark(for: lightPaperBoard, systemIsDark: false) == true)

        // Issue #6: Presentation Mode hides search/gallery without clobbering sidebar/inspector state
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("noda-pres-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tmpDir) }
        let store = BoardStore(workspace: WorkspaceManager(rootURL: tmpDir), loadInitialWorkspace: false)
        store.isSidebarVisible = true
        store.isInspectorVisible = true
        store.isSearchVisible = true
        store.isCommandPaletteVisible = true

        store.togglePresentationMode()
        #expect(store.isPresentationMode == true)
        #expect(store.isSearchVisible == false)
        #expect(store.isCommandPaletteVisible == false)
        #expect(store.isSidebarVisible == true)
        #expect(store.isInspectorVisible == true)

        store.togglePresentationMode()
        #expect(store.isPresentationMode == false)
        #expect(store.isSidebarVisible == true)
        #expect(store.isInspectorVisible == true)
    }

    @Test("Sidebar tracks external .noda files, builds stable Project -> Board -> Page tree, and avoids focus jumping on board switch (#7)")
    @MainActor
    func sidebarExternalBoardsStableOrderAndHierarchy() throws {
        let baseTmp = FileManager.default.temporaryDirectory.appendingPathComponent("noda-issue7-\(UUID().uuidString)", isDirectory: true)
        let wsDir = baseTmp.appendingPathComponent("Workspace", isDirectory: true)
        let extProjectDir = baseTmp.appendingPathComponent("ExternalRepo", isDirectory: true)
        try FileManager.default.createDirectory(at: wsDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: extProjectDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: baseTmp) }

        let ws = WorkspaceManager(rootURL: wsDir)
        let store = BoardStore(workspace: ws, loadInitialWorkspace: false)

        // 1. Create two workspace boards and one subfolder project board
        store.createNewBoard(title: "Alpha Architecture")
        let alphaURL = try #require(store.currentFileURL)
        store.addPage(name: "Data Flow")
        store.createNewBoard(title: "Beta Notes")
        let betaURL = try #require(store.currentFileURL)
        store.createFolder(name: "Payments")
        store.createNewBoard(title: "Checkout Flow", inFolder: "Payments")

        // 2. Create an external .noda file outside default workspace
        let extDoc = BoardDocument(
            title: "External System Design",
            pages: [
                BoardPage(name: "Overview"),
                BoardPage(name: "Sequence"),
            ]
        )
        let extURL = extProjectDir.appendingPathComponent("external-design.noda")
        try extDoc.encodeJSON().write(to: extURL, options: .atomic)

        // Opening external file tracks it in externalBoards and surfaces its parent folder as a Project
        store.openBoard(at: extURL)
        #expect(store.currentFileURL?.standardizedFileURL == extURL.standardizedFileURL)
        #expect(store.externalBoards.count == 1)
        #expect(store.externalBoards[0].isExternal == true)
        #expect(store.externalBoards[0].pages.count == 2)

        // 3. Bug #7-2 regression check: switching back and forth between Alpha & Beta must NOT reorder list or mutate updatedAt!
        let initialAlphaTimestamp = try ws.load(from: alphaURL).updatedAt
        let initialBetaTimestamp = try ws.load(from: betaURL).updatedAt

        store.openBoard(at: alphaURL)
        let orderAfterAlpha = store.sidebarProjectGroups().first { $0.id == "" }?.boards.map(\.title)
        #expect(orderAfterAlpha == ["Alpha Architecture", "Beta Notes"])
        #expect(store.hasUnsavedChanges == false)

        store.openBoard(at: betaURL)
        let orderAfterBeta = store.sidebarProjectGroups().first { $0.id == "" }?.boards.map(\.title)
        #expect(orderAfterBeta == ["Alpha Architecture", "Beta Notes"])
        #expect(try ws.load(from: alphaURL).updatedAt == initialAlphaTimestamp)
        #expect(try ws.load(from: betaURL).updatedAt == initialBetaTimestamp)

        // 4. Verify 3-level Project -> Board -> Page hierarchy & cross-level filtering
        let groups = store.sidebarProjectGroups()
        #expect(groups.contains { $0.id == "" && $0.boards.count == 2 })
        #expect(groups.contains { $0.id == "Payments" && $0.boards.count == 1 })
        #expect(groups.contains { $0.isExternal && $0.name == "ExternalRepo" && $0.boards.count == 1 })

        let filteredByPage = store.sidebarProjectGroups(filter: "Data Flow")
        #expect(filteredByPage.count == 1)
        #expect(filteredByPage[0].boards.map(\.title) == ["Alpha Architecture"])

        // 5. Clicking a page inside a different board opens directly to that page
        let extPage2ID = extDoc.pages[1].id
        store.openBoard(at: extURL, pageID: extPage2ID)
        #expect(store.currentFileURL?.standardizedFileURL == extURL.standardizedFileURL)
        #expect(store.document.activePageID == extPage2ID)

        // 6. Removing external board from sidebar does NOT delete the file on disk
        let extSummary = try #require(store.externalBoards.first)
        store.removeExternalBoard(extSummary)
        #expect(store.externalBoards.isEmpty)
        #expect(FileManager.default.fileExists(atPath: extURL.path))
    }

    @Test("CanvasRenderCache caches local-origin paths across drags, decodes images once, and accelerates 150-element frames")
    func renderCacheCorrectnessAndFrameSpeed() throws {
        CanvasRenderCache.shared.clearAll()

        // 1. Local-origin stroke & hachure paths must hit cache even when element translates (dragging!)
        var box = CanvasElement(
            kind: .roundedRectangle,
            frame: Rect2D(x: 40, y: 80, width: 180, height: 84),
            text: "API Gateway",
            strokeColor: .blue,
            fillColor: .fillBlue,
            fillStyle: .hachure,
            roughness: 1.0,
            seed: 4242
        )
        let pathBeforeMove = CanvasRenderCache.shared.localShapeStrokePath(for: box, documentStyle: .sketchy)
        box.translate(dx: 315, dy: -120)
        let pathAfterMove = CanvasRenderCache.shared.localShapeStrokePath(for: box, documentStyle: .sketchy)
        #expect(pathBeforeMove === pathAfterMove)

        let hachure1 = CanvasRenderCache.shared.localHachureFillPath(width: 180, height: 84, crossHatch: false, roughness: 1.0, seed: 4242)
        let hachure2 = CanvasRenderCache.shared.localHachureFillPath(width: 180, height: 84, crossHatch: false, roughness: 1.0, seed: 4242)
        #expect(hachure1 === hachure2)

        // 2. Font & decoded CGImage cache hits
        let font1 = CanvasRenderCache.shared.font(size: 16, family: .auto, style: .sketchy, bold: false)
        let font2 = CanvasRenderCache.shared.font(size: 16, family: .auto, style: .sketchy, bold: false)
        #expect(font1 === font2)

        var imgDoc = BoardDocument(title: "Image Cache Test", background: .dots)
        let tinyPNG = try #require(CanvasRenderer.renderPNGData(for: BoardDocument.sampleWelcomeBoard(), scale: 1.0))
        let assetID = imgDoc.registerAsset(data: tinyPNG, mimeType: "image/png", pixelWidth: 64, pixelHeight: 64)
        let imgEl = CanvasElement(
            kind: .image,
            frame: Rect2D(x: 100, y: 100, width: 160, height: 120),
            strokeColor: .slate,
            fillColor: .clear,
            assetID: assetID
        )
        imgDoc.elements = [imgEl]
        let decoded1 = try #require(CanvasRenderCache.shared.decodedCGImage(for: imgEl, in: imgDoc))
        let decoded2 = try #require(CanvasRenderCache.shared.decodedCGImage(for: imgEl, in: imgDoc))
        #expect(decoded1 === decoded2)
        let renderedWithImg = CanvasRenderer.renderPNGData(for: imgDoc, scale: 1.0)
        #expect(renderedWithImg != nil && renderedWithImg!.count > 500)

        // 3. Render 150-element sketchy architecture board with dots background cleanly (cold vs warm)
        var elements: [CanvasElement] = []
        var prevID: UUID?
        for i in 0..<100 {
            let col = i % 10
            let row = i / 10
            let node = CanvasElement(
                kind: i % 3 == 0 ? .roundedRectangle : (i % 3 == 1 ? .diamond : .database),
                frame: Rect2D(x: Double(col) * 210, y: Double(row) * 120, width: 160, height: 72),
                text: "Service \(i)",
                strokeColor: .blue,
                fillColor: .fillBlue,
                fillStyle: .hachure,
                roughness: 1.0,
                seed: UInt64(i + 100),
                zIndex: i + 1,
                iconName: "cpu"
            )
            elements.append(node)
            if let prev = prevID, i % 2 == 1 {
                let arrow = CanvasElement(
                    kind: .arrow,
                    frame: Rect2D(x: 0, y: 0, width: 10, height: 10),
                    points: [.zero, Point2D(x: 50, y: 50)],
                    strokeColor: .slate,
                    roughness: 1.0,
                    seed: UInt64(i + 1000),
                    zIndex: 200 + i,
                    startBinding: ElementBinding(elementID: prev, anchor: .right),
                    endBinding: ElementBinding(elementID: node.id, anchor: .left),
                    routing: .curved
                )
                elements.append(arrow)
            }
            prevID = node.id
        }
        let bigDoc = BoardDocument(title: "150 Elements", renderStyle: .sketchy, background: .dots, elements: elements)
        let cs = CGColorSpaceCreateDeviceRGB()
        let bmp = try #require(CGContext(
            data: nil,
            width: 1440,
            height: 900,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: cs,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        let viewSize = CGSize(width: 1440, height: 900)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: bmp, flipped: true)
        defer { NSGraphicsContext.restoreGraphicsState() }
        CanvasRenderer.draw(document: bigDoc, in: bmp, viewSize: viewSize, overlay: CanvasRenderOverlay()) // warm cache
        let t0 = CFAbsoluteTimeGetCurrent()
        for _ in 0..<5 {
            CanvasRenderer.draw(document: bigDoc, in: bmp, viewSize: viewSize, overlay: CanvasRenderOverlay())
        }
        let avgFrameMs = ((CFAbsoluteTimeGetCurrent() - t0) / 5.0) * 1000.0
        #expect(avgFrameMs < 80.0) // generous debug-build ceiling (typically < 8ms in release)
    }

    @Test("WorkspaceManager stat-validated summary cache stays consistent across edits and deletions")
    func workspaceSummaryStatCacheConsistency() throws {
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("noda-statcache-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }
        let ws = WorkspaceManager(rootURL: tmpDir)

        var urls: [URL] = []
        for i in 0..<15 {
            let doc = BoardDocument(title: "Board \(i)", elements: [
                CanvasElement(kind: .rectangle, frame: Rect2D(x: 0, y: 0, width: 100, height: 50), text: "N\(i)")
            ])
            urls.append(try ws.save(doc))
        }

        let coldList = ws.listBoards()
        #expect(coldList.count == 15)

        // Warm cached scan returns identical set
        let warmList = ws.listBoards()
        #expect(warmList.count == 15)
        #expect(Set(warmList.map(\.title)) == Set(coldList.map(\.title)))

        // External file rewrite must invalidate stat cache via (mtime, fileSize)
        var edited = try ws.load(from: urls[0])
        edited.title = "Updated Architecture v2"
        edited.elements.append(CanvasElement(kind: .ellipse, frame: Rect2D(x: 200, y: 0, width: 120, height: 60), text: "Cache"))
        let editedData = try edited.encodeJSON()
        try editedData.write(to: urls[0], options: .atomic)

        let afterEdit = ws.listBoards()
        let updatedSummary = try #require(afterEdit.first { $0.url.standardizedFileURL == urls[0].standardizedFileURL })
        #expect(updatedSummary.title == "Updated Architecture v2")
        #expect(updatedSummary.elementCount == 2)

        // Deleting a board invalidates its cached entry cleanly
        try ws.deleteBoard(at: urls[1])
        let afterDelete = ws.listBoards()
        #expect(afterDelete.count == 14)
        #expect(!afterDelete.contains { $0.url.standardizedFileURL == urls[1].standardizedFileURL })
    }

    @Test("BoardStore interactive fast path, cached sidebar/folders, and spatial-index hitTest")
    @MainActor
    func boardStorePerfCachesAndSpatialHitTest() async throws {
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("noda-storeperf-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }
        let ws = WorkspaceManager(rootURL: tmpDir)
        let store = BoardStore(workspace: ws, loadInitialWorkspace: false)

        store.createFolder(name: "Infra")
        store.createNewBoard(title: "Cluster", inFolder: "Infra")
        #expect(store.cachedFlatFolders.map(\.relativePath).contains("Infra"))
        #expect(store.cachedSidebarProjects.contains { $0.id == "Infra" && $0.boards.count == 1 })

        // Populate 80 elements and verify spatial-index accelerated hitTest matches exact element
        var elems: [CanvasElement] = []
        for i in 0..<80 {
            elems.append(CanvasElement(
                kind: .rectangle,
                frame: Rect2D(x: Double(i % 10) * 180, y: Double(i / 10) * 120, width: 120, height: 60),
                text: "Node \(i)",
                zIndex: i + 1
            ))
        }
        store.addElements(elems, replaceExisting: true)
        let target = elems[47]
        let hit = CanvasGeometryEngine.hitTest(
            point: target.frame.center,
            in: store.document,
            spatialIndex: store.spatialIndex,
            tolerance: 6.0
        )
        #expect(hit?.id == target.id)

        // Interactive drag path defers spatial rebuild until commitInteractiveDrag and persists via debounced auto-save
        store.updateElement(id: target.id, recordUndo: false, rebuildSpatialIndex: false) { el in
            el.translate(dx: 500, dy: 400)
        }
        #expect(store.hasUnsavedChanges == true)
        store.commitInteractiveDrag()

        let movedCenter = try #require(store.document.element(withID: target.id)).frame.center
        let hitAfterCommit = CanvasGeometryEngine.hitTest(
            point: movedCenter,
            in: store.document,
            spatialIndex: store.spatialIndex,
            tolerance: 6.0
        )
        #expect(hitAfterCommit?.id == target.id)

        // Wait briefly for debounced background auto-save to flush cleanly
        try await Task.sleep(for: .milliseconds(550))
        #expect(store.hasUnsavedChanges == false)
        let savedURL = try #require(store.currentFileURL)
        let reloaded = try ws.load(from: savedURL)
        #expect(reloaded.element(withID: target.id)?.frame.center == movedCenter)
    }

    @Test("Collapsible cards, syntax-highlighted code blocks, checklist actions, and 8 preset board templates")
    @MainActor
    func cardsCodeBlocksAndBoardTemplates() throws {
        // 1. JSON round-trip for .card & .codeBlock
        let card = CanvasElement(
            kind: .card,
            frame: Rect2D(x: 40, y: 40, width: 280, height: 160),
            text: "- [ ] 第一项\n- [x] 已完成项\n普通说明",
            strokeColor: .indigo,
            fillColor: .fillWhite,
            title: "核心设计卡片"
        )
        let code = CanvasElement(
            kind: .codeBlock,
            frame: Rect2D(x: 360, y: 40, width: 340, height: 180),
            text: "let answer = 42 // Swift",
            strokeColor: .teal,
            title: "Demo.swift",
            codeLanguage: "swift"
        )
        let doc = BoardDocument(title: "Cards & Code", elements: [card, code])
        let encoded = try doc.encodeJSON()
        let decoded = try BoardDocument.decodeJSON(from: encoded)
        let decodedCard = try #require(decoded.element(withID: card.id))
        let decodedCode = try #require(decoded.element(withID: code.id))
        #expect(decodedCard.kind == .card)
        #expect(decodedCard.title == "核心设计卡片")
        #expect(decodedCard.isCollapsed == false)
        #expect(decodedCode.kind == .codeBlock)
        #expect(decodedCode.codeLanguage == "swift")
        #expect(decodedCode.fontFamily == .mono)

        // 2. Render PNG & SVG cleanly (both expanded & collapsed)
        let png = CanvasRenderer.renderPNGData(for: doc, scale: 1.0)
        #expect(png != nil && png!.count > 500)
        let svg = SVGExporter.exportSVG(for: doc)
        #expect(svg.contains("核心设计卡片"))
        #expect(svg.contains("SWIFT"))

        // 3. Search indexes card title, code language, and code body
        var searchIndex = BoardSearchIndex()
        let fakeURL = URL(fileURLWithPath: "/tmp/cards-code-test.noda")
        searchIndex.upsert(document: doc, url: fakeURL, folderPath: "")
        #expect(!searchIndex.search(query: "核心设计卡片").isEmpty)
        #expect(!searchIndex.search(query: "swift").isEmpty)
        #expect(!searchIndex.search(query: "answer").isEmpty)

        // 4. Store collapse/expand (with Undo/Redo), checklist toggle & append, and language change
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("noda-cards-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }
        let store = BoardStore(workspace: WorkspaceManager(rootURL: tmpDir), loadInitialWorkspace: false)
        store.addElements([card, code], replaceExisting: true)

        let originalHeight = card.frame.height
        store.toggleElementCollapse(id: card.id)
        let collapsedCard = try #require(store.document.element(withID: card.id))
        #expect(collapsedCard.isCollapsed == true)
        #expect(collapsedCard.frame.height == CanvasGeometryEngine.headerHeight(for: .card))

        store.toggleElementCollapse(id: card.id)
        let expandedCard = try #require(store.document.element(withID: card.id))
        #expect(expandedCard.isCollapsed == false)
        #expect(expandedCard.frame.height == originalHeight)

        store.undo()
        #expect(store.document.element(withID: card.id)?.isCollapsed == true)
        store.redo()
        #expect(store.document.element(withID: card.id)?.isCollapsed == false)

        // Checklist hit-test & toggle
        let cbPoint = Point2D(x: expandedCard.frame.minX + 18, y: expandedCard.frame.minY + CanvasGeometryEngine.headerHeight(for: .card) + 14)
        let lineIdx = CanvasGeometryEngine.cardChecklistLineIndex(at: cbPoint, in: expandedCard)
        #expect(lineIdx == 0)
        store.toggleCardChecklistItem(elementID: card.id, lineIndex: 0)
        #expect(store.document.element(withID: card.id)?.text.hasPrefix("- [x] 第一项") == true)

        store.appendCardChecklistItem(elementID: card.id)
        #expect(store.document.element(withID: card.id)?.text.contains("- [ ] 待办事项") == true)

        store.setCodeBlockLanguage(elementID: code.id, language: "python")
        #expect(store.document.element(withID: code.id)?.codeLanguage == "python")

        // 5. All 26 ShapeTemplates & 8 BoardTemplates instantiate valid elements
        #expect(ShapeTemplate.library.count >= 24)
        #expect(BoardTemplate.library.count == 8)
        for tpl in BoardTemplate.library {
            let elements = tpl.instantiate(origin: Point2D(x: 0, y: 0))
            #expect(elements.count >= 5)
            #expect(elements.contains { $0.kind == .card || $0.kind == .codeBlock })
        }

        store.insertBoardTemplate(BoardTemplate.library[0], asNewBoard: false)
        #expect(store.document.elements.count > 10)
        store.insertBoardTemplate(BoardTemplate.library[2], asNewBoard: true)
        #expect(store.document.title == BoardTemplate.library[2].localizedName)
        #expect(store.document.elements.count >= 8)
    }
}
