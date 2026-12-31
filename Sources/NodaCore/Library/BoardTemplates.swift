import Foundation

public struct BoardTemplate: Identifiable, Hashable, Sendable {
    public var id: String
    public var name: String
    public var subtitle: String
    public var category: String
    public var iconName: String
    public var accentColor: CanvasColor
    public var renderStyle: RenderStyle

    public var localizedName: String { L10n.t(name) }
    public var localizedSubtitle: String { L10n.t(subtitle) }
    public var localizedCategory: String { L10n.t(category) }

    public func instantiate(origin: Point2D, renderStyle overrideStyle: RenderStyle? = nil, baseZIndex: Int = 1) -> [CanvasElement] {
        let style = overrideStyle ?? renderStyle
        let rough = style == .architectural ? 0.0 : 0.85
        let fillMode: FillStyle = style == .architectural ? .solid : .hachure
        var z = baseZIndex
        func nextZ() -> Int { defer { z += 1 }; return z }

        func node(
            _ kind: ElementKind,
            x: Double,
            y: Double,
            w: Double,
            h: Double,
            text: String,
            stroke: CanvasColor,
            fill: CanvasColor,
            icon: String? = nil,
            fontSize: Double = 14
        ) -> CanvasElement {
            CanvasElement(
                kind: kind,
                frame: Rect2D(x: origin.x + x, y: origin.y + y, width: w, height: h),
                text: text,
                fontSize: fontSize,
                strokeColor: stroke,
                fillColor: fill,
                fillStyle: (kind == .frame || kind == .stickyNote) ? .solid : fillMode,
                strokeWidth: kind == .frame ? 1.5 : 1.9,
                strokeStyle: kind == .frame ? .dashed : .solid,
                roughness: kind == .frame ? 0.0 : rough,
                opacity: kind == .frame ? 0.55 : 1.0,
                zIndex: nextZ(),
                iconName: icon
            )
        }

        func card(
            x: Double,
            y: Double,
            w: Double,
            h: Double,
            title: String,
            body: String,
            stroke: CanvasColor,
            icon: String? = nil,
            collapsed: Bool = false
        ) -> CanvasElement {
            CanvasElement(
                kind: .card,
                frame: Rect2D(x: origin.x + x, y: origin.y + y, width: w, height: h),
                text: body,
                fontSize: 13.0,
                strokeColor: stroke,
                fillColor: .fillWhite,
                fillStyle: .solid,
                strokeWidth: 1.3,
                roughness: 0,
                zIndex: nextZ(),
                iconName: icon,
                title: title,
                isCollapsed: collapsed
            )
        }

        func code(
            x: Double,
            y: Double,
            w: Double,
            h: Double,
            title: String,
            language: String,
            body: String,
            stroke: CanvasColor = .indigo
        ) -> CanvasElement {
            CanvasElement(
                kind: .codeBlock,
                frame: Rect2D(x: origin.x + x, y: origin.y + y, width: w, height: h),
                text: body,
                fontSize: 12.5,
                fontFamily: .mono,
                strokeColor: stroke,
                fillColor: .fillSlate,
                fillStyle: .solid,
                strokeWidth: 1.2,
                roughness: 0,
                zIndex: nextZ(),
                title: title,
                codeLanguage: language
            )
        }

        func link(_ a: CanvasElement, _ b: CanvasElement, label: String = "", from: AnchorSide = .right, to: AnchorSide = .left, dashed: Bool = false) -> CanvasElement {
            let p1 = a.anchorPoint(for: from)
            let p2 = b.anchorPoint(for: to)
            return CanvasElement(
                kind: .arrow,
                frame: Rect2D(from: p1, to: p2),
                points: [p1, p2],
                text: label,
                fontSize: 12,
                strokeColor: .slate,
                strokeWidth: 1.7,
                strokeStyle: dashed ? .dashed : .solid,
                roughness: rough,
                zIndex: nextZ(),
                startBinding: ElementBinding(elementID: a.id, anchor: from),
                endBinding: ElementBinding(elementID: b.id, anchor: to),
                routing: style == .architectural ? .orthogonal : .curved,
                endArrowHead: .openArrow
            )
        }

        switch id {
        case "bt-microservices":
            let zone = node(.frame, x: 250, y: 20, w: 500, h: 330, text: "Core Services Cluster", stroke: .slate, fill: .fillSlate)
            let client = node(.roundedRectangle, x: 20, y: 145, w: 150, h: 66, text: "Web / Mac App", stroke: .indigo, fill: .fillBlue, icon: "laptopcomputer")
            let gw = node(.rectangle, x: 280, y: 145, w: 148, h: 66, text: "API Gateway", stroke: .blue, fill: .fillTeal, icon: "network")
            let auth = node(.roundedRectangle, x: 520, y: 58, w: 164, h: 62, text: "Auth Service", stroke: .indigo, fill: .fillPurple, icon: "lock.shield")
            let order = node(.roundedRectangle, x: 520, y: 147, w: 164, h: 62, text: "Order Service", stroke: .blue, fill: .fillBlue, icon: "cube.transparent")
            let pay = node(.roundedRectangle, x: 520, y: 238, w: 164, h: 62, text: "Payment Service", stroke: .teal, fill: .fillTeal, icon: "creditcard")
            let db = node(.database, x: 820, y: 78, w: 146, h: 80, text: "PostgreSQL", stroke: .green, fill: .fillGreen, icon: "cylinder")
            let redis = node(.database, x: 820, y: 192, w: 146, h: 78, text: "Redis Cache", stroke: .red, fill: .fillRed, icon: "bolt.fill")
            let mq = node(.roundedRectangle, x: 820, y: 298, w: 146, h: 58, text: "Kafka Queue", stroke: .orange, fill: .fillOrange, icon: "tray.2.fill")
            let apiCode = code(
                x: 20, y: 390, w: 460, h: 168,
                title: "order.json", language: "json",
                body: "{\n  \"orderId\": \"ord_2048\",\n  \"amount\": 9900,\n  \"currency\": \"CNY\",\n  \"state\": \"confirmed\"\n}",
                stroke: .teal
            )
            let notes = card(
                x: 520, y: 390, w: 446, h: 168,
                title: "关键架构约束",
                body: "- [x] 网关统一做 JWT 鉴权与限流\n- [ ] 订单与支付通过 Kafka 保证最终一致\n- [ ] 热点商品查询命中 Redis 缓存",
                stroke: .indigo, icon: "checklist"
            )
            return [
                zone, client, gw, auth, order, pay, db, redis, mq, apiCode, notes,
                link(client, gw, label: "HTTPS"),
                link(gw, auth), link(gw, order), link(gw, pay),
                link(order, db), link(order, redis, dashed: true), link(pay, mq, from: .right, to: .left, dashed: true),
            ]

        case "bt-ai-rag":
            let zone = node(.frame, x: 240, y: 20, w: 560, h: 310, text: "RAG Pipeline", stroke: .purple, fill: .fillSlate)
            let query = node(.roundedRectangle, x: 20, y: 140, w: 150, h: 66, text: "User Query", stroke: .indigo, fill: .fillBlue, icon: "person.fill")
            let embed = node(.roundedRectangle, x: 270, y: 76, w: 164, h: 64, text: "Embedding", stroke: .teal, fill: .fillTeal, icon: "waveform")
            let vdb = node(.database, x: 270, y: 200, w: 164, h: 82, text: "Vector DB", stroke: .purple, fill: .fillPurple, icon: "circle.hexagongrid")
            let llm = node(.roundedRectangle, x: 540, y: 130, w: 184, h: 78, text: "LLM Agent", stroke: .purple, fill: .fillPurple, icon: "sparkles")
            let tool = node(.roundedRectangle, x: 860, y: 136, w: 156, h: 66, text: "Tool / Output", stroke: .green, fill: .fillGreen, icon: "checkmark.seal")
            let prompt = card(
                x: 20, y: 366, w: 460, h: 170,
                title: "System Prompt",
                body: "仅基于检索到的上下文回答，并标注引用来源。\n---\n若置信度低于 0.7，则提示人工复核。",
                stroke: .purple, icon: "text.quote"
            )
            let snippet = code(
                x: 520, y: 366, w: 496, h: 170,
                title: "rag_query.py", language: "python",
                body: "def answer(query: str):\n    docs = vector_db.search(query, top_k=5)\n    return llm.generate(system=PROMPT, context=docs)",
                stroke: .purple
            )
            return [
                zone, query, embed, vdb, llm, tool, prompt, snippet,
                link(query, embed),
                link(embed, vdb, from: .bottom, to: .top),
                link(vdb, llm, label: "Top-K"),
                link(query, llm, label: "Prompt", from: .top, to: .top, dashed: true),
                link(llm, tool, label: "JSON"),
            ]

        case "bt-kanban":
            let todoCol = node(.frame, x: 20, y: 20, w: 300, h: 460, text: "待办 (To Do)", stroke: .slate, fill: .fillSlate)
            let doingCol = node(.frame, x: 350, y: 20, w: 300, h: 460, text: "进行中 (In Progress)", stroke: .blue, fill: .fillSlate)
            let doneCol = node(.frame, x: 680, y: 20, w: 300, h: 460, text: "已完成 (Done)", stroke: .green, fill: .fillSlate)
            let c1 = card(x: 38, y: 76, w: 264, h: 156, title: "用户反馈收集", body: "- [ ] 整理社区高频需求\n- [ ] 标记 P0/P1 优先级\n- [ ] 同步到下个迭代", stroke: .slate, icon: "tray")
            let c2 = card(x: 38, y: 256, w: 264, h: 146, title: "性能优化专项", body: "- [ ] 启动耗时降到 200ms 内\n- [ ] 验证大图渲染帧率", stroke: .amber, icon: "bolt")
            let c3 = card(x: 368, y: 76, w: 264, h: 162, title: "预置组件与模板库", body: "- [x] 折叠知识卡片\n- [x] 代码块语法高亮\n- [ ] 补充交互演示动图", stroke: .blue, icon: "square.grid.2x2")
            let c4 = card(x: 368, y: 262, w: 264, h: 138, title: "API 文档更新", body: "补充 CLI 命令与 JSON Patch 示例。", stroke: .indigo, icon: "doc.text")
            let c5 = card(x: 698, y: 76, w: 264, h: 150, title: "Sparkle 自动更新", body: "- [x] EdDSA 密钥签名\n- [x] Cloudflare R2 分发", stroke: .green, icon: "arrow.triangle.2.circlepath")
            let c6 = card(x: 698, y: 250, w: 264, h: 138, title: "安装包瘦身", body: "- [x] DMG 从 5.2MB 减至 3.1MB", stroke: .green, icon: "shippingbox")
            return [todoCol, doingCol, doneCol, c1, c2, c3, c4, c5, c6]

        case "bt-swot":
            let sBox = node(.frame, x: 20, y: 20, w: 390, h: 250, text: "S · 优势 (Strengths)", stroke: .green, fill: .fillGreen)
            let wBox = node(.frame, x: 434, y: 20, w: 390, h: 250, text: "W · 劣势 (Weaknesses)", stroke: .orange, fill: .fillOrange)
            let oBox = node(.frame, x: 20, y: 294, w: 390, h: 250, text: "O · 机会 (Opportunities)", stroke: .blue, fill: .fillBlue)
            let tBox = node(.frame, x: 434, y: 294, w: 390, h: 250, text: "T · 威胁 (Threats)", stroke: .red, fill: .fillRed)
            let sCard = card(x: 42, y: 76, w: 346, h: 164, title: "核心优势", body: "- [x] 原生体验与极致体积\n- [x] 本地优先，数据可控\n- [x] 可与 AI Agent 无缝协作", stroke: .green, icon: "checkmark.shield")
            let wCard = card(x: 456, y: 76, w: 346, h: 164, title: "待补短板", body: "- [ ] 跨平台协作生态较弱\n- [ ] 模板数量仍需持续扩充", stroke: .orange, icon: "exclamationmark.circle")
            let oCard = card(x: 42, y: 350, w: 346, h: 164, title: "增长机会", body: "- [ ] AI 编程工具带火画图工作流\n- [ ] 开发者社区自然口碑传播", stroke: .blue, icon: "chart.line.uptrend.xyaxis")
            let tCard = card(x: 456, y: 350, w: 346, h: 164, title: "外部挑战", body: "- [ ] 大型在线白板功能齐全\n- [ ] 系统版本门槛限制部分用户", stroke: .red, icon: "flame")
            return [sBox, wBox, oBox, tBox, sCard, wCard, oCard, tCard]

        case "bt-prd-review":
            let bg = card(x: 20, y: 20, w: 360, h: 170, title: "需求背景与目标", body: "让用户在新建白板时 1 秒套用常用框架。\n---\n指标：首日画板完成率提升 30%", stroke: .indigo, icon: "target")
            let risk = card(x: 410, y: 20, w: 360, h: 170, title: "风险与依赖", body: "- [ ] 旧版 .noda 文件向下兼容\n- [ ] 深浅主题下的文字对比度\n- [ ] 模板文案支持 8 种语言", stroke: .amber, icon: "exclamationmark.triangle")
            let step1 = node(.roundedRectangle, x: 20, y: 240, w: 160, h: 66, text: "1. 选择模板", stroke: .blue, fill: .fillBlue, icon: "square.grid.2x2")
            let step2 = node(.roundedRectangle, x: 230, y: 240, w: 160, h: 66, text: "2. 填充卡片", stroke: .teal, fill: .fillTeal, icon: "rectangle.text.magnifyingglass")
            let step3 = node(.roundedRectangle, x: 440, y: 240, w: 160, h: 66, text: "3. 连线评审", stroke: .purple, fill: .fillPurple, icon: "arrow.up.right")
            let step4 = node(.roundedRectangle, x: 650, y: 240, w: 160, h: 66, text: "4. 导出分享", stroke: .green, fill: .fillGreen, icon: "square.and.arrow.up")
            let table = CanvasElement(
                kind: .table,
                frame: Rect2D(x: origin.x + 20, y: origin.y + 346, width: 790, height: 176),
                fontSize: 13,
                strokeColor: .ink,
                fillColor: .fillWhite,
                fillStyle: .solid,
                strokeWidth: 1.5,
                roughness: 0,
                zIndex: nextZ(),
                tableData: TableData(rows: [
                    ["阶段", "负责人", "核心产出", "状态"],
                    ["方案评审", "产品 / 设计", "组件规范与交互稿", "已完成"],
                    ["研发实现", "macOS", "卡片、代码块、模板库", "进行中"],
                    ["发布验收", "QA / 社区", "公证版 DMG 与文档", "待开始"],
                ])
            )
            return [bg, risk, step1, step2, step3, step4, table, link(step1, step2), link(step2, step3), link(step3, step4)]

        case "bt-api-design":
            let client = node(.roundedRectangle, x: 20, y: 60, w: 160, h: 68, text: "Client SDK", stroke: .indigo, fill: .fillBlue, icon: "laptopcomputer")
            let gw = node(.rectangle, x: 250, y: 60, w: 160, h: 68, text: "API Gateway", stroke: .blue, fill: .fillTeal, icon: "network")
            let svc = node(.roundedRectangle, x: 480, y: 60, w: 170, h: 68, text: "User Service", stroke: .purple, fill: .fillPurple, icon: "server.rack")
            let db = node(.database, x: 720, y: 52, w: 150, h: 84, text: "PostgreSQL", stroke: .green, fill: .fillGreen, icon: "cylinder")
            let req = code(
                x: 20, y: 190, w: 410, h: 196,
                title: "POST /v1/boards", language: "json",
                body: "{\n  \"title\": \"Architecture Review\",\n  \"style\": \"architectural\",\n  \"templateId\": \"bt-microservices\"\n}",
                stroke: .blue
            )
            let res = code(
                x: 460, y: 190, w: 410, h: 196,
                title: "201 Created", language: "json",
                body: "{\n  \"id\": \"brd_9a8f12\",\n  \"elements\": 18,\n  \"updatedAt\": \"2026-12-30T12:00:00Z\"\n}",
                stroke: .green
            )
            let statusCard = card(
                x: 20, y: 418, w: 850, h: 118,
                title: "错误码约定",
                body: "400 参数校验失败 · 401 未授权 · 404 画板不存在 · 429 触发限流",
                stroke: .amber, icon: "info.circle"
            )
            return [client, gw, svc, db, req, res, statusCard, link(client, gw, label: "Bearer"), link(gw, svc, label: "gRPC"), link(svc, db, label: "SQL")]

        case "bt-brainstorm":
            let mm = MindMapLayoutEngine.createStarterMindMap(
                at: Point2D(x: origin.x + 310, y: origin.y + 180),
                rootTitle: L10n.t("核心创意主题"),
                branches: [L10n.t("用户痛点"), L10n.t("关键功能"), L10n.t("传播方案")],
                layoutStyle: .balanced,
                renderStyle: style,
                baseZIndex: nextZ()
            )
            z += mm.count
            let s1 = node(.stickyNote, x: 20, y: 360, w: 185, h: 120, text: "灵感 1：一键生成常用架构框架", stroke: .amber, fill: .fillYellow)
            let s2 = node(.stickyNote, x: 225, y: 360, w: 185, h: 120, text: "灵感 2：卡片直接勾选任务清单", stroke: .orange, fill: .fillOrange)
            let actions = card(
                x: 440, y: 356, w: 320, h: 132,
                title: "下一步行动项",
                body: "- [ ] 筛选最值得先做的 2 项\n- [ ] 明确验收标准与截止时间",
                stroke: .indigo, icon: "checklist"
            )
            return mm + [s1, s2, actions]

        case "bt-postmortem":
            let t1 = node(.roundedRectangle, x: 20, y: 40, w: 170, h: 66, text: "10:02 告警触发", stroke: .red, fill: .fillRed, icon: "bell.badge")
            let t2 = node(.roundedRectangle, x: 230, y: 40, w: 170, h: 66, text: "10:08 定位异常", stroke: .orange, fill: .fillOrange, icon: "magnifyingglass")
            let t3 = node(.roundedRectangle, x: 440, y: 40, w: 170, h: 66, text: "10:15 执行回滚", stroke: .amber, fill: .fillYellow, icon: "arrow.uturn.backward")
            let t4 = node(.roundedRectangle, x: 650, y: 40, w: 170, h: 66, text: "10:24 服务恢复", stroke: .green, fill: .fillGreen, icon: "checkmark.circle")
            let rca = card(
                x: 20, y: 150, w: 390, h: 172,
                title: "根因分析 (RCA)",
                body: "数据库连接池在高并发重试下耗尽，缺少熔断与指数退避策略。\n---\n影响时长：22 分钟",
                stroke: .red, icon: "exclamationmark.triangle"
            )
            let todo = card(
                x: 430, y: 150, w: 390, h: 172,
                title: "改进措施 (Action Items)",
                body: "- [ ] 增加连接池水位监控告警\n- [ ] 为上游客户端接入熔断保护\n- [ ] 补齐压测回归用例",
                stroke: .blue, icon: "checklist"
            )
            let metrics = CanvasElement(
                kind: .table,
                frame: Rect2D(x: origin.x + 20, y: origin.y + 356, width: 800, height: 156),
                fontSize: 13,
                strokeColor: .ink,
                fillColor: .fillWhite,
                fillStyle: .solid,
                strokeWidth: 1.5,
                roughness: 0,
                zIndex: nextZ(),
                tableData: TableData(rows: [
                    ["指标", "异常峰值", "正常基线", "备注"],
                    ["错误率", "18.4%", "< 0.1%", "主要集中于写入接口"],
                    ["P99 延迟", "4.2s", "120ms", "回滚后 3 分钟恢复"],
                ])
            )
            return [t1, t2, t3, t4, rca, todo, metrics, link(t1, t2), link(t2, t3), link(t3, t4)]

        default:
            return []
        }
    }

