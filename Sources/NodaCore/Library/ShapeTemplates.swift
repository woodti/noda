import Foundation

public struct ShapeTemplate: Identifiable, Hashable, Sendable {
    public var id: String
    public var name: String
    public var category: String
    public var iconName: String
    public var kind: ElementKind
    public var title: String?
    public var defaultText: String
    public var codeLanguage: String?
    public var size: Size2D
    public var strokeColor: CanvasColor
    public var fillColor: CanvasColor
    public var tags: [String]

    public init(
        id: String,
        name: String,
        category: String,
        iconName: String,
        kind: ElementKind,
        title: String? = nil,
        defaultText: String,
        codeLanguage: String? = nil,
        size: Size2D,
        strokeColor: CanvasColor,
        fillColor: CanvasColor,
        tags: [String]
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.iconName = iconName
        self.kind = kind
        self.title = title
        self.defaultText = defaultText
        self.codeLanguage = codeLanguage
        self.size = size
        self.strokeColor = strokeColor
        self.fillColor = fillColor
        self.tags = tags
    }

    public var localizedName: String { L10n.t(name) }
    public var localizedCategory: String { L10n.t(category) }
    public var localizedDefaultText: String {
        kind == .codeBlock ? defaultText : L10n.t(defaultText)
    }
    public var localizedTitle: String? {
        guard let title else { return nil }
        return kind == .codeBlock ? title : L10n.t(title)
    }

    public func instantiate(at center: Point2D, renderStyle: RenderStyle, zIndex: Int) -> CanvasElement {
        let isCardLike = (kind == .card || kind == .codeBlock)
        return CanvasElement(
            kind: kind,
            frame: Rect2D(
                x: center.x - size.width / 2,
                y: center.y - size.height / 2,
                width: size.width,
                height: size.height
            ),
            text: localizedDefaultText,
            fontSize: kind == .stickyNote ? 13 : (kind == .card ? 13.5 : (kind == .codeBlock ? 13 : 15)),
            fontFamily: kind == .codeBlock ? .mono : .auto,
            strokeColor: strokeColor,
            fillColor: isCardLike ? .fillWhite : fillColor,
            fillStyle: (isCardLike || kind == .stickyNote || kind == .frame || renderStyle == .architectural) ? .solid : .hachure,
            strokeWidth: kind == .frame ? 1.5 : 2.0,
            strokeStyle: kind == .frame ? .dashed : .solid,
            roughness: (isCardLike || renderStyle == .architectural) ? 0.0 : (kind == .frame ? 0.6 : 1.0),
            opacity: kind == .frame ? 0.5 : 1.0,
            zIndex: zIndex,
            tags: tags,
            iconName: (kind == .stickyNote || kind == .frame || kind == .codeBlock) ? nil : iconName,
            title: localizedTitle,
            codeLanguage: codeLanguage
        )
    }

    public static let categoryOrder: [String] = [
        "智能卡片 & 代码",
        "常用结构",
        "架构组件",
        "数据与中间件",
        "AI & 工作流",
        "产品 & 评审",
    ]