    public static let library: [BoardTemplate] = [
        BoardTemplate(
            id: "bt-microservices",
            name: "微服务系统架构",
            subtitle: "网关、核心服务、数据库、JSON 契约与架构清单",
            category: "技术架构",
            iconName: "cpu",
            accentColor: .blue,
            renderStyle: .architectural
        ),
        BoardTemplate(
            id: "bt-ai-rag",
            name: "AI Agent / RAG 工作流",
            subtitle: "向量检索、Agent 编排、Prompt 卡片与代码片段",
            category: "AI & 工作流",
            iconName: "sparkles",
            accentColor: .purple,
            renderStyle: .architectural
        ),
        BoardTemplate(
            id: "bt-kanban",
            name: "敏捷看板任务墙",
            subtitle: "待办 / 进行中 / 已完成三列可勾选任务卡片",
            category: "项目管理",
            iconName: "rectangle.split.3x1",
            accentColor: .green,
            renderStyle: .architectural
        ),
        BoardTemplate(
            id: "bt-swot",
            name: "SWOT 战略分析",
            subtitle: "四象限分组框与结构化折叠分析卡片",
            category: "产品 & 战略",
            iconName: "square.grid.2x2",
            accentColor: .orange,
            renderStyle: .sketchy
        ),
        BoardTemplate(
            id: "bt-prd-review",
            name: "产品需求评审 (PRD)",
            subtitle: "背景目标卡、流程节点、风险清单与排期表格",
            category: "产品 & 战略",
            iconName: "doc.text.magnifyingglass",
            accentColor: .indigo,
            renderStyle: .architectural
        ),
        BoardTemplate(
            id: "bt-api-design",
            name: "API 接口与契约设计",
            subtitle: "调用链路、Request/Response JSON 块与错误码卡",
            category: "技术架构",
            iconName: "curlybraces",
            accentColor: .teal,
            renderStyle: .architectural
        ),
        BoardTemplate(
            id: "bt-brainstorm",
            name: "头脑风暴与思维导图",
            subtitle: "多分支思维导图、灵感便签与下一步行动卡",
            category: "效率协作",
            iconName: "point.3.connected.trianglepath.dotted",
            accentColor: .amber,
            renderStyle: .sketchy
        ),
        BoardTemplate(
            id: "bt-postmortem",
            name: "事故复盘 (Postmortem)",
            subtitle: "时间线、根因分析卡、改进清单与影响指标表",
            category: "技术架构",
            iconName: "exclamationmark.triangle",
            accentColor: .red,
            renderStyle: .architectural
        ),
    ]
}