    public static let library: [ShapeTemplate] = [
        // 1. Smart Cards & Code Blocks
        ShapeTemplate(
            id: "tpl-card-knowledge",
            name: "折叠知识卡片",
            category: "智能卡片 & 代码",
            iconName: "rectangle.text.magnifyingglass",
            kind: .card,
            title: "核心知识点",
            defaultText: "点击右上角 ▾ 可折叠收起\n---\n支持多行说明、链接与设计决策记录",
            size: Size2D(width: 280, height: 150),
            strokeColor: .indigo,
            fillColor: .fillWhite,
            tags: ["card", "knowledge"]
        ),
        ShapeTemplate(
            id: "tpl-card-checklist",
            name: "任务清单卡片",
            category: "智能卡片 & 代码",
            iconName: "checklist",
            kind: .card,
            title: "迭代清单",
            defaultText: "- [x] 确认技术方案\n- [ ] 完成核心接口联调\n- [ ] 补齐单元测试",
            size: Size2D(width: 280, height: 152),
            strokeColor: .green,
            fillColor: .fillWhite,
            tags: ["card", "checklist", "todo"]
        ),
        ShapeTemplate(
            id: "tpl-card-callout",
            name: "重点提示卡",
            category: "智能卡片 & 代码",
            iconName: "lightbulb.fill",
            kind: .card,
            title: "关键结论",
            defaultText: "优先保证主链路低延迟与可观测性，非核心任务走异步队列。",
            size: Size2D(width: 280, height: 132),
            strokeColor: .amber,
            fillColor: .fillYellow,
            tags: ["card", "callout"]
        ),
        ShapeTemplate(
            id: "tpl-code-swift",
            name: "Swift 代码块",
            category: "智能卡片 & 代码",
            iconName: "chevron.left.forwardslash.chevron.right",
            kind: .codeBlock,
            title: "Service.swift",
            defaultText: "struct APIService {\n    func fetch(id: String) async throws -> Data {\n        // 本地优先缓存\n        return try await load(id)\n    }\n}",
            codeLanguage: "swift",
            size: Size2D(width: 360, height: 186),
            strokeColor: .indigo,
            fillColor: .fillSlate,
            tags: ["code", "swift"]
        ),
        ShapeTemplate(
            id: "tpl-code-json",
            name: "JSON / API 块",
            category: "智能卡片 & 代码",
            iconName: "curlybraces",
            kind: .codeBlock,
            title: "response.json",
            defaultText: "{\n  \"code\": 0,\n  \"data\": {\n    \"id\": \"ord_1024\",\n    \"status\": \"paid\"\n  }\n}",
            codeLanguage: "json",
            size: Size2D(width: 340, height: 196),
            strokeColor: .teal,
            fillColor: .fillSlate,
            tags: ["code", "json", "api"]
        ),
        ShapeTemplate(
            id: "tpl-code-sql",
            name: "SQL 查询块",
            category: "智能卡片 & 代码",
            iconName: "cylinder.split.1x2",
            kind: .codeBlock,
            title: "query.sql",
            defaultText: "SELECT user_id, COUNT(*) AS total\nFROM orders\nWHERE status = 'paid'\nGROUP BY user_id\nLIMIT 20;",
            codeLanguage: "sql",
            size: Size2D(width: 350, height: 170),
            strokeColor: .blue,
            fillColor: .fillSlate,
            tags: ["code", "sql", "database"]
        ),

        // 2. Common Structures
        ShapeTemplate(id: "tpl-sticky", name: "便签批注", category: "常用结构", iconName: "note.text", kind: .stickyNote, defaultText: "TODO / 备注...", size: Size2D(width: 184, height: 120), strokeColor: .amber, fillColor: .fillYellow, tags: ["note"]),
        ShapeTemplate(id: "tpl-zone", name: "层级分组框", category: "常用结构", iconName: "rectangle.dashed", kind: .frame, defaultText: "Service Cluster", size: Size2D(width: 340, height: 220), strokeColor: .slate, fillColor: .fillSlate, tags: ["zone", "group"]),
        ShapeTemplate(id: "tpl-mindmap", name: "思维导图", category: "常用结构", iconName: "point.3.connected.trianglepath.dotted", kind: .mindMapNode, defaultText: "核心主题", size: Size2D(width: 172, height: 56), strokeColor: .indigo, fillColor: .fillBlue, tags: ["mindmap"]),
        ShapeTemplate(id: "tpl-table", name: "数据表格", category: "常用结构", iconName: "tablecells", kind: .table, defaultText: "", size: Size2D(width: 440, height: 196), strokeColor: .ink, fillColor: .fillBlue, tags: ["table"]),

        // 3. Architecture
        ShapeTemplate(id: "tpl-client", name: "客户端 / App", category: "架构组件", iconName: "laptopcomputer", kind: .roundedRectangle, defaultText: "Client App", size: Size2D(width: 156, height: 68), strokeColor: .indigo, fillColor: .fillBlue, tags: ["client"]),
        ShapeTemplate(id: "tpl-gateway", name: "API 网关", category: "架构组件", iconName: "network", kind: .rectangle, defaultText: "API Gateway", size: Size2D(width: 164, height: 68), strokeColor: .blue, fillColor: .fillTeal, tags: ["gateway", "edge"]),
        ShapeTemplate(id: "tpl-service", name: "微服务节点", category: "架构组件", iconName: "cube.transparent", kind: .roundedRectangle, defaultText: "Microservice", size: Size2D(width: 164, height: 72), strokeColor: .ink, fillColor: .fillWhite, tags: ["service"]),
        ShapeTemplate(id: "tpl-lb", name: "负载均衡", category: "架构组件", iconName: "arrow.triangle.branch", kind: .diamond, defaultText: "Load\nBalancer", size: Size2D(width: 150, height: 96), strokeColor: .teal, fillColor: .fillTeal, tags: ["lb", "infra"]),
        ShapeTemplate(id: "tpl-cdn", name: "CDN / 边缘节点", category: "架构组件", iconName: "globe", kind: .roundedRectangle, defaultText: "CDN / Edge", size: Size2D(width: 156, height: 68), strokeColor: .teal, fillColor: .fillTeal, tags: ["cdn", "edge"]),
        ShapeTemplate(id: "tpl-auth", name: "认证鉴权", category: "架构组件", iconName: "lock.shield", kind: .roundedRectangle, defaultText: "Auth / OAuth2", size: Size2D(width: 160, height: 68), strokeColor: .indigo, fillColor: .fillPurple, tags: ["auth", "security"]),

        // 4. Data & Middleware
        ShapeTemplate(id: "tpl-db", name: "关系数据库", category: "数据与中间件", iconName: "cylinder", kind: .database, defaultText: "PostgreSQL", size: Size2D(width: 146, height: 88), strokeColor: .green, fillColor: .fillGreen, tags: ["database", "sql"]),
        ShapeTemplate(id: "tpl-cache", name: "Redis 缓存", category: "数据与中间件", iconName: "bolt.fill", kind: .database, defaultText: "Redis Cache", size: Size2D(width: 146, height: 84), strokeColor: .red, fillColor: .fillRed, tags: ["cache", "redis"]),
        ShapeTemplate(id: "tpl-queue", name: "消息队列", category: "数据与中间件", iconName: "tray.2.fill", kind: .roundedRectangle, defaultText: "Kafka Queue", size: Size2D(width: 164, height: 64), strokeColor: .orange, fillColor: .fillOrange, tags: ["queue", "async"]),
        ShapeTemplate(id: "tpl-storage", name: "对象存储", category: "数据与中间件", iconName: "externaldrive.connected.to.line.below", kind: .database, defaultText: "Object Store", size: Size2D(width: 146, height: 86), strokeColor: .blue, fillColor: .fillBlue, tags: ["storage", "s3"]),

        // 5. AI & Workflow
        ShapeTemplate(id: "tpl-llm", name: "AI / LLM Agent", category: "AI & 工作流", iconName: "sparkles", kind: .roundedRectangle, defaultText: "LLM Agent", size: Size2D(width: 170, height: 74), strokeColor: .purple, fillColor: .fillPurple, tags: ["ai", "llm"]),
        ShapeTemplate(id: "tpl-vector", name: "向量数据库", category: "AI & 工作流", iconName: "circle.hexagongrid", kind: .database, defaultText: "Vector DB", size: Size2D(width: 146, height: 88), strokeColor: .purple, fillColor: .fillPurple, tags: ["vector", "rag"]),
        ShapeTemplate(
            id: "tpl-card-prompt",
            name: "Prompt 卡片",
            category: "AI & 工作流",
            iconName: "text.quote",
            kind: .card,
            title: "System Prompt",
            defaultText: "你是一位严谨的架构评审专家。\n---\n输出 JSON Patch 与风险说明。",
            size: Size2D(width: 280, height: 144),
            strokeColor: .purple,
            fillColor: .fillWhite,
            tags: ["ai", "prompt", "card"]
        ),
        ShapeTemplate(id: "tpl-decision", name: "条件判断", category: "AI & 工作流", iconName: "questionmark.diamond", kind: .diamond, defaultText: "Condition?", size: Size2D(width: 150, height: 96), strokeColor: .amber, fillColor: .fillYellow, tags: ["decision"]),

        // 6. Product & Review
        ShapeTemplate(
            id: "tpl-card-story",
            name: "用户故事卡",
            category: "产品 & 评审",
            iconName: "person.text.rectangle",
            kind: .card,
            title: "用户故事",
            defaultText: "作为产品经理，我希望直接拖拽模板搭建画布。\n- [ ] 验收核心交互\n- [ ] 评估性能指标",
            size: Size2D(width: 290, height: 160),
            strokeColor: .blue,
            fillColor: .fillWhite,
            tags: ["product", "story", "card"]
        ),
        ShapeTemplate(
            id: "tpl-card-risk",
            name: "风险 / 痛点卡",
            category: "产品 & 评审",
            iconName: "exclamationmark.triangle.fill",
            kind: .card,
            title: "风险与应对",
            defaultText: "风险：峰值并发导致写入抖动\n应对：引入异步缓冲与限流熔断",
            size: Size2D(width: 280, height: 138),
            strokeColor: .red,
            fillColor: .fillWhite,
            tags: ["risk", "review", "card"]
        ),
    ]
}
